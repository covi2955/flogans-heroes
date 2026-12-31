extends SceneTree
## Verify the shared fence stays closed and only a validated hold moves a pawn.
const SITE := Vector3(-7.5,0.02,-17.2)
const DT := 1.0/60
var camp
var p
var guard
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func stand(pos:Vector3,yaw:=0.0):
	p.warp(pos)
	p.yaw = yaw
	p.tilt = -0.45
	p.state.busy = 0.0

func advance(seconds:float):
	for i in roundi(seconds/DT):
		camp._tick_pow(p,DT)

func crossings():
	p.state.hands = ["spoon","rations"]
	for side in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT]:
		var tangent:Vector3 = side.cross(Vector3.UP)
		var plane:Vector3 = side*(24 if side.x!=0 else 18)+tangent*7.5
		stand(plane-side*0.8+Vector3.UP*0.02,atan2(-side.x,-side.z))
		check(p.test_move(p.global_transform,side*1.7),"normal movement cannot breach "+str(side))
		camp.act(1,"use")
		advance(1.0)
		camp._process(DT)
		check(not p.state.fence.is_empty() and camp.ui.economy_ui.ring.visible,"visible hold "+str(side))
		check(camp.fence.raised.has(plane),"right panel "+str(side))
		camp.act(1,"fence_stop")
		camp.fence.render(0.5)
		check(camp.inside(p.position) and p.state.fence.is_empty() and camp.fence.raised.is_empty(),"release closes panel")
		camp.act(1,"use")
		advance(camp.fence.LIFT_SECONDS)
		camp.act(1,"fence_stop")
		advance(0.15)
		check(not p.state.fence.is_empty() and p.state.fence.crossing>0,"automatic crawl after lift")
		advance(1.4)
		check(not camp.inside(p.position) and p.state.fence.is_empty(),"exit "+str(side))
		p.yaw += PI
		camp.act(1,"use")
		advance(3.7)
		check(camp.inside(p.position) and p.state.fence.is_empty(),"return "+str(side))
	check(p.state.hands==["spoon","rations"] and camp.security.points==0,"quiet run preserves cargo and security")

func restrictions():
	for site in [Vector3(1.5,0.02,-17.2),Vector3(-9,0.02,-17.2),Vector3(-7.5,0.02,-15.5),Vector3(-7.5,-3,-17.2)]:
		stand(site)
		camp.act(1,"use")
		check(p.state.fence.is_empty(),"reject gate, post, distant or underground "+str(site))
	stand(SITE,PI)
	camp.act(1,"use")
	check(p.state.fence.is_empty(),"must face fence")
	stand(SITE)
	var wall = camp.world._solid(camp.world,Vector3(-7.5,1,-19),Vector3.ONE)
	await physics_frame
	camp.act(1,"use")
	check(p.state.fence.is_empty(),"no crossing into solid scenery")
	wall.queue_free()
	await physics_frame
	stand(SITE)
	camp.act(1,"use")
	advance(0.4)
	camp.act(1,"drop_right")
	camp.act(1,"jump")
	check(p.state.hands[1]=="rations" and p.velocity==Vector3.ZERO,"hands and motion committed")
	camp.add_pow(2,"Buddy")
	var buddy = camp.players[2]
	buddy.warp(SITE)
	buddy.yaw = 0.0
	camp.act(2,"use")
	check(buddy.state.fence.is_empty(),"one lifter per panel")
	buddy.warp(SITE+Vector3.RIGHT*3)
	buddy.state.busy = 0.0
	camp.act(2,"use")
	camp._tick_pow(buddy,0.35)
	camp.fence.render(DT)
	check(camp.fence.raised.size()==2,"friends can use adjacent panels")
	camp.remove_pow(2)
	camp.ui.toggle_pause()
	check(p.state.fence.is_empty(),"pause releases hold")
	camp.fence.render(0.5)
	check(camp.fence.raised.is_empty(),"disconnect clears abandoned panel")
	camp.ui.toggle_pause()

func interrupted_save():
	stand(SITE)
	camp.act(1,"use")
	advance(2.8)
	check(absf(p.position.z+18.0)<0.24,"saving midway through the fence")
	camp.save_game()
	var label:String = p.state.name
	camp.remove_pow(1)
	check(camp.load_game(),"restore camp")
	camp.add_pow(1,label)
	p = camp.players[1]
	camp.me = p
	check(p.state.fence.is_empty() and p.position.is_equal_approx(SITE),"resume at safe side with no held input")
	check(p.state.hands==["spoon","rations"],"save keeps both items")

func observed():
	stand(SITE)
	guard.pos = Vector3(-7.5,0,-14.5)
	guard.yaw = 0
	guard.bribe = 8.0
	camp.act(1,"use")
	advance(0.4)
	check(not p.state.fence.is_empty(),"bribed witness")
	guard.bribe = 0.0
	guard.yaw = PI
	advance(1.0)
	check(not p.state.fence.is_empty(),"facing away")
	guard.yaw = 0
	var wall = camp.world._solid(camp.world,Vector3(-7.5,1,-16),Vector3(1,3,0.2))
	await physics_frame
	advance(1.35)
	check(not p.state.fence.is_empty() and p.state.fence.crossing>0,"solid cover blocks sight")
	wall.queue_free()
	await physics_frame
	advance(0.6)
	check(camp.inside(p.position) and p.state.fence.is_empty(),"spotted halfway through, retreat safely")
	check(p.state.wanted and guard.chase=="startle" and guard.shock>0 and p.state.capture==0,"witness starts pursuit before capture")
	check(camp.clock.phase=="FREE" and camp.security.points==1 and camp.patrol.level(guard)==camp.patrol.Level.ALERT,"Alert alone does not call roll")
	for i in 40:
		camp.patrol.tick(DT)
	check(guard.chase=="whistle" and p.state.capture==0,"whistle before running")
	for i in 125:
		camp.patrol.tick(DT)
	check(p.state.capture>0 and camp.stock.caught==1 and not p.state.has("fence_wanted"),"only contact starts Klink sentence")

func sentry():
	# The north road is outside the regular village patrol zone. A witness
	# there must still be able to pursue a prisoner emerging from the camp.
	guard.bribe = 120.0
	var bruno:Dictionary = camp.patrol.guards[3]
	bruno.bribe = 0.0
	bruno.pos = Vector3(-7.5,0,-23)
	bruno.yaw = PI
	camp.add_pow(3,"Scout")
	p = camp.players[3]
	stand(SITE)
	camp.act(3,"use")
	advance(2.25)
	check(not p.state.wanted,"fence blocks road sentry's view of approach")
	advance(1.3)
	check(not camp.inside(p.position) and bruno.suspect=="Scout" and p.state.wanted,"sentry spots emerging prisoner")
	for i in 140:
		camp.patrol.tick(DT)
	check(p.state.capture>0,"sentry pursues on the outside of the fence")

func run():
	camp = load("res://camp.tscn").instantiate()
	root.add_child(camp)
	camp.set_process(false)
	camp.set_physics_process(false)
	camp.save_path = "user://fence-%d.save"%OS.get_process_id()
	camp.ui.resume.button_pressed = false
	camp.start("solo")
	await physics_frame
	await physics_frame
	p = camp.me
	guard = camp.patrol.guards[0]
	for g in camp.patrol.guards:
		g.bribe = 120.0
	crossings()
	await restrictions()
	interrupted_save()
	await observed()
	sentry()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(camp.save_path))
	print("%d fence checks, %d failures"%[checks,failures])
	camp.queue_free()
	await create_timer(0.35).timeout
	quit(1 if failures else 0)
