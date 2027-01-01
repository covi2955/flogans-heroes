extends SceneTree
## Control only the random draw, never the range, visibility or alert rules.
const Patrol = preload("res://patrol.gd")
const Level = Patrol.Level
const SPOT := Vector3(3,0.01,0)
var g
var p
var guard
var eyes
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func post(distance:float):
	g.patrol.dismiss(guard)
	g.patrol._end_chase(guard)
	guard.pos = SPOT-Vector3.RIGHT*distance
	guard.pause = 100
	guard.yaw = -PI/2
	guard.bribe = 0
	p.warp(SPOT)
	p.yaw = 0
	p.sneak = false
	p.state.wanted = false
	p.state.hands = ["spoon","pick"]
	eyes.reset()

func scan():
	g.patrol.sight_clock = 0.0
	g.patrol.tick(0.02)

func roll(low:float,high:float):
	eyes.rng.seed = 127
	for i in 5000:
		var state = eyes.rng.state
		var next = eyes.rng.randf()
		if next>=low and next<high:
			eyes.rng.state = state
			return
	check(false,"Could not seed a roll in the requested interval")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.host_save = false
	g.start("solo")
	g.set_physics_process(false)
	p = g.me
	guard = g.patrol.guards[0]
	eyes = g.patrol.perception
	for other in g.patrol.guards:
		other.bribe = 600
	await physics_frame
	await physics_frame
	odds()
	await cover()
	reactions()
	print("%d perception checks, %d failures" % [checks,failures])
	await create_timer(1.1).timeout
	g.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)

func odds():
	g.clock.time = 720.0  # Compare midday with lights out below.
	post(3.0)
	p.state.hands = ["spoon",""]
	var state = eyes.rng.state
	scan()
	check(p.state.seen and eyes.rng.state==state and guard.alert==0,"spoon attracts no attention at all")
	for pair in [["rations",0.05],["pick",0.75],["press",0.45],["still",0.60],["mill",0.85]]:
		p.state.hands[0] = pair[0]
		check(is_equal_approx(eyes.hand_risk(guard,p),pair[1]),"base risk for "+pair[0])
	p.state.hands = ["rations","pick"]
	check(is_equal_approx(eyes.hand_risk(guard,p),0.7625),"each hand contributes independently")
	var clear:float = eyes.clarity(guard,p)
	p.sneak = true
	check(eyes.clarity(guard,p)<clear,"crouching reduces exposure")
	post(7.0)
	check(eyes.clarity(guard,p)<clear,"range reduces exposure")
	var direct:float = eyes.clarity(guard,p)
	guard.yaw += 0.8
	check(eyes.clarity(guard,p)<direct,"a glance from the corner of the eye is less clear")
	var base = eyes.chance(0.5,0.9,Level.CASUAL,0)
	var concern = eyes.chance(0.5,0.9,Level.CONCERNED,0)
	check(base<concern and concern<eyes.chance(0.5,0.9,Level.ALERT,0),"a suspicious guard is more attentive")
	check(eyes.chance(0.5,0.9,Level.CASUAL,3)>base,"sustained exposure increases scrutiny")
	var yard:float = eyes.illumination(Vector3.UP)
	g.clock.time = 1320
	check(eyes.illumination(Vector3.UP)<yard,"dark yard at night")
	var lamp = eyes.lamps[0]
	var point:Vector3 = lamp.global_position+Vector3.DOWN*1.1
	var lit = eyes.illumination(point)
	lamp.hide()
	check(eyes.illumination(point)<lit,"lit and unlit positions differ at the same hour")
	lamp.show()
	g.clock.time = 720

