extends SceneTree
## Test hand dispatch at both targets, then reconstruct a blast from its host
## timeline as a guest would. No camera impulse may change the aiming state.
const Blast := preload("res://demolition_blast.gd")
var g
var p
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _equip():
	p.state.hands = ["charge","demolition"]
	p.state.busy = 0.
	p.yaw = -PI/2
	p.tilt = -.28

func _clock_only():
	var before:Dictionary = g.clock.destroyed.duplicate()
	g.act(1,"left")
	check(p.state.hands==["","demolition"],"only the clock leaves the hand")
	check(g.clock.antics.size()==1 and g.clock.antics[0].kind=="charge","ordinary throw near a target")
	g.patrol._tick_events(2.6)
	g.patrol.render_effects(0.)
	check(not g.patrol.fx.has_blast() and g.patrol.fx.tremor==Vector3.ZERO,"clock has no shock wave")
	check(g.clock.charges.is_empty() and g.clock.destroyed==before,"clock never damages sites")
	g.patrol._tick_events(1.)
	p.state.busy = 0.

func site():
	_equip()
	g.act(1,"right")
	check(p.state.hands[1]=="demolition" and not g.clock.has("antics"),"cannot throw a demo bomb as a lure")
	p.state.busy = 0.
	var point:Vector3 = g.world.targets.bunker.pos
	p.warp(Vector3(point.x-1.85,.02,point.z))
	check(g.sabotage.targeted(p)=="bunker" and "Demo bomb" in g.sabotage.hint(p),"at bunker")
	_clock_only()
	g.act(1,"right")
	check(p.state.hands==["",""] and g.clock.charges.has("bunker"),"the second hand sets a demolition timer")
	g.clock.elapsed += g.sabotage.DEFAULT_TIMER
	g.sabotage.tick()
	check(g.clock.antics.size()==1 and g.clock.antics[0].path[0]==point,"a direct hit has one origin")
	check(g.clock.destroyed=={"bunker":true},"bunker awarded")
	p.warp(Vector3.ZERO)
	g._process(0.)
	check(g.patrol.fx.has_blast() and g.patrol.fx.tremor.is_zero_approx(),"light arrives before the shock in camp")
	var start:Vector3 = g.cam.rotation
	g.patrol._tick_events(.32)
	g._process(0.)
	check(g.patrol.fx.tremor.length()>.002 and not g.cam.rotation.is_equal_approx(start),"camp feels impact")
	check(p.position==Vector3.ZERO and g.yaw==start.y and g.tilt==start.x,"no displacement or change of aim")
	g.patrol._tick_events(2.)
	g._process(0.)
	check(g.cam.rotation.is_equal_approx(start) and g.patrol.fx.has_blast(),"camera settles while cloud remains")
	var snapshot:Dictionary = g.snapshot().duplicate(true)
	g.patrol._tick_events(Blast.LIFETIME)
	g._process(0.)
	check(not g.patrol.fx.has_blast() and not g.clock.has("antics"),"all transients expire")
	g.receive_state(snapshot)
	g._process(0.)
	check(g.patrol.fx.has_blast() and g.patrol.fx.tremor==Vector3.ZERO,"guest reconstructs smoke without repeating impact")
	g.patrol._tick_events(Blast.LIFETIME)
	g._process(0.)

func post():
	_equip()
	var mail = g.missions.mail
	mail.start()
	g.clock.elapsed = mail.schedule()[0].at+.2
	g.vehicles.tick(20.)
	mail.tick()
	p.warp(mail.POST-Vector3.RIGHT*1.65+Vector3.UP*.02)
	check(mail.near(p) and "Demo bomb" in mail.hint(p),"stopped bike")
	_clock_only()
	check(mail.state().fuse<0,"no clock in satchel")
	p.state.mail_timer = 1
	g.act(1,"right")
	check(mail.state().fuse>0 and p.state.hands[1]=="","bike accepts demo bomb")
	g.clock.elapsed += 1.1
	mail.tick()
	g.patrol.render_effects(.09)
	check(g.patrol.fx.has_blast() and g.clock.antics.size()==1 and g.clock.destroyed=={"bunker":true},"off-target bomb still makes one cloud")
	check(Blast.shake(.1,5.).length()>Blast.shake(.1,75.).length(),"nearby impacts feel stronger")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.host_save = false
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	g.set_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 300.
	await physics_frame
	await physics_frame
	site()
	post()
	await create_timer(2.65).timeout
	g.queue_free()
	await create_timer(.2).timeout
	print(checks," demolition checks, ",failures," failures")
	quit(1 if failures else 0)
