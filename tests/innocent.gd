extends SceneTree
## Keep the prisoner in full view while the host handles attendance and suspicion.
const YARD := Vector3(2,0.02,0)
var g
var p
var otto
var fritz
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func post(guard,offset:float):
	g.patrol.dismiss(guard)
	guard.pos = YARD+Vector3.RIGHT*offset
	guard.yaw = PI/2 if offset>0 else -PI/2
	guard.bribe = 0.0
	guard.pause = 100.0

func watch(scans:int):
	for i in scans:
		g._schedule(0.2)
		g._tick_pow(p,0.2)
		g.patrol.sight_clock = 0.0
		g.patrol.tick(0.2)

func attendance():
	p.warp(YARD)
	post(otto,-1.5)
	g.clock.time = 720.0
	p.state.hands = ["spoon",""]
	p.state.dirt = 5
	watch(100)
	check(p.state.seen and p.state.heat==0 and g.clock.alarm==0,"spoon and pocket soil are innocent under sustained observation")
	check(not p.state.wanted and g.stock.caught==0 and g.security.points==0,"no arrest or security increase for carrying soil")

	g.add_pow(2,"Late")
	g.clock.time = 1320.0
	g.roll_call()
	p.state.heat = 54.0
	watch(100)
	check(p.state.present and g.clock.phase=="ROLL CALL","the first prisoner checks in while a friend is missing")
	check(p.state.heat<54 and g.clock.alarm==0 and g.security.points==0,"residual heat cools under observation during roll call")
	check(not p.state.wanted and g.stock.caught==0,"waiting in the circle is safe after curfew")

	g.players[2].warp(Vector3.ZERO)
	watch(1)
	check(g.clock.phase=="FREE" and is_equal_approx(g.clock.grace,25.0),"check-in starts the return window")
	p.state.dirt = 0
	p.warp(Vector3(5,0.02,0))
	watch(124)
	check(p.state.seen and p.state.heat==0 and g.security.points==0 and g.stock.caught==0,"25 seconds to walk back after dark")

func witnesses():
	g.remove_pow(2)
	p.warp(YARD)
	post(otto,-3.5)
	post(fritz,3.5)
	g._schedule(0.4)
	g.clock.alarm = 0.0
	g.patrol._observe(otto,p)
	var heat:float = p.state.heat
	var alarm:float = g.clock.alarm
	g.patrol._observe(fritz,p)
	check(heat>0 and alarm>0,"curfew applies after the return window")
	check(p.state.heat==heat and g.clock.alarm==alarm,"two witnesses to one curfew violation do not double the penalty")

	g.clock.time = 720.0
	p.state.heat = 0.0
	g.clock.alarm = 0.0
	p.state.dirt = 5
	g.act(1,"scatter")
	check(p.state.dirt==0 and p.state.heat==28 and g.clock.alarm==28,"scattering soil in front of two guards counts once")
	check(g.patrol.stop_theft(p) and p.state.wanted and otto.chase=="startle","witnessed theft still starts a pursuit")
	g._schedule(0.1)
	check(p.state.present and p.state.wanted,"checking in cannot pardon confirmed theft")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.host_save = false
	g.start("solo")
	g.set_physics_process(false)
	p = g.me
	otto = g.patrol.guards[0]
	fritz = g.patrol.guards[1]
	for guard in g.patrol.guards:
		guard.bribe = 600.0
	await physics_frame
	await physics_frame
	attendance()
	witnesses()
	await create_timer(1.1).timeout
	print("%d innocence checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
