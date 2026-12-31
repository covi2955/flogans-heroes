extends SceneTree
## Patrol behavior under sight constraints. Exercise actual emote and alert actions.
var g
var p
var patrol
var otto
var bruno
var checks := 0
var failures := 0
const Casual = preload("res://casual.gd")
const Patrol = preload("res://patrol.gd")

func _initialize():
	run.call_deferred()

func check(condition,description):
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func inspect():
	patrol.sight_clock = 0.0
	patrol.tick(0.02)

func stand(point:Vector3):
	Casual.stop(p)
	p.warp(point)
	for i in 6:
		p.walk(1.0/60)
	p.state.heat = 0
	p.state.wanted = false
	p.state.busy = 0

func post(guard,pos:Vector3,yaw:float):
	patrol.dismiss(guard)
	patrol._end_chase(guard)
	guard.pos = pos
	guard.yaw = yaw
	guard.pause = 100.0
	guard.bribe = 0.0

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.host_save = false
	g.start("solo")
	g.clock.time = 720.0  # The sight thresholds below require daylight.
	g.set_physics_process(false)
	p = g.me
	patrol = g.patrol
	otto = patrol.guards[0]
	bruno = patrol.guards[3]
	for guard in patrol.guards:
		guard.bribe = 500
	await physics_frame
	await physics_frame
	stand(Vector3(3,0.01,0))
	post(otto,Vector3(7,0,0),0)
	check(Patrol.level(otto)==Patrol.Level.CASUAL,"starts on patrol")
	g.damage.bench_1 = 1
	g.world.set_damage("bench_1",1)
	inspect()
	check(Patrol.level(otto)==Patrol.Level.CONCERNED and otto.survey,"one missing plank prompts inspection")
	var suspicion = g.clock.alarm
	patrol.dismiss(otto)
	inspect()
	check(g.clock.alarm==suspicion and Patrol.level(otto)==Patrol.Level.CASUAL,"same damage does not cause a suspicion loop")
	post(otto,Vector3(-3,0,0),PI/2)
	g.act(1,"emote_paper")
	inspect()
	check(p.state.emote=="paper" and not p.state.noticed and g.clock.alarm==suspicion,"unseen odd emote is harmless")
	otto.yaw = -PI/2
	inspect()
	check(p.state.noticed and Patrol.level(otto)==Patrol.Level.CONCERNED and g.clock.alarm>suspicion,"odd emote lures a witness")
	suspicion = g.clock.alarm
	var distance = otto.pos.distance_to(p.position)
	for i in 12:
		patrol.tick(0.05)
	check(otto.pos.distance_to(p.position)<distance and g.clock.alarm==suspicion,"investigation walks toward last sight without repeated penalties")
	g.act(1,"emote_jacks")
	Casual.tick(p,0.7)
	inspect()
	check(Patrol.level(otto)==Patrol.Level.CASUAL and otto.alert==0,"appropriate exercise redirects investigation")
	g.set_move(1,Vector2.UP,0,0,false,false)
	g._tick_pow(p,0.02)
	check(p.state.emote=="","movement cancels acting")
	stand(Vector3(3,0.01,0))
	post(otto,Vector3(-3,0,0),-PI/2)
	p.state.hands[1] = "file"
	# Force a clear enough glimpse for a stop, beyond recognition range.
	for seed_value in range(1,3000):
		patrol.perception.rng.seed = seed_value
		if patrol.perception.rng.randf()<0.002:
			patrol.perception.rng.seed = seed_value
			break
	inspect()
	check(Patrol.level(otto)==Patrol.Level.ALERT and not p.state.wanted,"contraband alerts before arrest")
	g.act(1,"emote_salute")
	Casual.tick(p,0.7)
	inspect()
	check(Patrol.level(otto)==Patrol.Level.CASUAL and p.state.hands[1]=="file","a convincing salute conceals packet")
	p.state.hands[1] = ""
	stand(Vector3(-10,0.01,-8))
	check(Casual.area(p.position)=="Rec hall","rec hall recognized")
	post(otto,Vector3(-10,0,-11),PI)
	g.act(1,"emote_jacks")
	inspect()
	check(p.state.noticed and otto.survey,"indoor jumping jacks raise concern")
	g.act(1,"emote_coffee")
	Casual.tick(p,0.75)
	inspect()
	check(Patrol.level(otto)==Patrol.Level.CASUAL,"coffee is ordinary in the rec hall")
	stand(Vector3(12,0.01,-5.5))
	post(otto,Vector3(12,0,-1),0)
	inspect()
	check(p.state.seen and not p.state.wanted,"public duty counter safe")
	stand(Vector3(12,0.01,-9))
	post(otto,Vector3(10,0,-9),-PI/2)
	g.act(1,"emote_salute")
	inspect()
	check(p.state.wanted and Patrol.level(otto)==Patrol.Level.ALARM and g.clock.phase=="ROLL CALL","no bluffing past a confirmed intrusion")
	g._schedule(9)
	g.sound_alarm()
	check(g.clock.wait==31,"additional alarms never extend roll call")
	patrol.tick(0.2)
	check(p.state.wanted and otto.chase!="","emote cannot dismiss a pursuit")
	stand(Vector3(3,0.01,15.8))
	post(otto,Vector3(3,0,12),PI)
	inspect()
	check(g.world.in_bunker(p.position) and p.state.wanted,"bunker is off limits")
	otto.bribe = 500
	stand(Vector3(0,0.01,-58))
	post(bruno,Vector3(-8,0,-58),-PI/2)
	g.act(1,"emote_jacks")
	inspect()
	check(p.state.noticed and bruno.survey and not p.state.wanted,"village jumping jacks attract the sentry at range")
	g.act(1,"emote_paper")
	Casual.tick(p,0.75)
	inspect()
	check(Patrol.level(bruno)==Patrol.Level.CASUAL,"reading allays village concern")
	post(bruno,Vector3(-3,0,-58),-PI/2)
	inspect()
	check(p.state.wanted and Patrol.level(bruno)==Patrol.Level.ALARM,"nearby sentry recognizes a prisoner through disguise")
	await create_timer(1.1).timeout
	print("%d stealth checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
