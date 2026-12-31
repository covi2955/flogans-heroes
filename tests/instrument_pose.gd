extends SceneTree
## Run with godot --headless --script tests/instrument_pose.gd.

const Actor = preload("res://actor.gd")
const ITEMS := ["guitar","violin","accordion","harmonica","snare"]
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		failures += 1

func perform(view: bool):
	var actor := Actor.new()
	root.add_child(actor)
	actor.build("hands" if view else "pow",1)
	for item in ITEMS:
		var hands := [item,"spoon"]
		actor.animate_hands(0.1,0,0,hands,-1,"")
		actor.play_pose(item,2.375)
		var prop := actor._instrument
		check(prop.visible and not actor._grip.visible and not actor._left_grip.visible,
			"%s must replace both carried props" % item)
		var initial := prop.transform
		var max_error := 0.0
		var travel := 0.0
		var start := prop.wrists[1]
		for frame in 96:
			actor.animate_hands(1.0/48,2.3,0,hands,-1,"")
			actor.play_pose(item,frame/24.0)
			travel = maxf(travel,start.distance_to(prop.wrists[1]))
			if not view:
				for i in 2:
					var wrist := actor.carry_palm(i).global_position
					max_error = maxf(max_error,wrist.distance_to(prop.to_global(prop.wrists[i])))
		check(max_error < 0.01, "%s missed a grip by %.3f metres" % [item,max_error])
		check(travel > 0.01,"%s right hand stays stationary" % item)
		actor.animate_hands(0.1,0,0,hands,-1,"")
		actor.play_pose(item,2.375)
		check(actor._instrument == prop and initial.is_equal_approx(prop.transform),
			"%s pose depends on join time or rebuilds every frame" % item)
		actor.animate_hands(0.1,0,0,hands,-1,"")
		check(not prop.visible and actor._grip.visible and actor._left_grip.visible,
			"%s stop must restore both carried props" % item)
	actor.free()

func clap():
	var guard := Actor.new()
	root.add_child(guard)
	guard.build("guard",0)
	for beat in [12.0,12.5,13.0]:
		guard.animate(0.1,0,false,0,false,"")
		guard.clap_pose(beat)
		var gap := guard.carry_palm(0).global_position.distance_to(guard.carry_palm(1).global_position)
		check(gap > 0.5 if beat==12.5 else gap < 0.14,"Palms should meet on the beat")
	guard.animate(0.1,0,false,0,false,"")
	check(guard.carry_palm().basis.is_equal_approx(Basis.IDENTITY),"Clapping must release both arms")
	guard.free()

func run():
	perform(false)
	perform(true)
	clap()
	print("Instrument poses and guard claps, %d failures" % failures)
	quit(1 if failures else 0)