func cover():
	post(3)
	var initial = eyes.rng.state
	guard.bribe = 60
	scan()
	check(eyes.rng.state==initial and not p.state.seen,"bribed guard ignores a pick")
	guard.bribe = 0
	guard.yaw = PI/2
	scan()
	check(eyes.rng.state==initial and not p.state.seen,"no inspection behind guard")
	guard.pos = Vector3(-4,0,8)
	p.warp(Vector3(-12,0,8))
	scan()
	check(eyes.rng.state==initial and not p.state.seen,"barracks wall blocks inspection")
	post(3)
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(0.08,1.27,1.6)
	wall.add_child(box)
	wall.position = Vector3(2.1,0.635,0)
	g.add_child(wall)
	await physics_frame
	await physics_frame
	scan()
	check(p.state.seen and eyes.rng.state==initial and guard.alert==0,"head visible above cover while hands remain hidden")
	# Face the guard and cover only the left wrist, like peeking past a post.
	p.yaw = PI/2
	p.state.hands = ["pick","rations"]
	box.shape.size = Vector3(0.08,1.32,0.26)
	wall.position = Vector3(2.1,0.66,0.25)
	await physics_frame
	await physics_frame
	check(is_equal_approx(eyes.hand_risk(guard,p),0.05),"only right-hand rations are visible")
	p.state.hands = ["rations","pick"]
	check(is_equal_approx(eyes.hand_risk(guard,p),0.75),"a visible pick remains conspicuous")
	wall.queue_free()
	await physics_frame
	await physics_frame

func reactions():
	post(2)
	p.state.hands = ["rations",""]
	roll(0.20,0.25)
	scan()
	check(p.state.seen and not p.state.wanted and guard.alert==0,"low-risk rations can pass unnoticed up close")
	post(2)
	roll(0.20,0.25)
	scan()
	check(guard.chase=="startle" and p.state.wanted,"the same draw identifies a pick")
	check(p.state.wanted_for=="Pick spotted","only the recognized contraband is blamed, never the spoon")
	g.clock.phase = "FREE"
	g.clock.alarm = 0.0

	post(9)
	roll(0.105,0.12)
	scan()
	check(Patrol.level(guard)==Level.CONCERNED and not p.state.wanted,"fleeting glimpse prompts investigation")
	var state = eyes.rng.state
	for i in 25:
		scan()
	check(state==eyes.rng.state,"continuous sight never rerolls every frame")

	post(6)
	roll(0.01,0.03)
	scan()
	check(guard.inspection==p.state.name and Patrol.level(guard)==Level.ALERT and not p.state.wanted,"distant sight earns a stop")
	g.ui.update(0.01,p)
	check(g.ui.alert.text.contains("HALT"),"stop warning remains on the addressed prisoner's HUD")
	var probability:float = eyes.contacts[[guard.label,p.state.name]].probability
	check(g.ui.risks.glance.text.ends_with("%d%%"%roundi(probability*100)),"hand check uses the actual detection chance")
	var start:Vector3 = guard.pos
	for i in 6:
		g.patrol.tick(0.1)
	check(guard.pos.distance_to(SPOT)<start.distance_to(SPOT),"guard approaches to inspect")
	g.act(1,"drop_right")
	scan()
	check(guard.inspection=="" and Patrol.level(guard)==Level.CONCERNED and not p.state.wanted,"dropping the item leaves a brief investigation")
	g.ui.update(0.01,p)
	check(not g.ui.alert.text.contains("HALT"),"clearing the inspection removes the HUD warning")
	check(not p.state.has("hand_glance") and not g.ui.risks.panel.visible,"glance and item risk clear after drop")

	post(6)
	roll(0.01,0.03)
	scan()
	guard.pos = SPOT-Vector3.RIGHT*1.2
	roll(0,0.1)
	for i in 15:
		g.patrol.tick(0.1)
	check(guard.inspection==p.state.name and not p.state.wanted,"player gets time to respond before a close check")
	for i in 6:
		g.patrol.tick(0.1)
	check(guard.inspection=="" and guard.chase=="startle" and p.state.wanted,"close inspection confirms the pick")
	check(g.clock.phase=="ROLL CALL" and p.state.capture==0,"recognition starts an alarm and chase before arrest")

	post(1.7)
	roll(0,0.1)
	scan()
	check(guard.chase=="startle" and p.state.wanted,"clear close-up can go straight to alarm")
