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
	g._process(.3)
	check(not g.patrol.fx.has_blast() and g.patrol.fx.tremor==Vector3.ZERO,"clock has no shock wave")
	check(not g.guard_models[0]._eye_whites[0].visible,"alarm clock cannot start a district-wide scare")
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
	g.patrol._tick_events(1.)
	g._process(.1)
	_worried(g.guard_models[0],"planted bomb")
	g.patrol._tick_events(1.)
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

func _worried(model,label:String):
	var head:Node3D = model.get_node("Root/Head")
	for i in 2:
		var eye:Node3D = head.get_node("Eye%d"%i)
		check(eye.get_node("White").visible and eye.position.z<-.27,label+" pops eye %d"%i)
		var palm:Vector3 = head.to_local(model.carry_palm(i).global_position)
		var cheek := Vector3(.25*(2*i-1),-.12,-.14)
		check(palm.distance_to(cheek)<.17,label+" raises hand %d to its cheek"%i)

func _facing(guard:Dictionary,model,origin:Vector3):
	var direction:Vector3 = origin-guard.pos
	direction.y = 0
	direction = direction.normalized()
	check(guard.speed==0 and Vector3.FORWARD.rotated(Vector3.UP,guard.yaw).dot(direction)>.98,guard.label+" stops and faces the blast on the host")
	check((-model.global_basis.z).dot(direction)>.95,guard.label+" visibly turns toward the blast")
	_worried(model,guard.label)

func _advance_guards(frames:int):
	const DT := .05
	for i in frames:
		g.clock.elapsed += DT
		g.patrol.tick(DT)
		g.search.tick(DT)
		g.rescues.tick(DT)
		g._process(DT)

# The courier just detonated in the yard. Simulate actual guard decisions,
# including the units outside camp that ordinary noise cannot reach.
func guards():
	var origin:Vector3 = g.clock.antics[0].path[0]
	g.security.points = g.security.HIGH_AT
	g.security.apply()
	var roster:Array = g.patrol.guards
	roster[0].bribe = 0.
	g.stock.cash = 5
	g._bribe(1,p,roster[0])
	roster[1].dizzy = 8.
	p.warp(Vector3.ZERO)
	g.clock.phase = "SEARCH"
	g.search._dispatch()
	g.rescues.start("pilot")
	var village:Dictionary = roster[3]
	var delay:float = village.pos.distance_to(origin)/Blast.WAVE_SPEED
	_advance_guards(floori((delay-.08)/.05))
	check(not g.guard_models[3]._eye_whites[0].visible,"village reaction waits for the wave")
	_advance_guards(23)
	for i in roster.size():
		var guard:Dictionary = roster[i]
		if guard.dog:
			check(guard.shock==0 and g.guard_models[i]._alarm==0,"no human panic gesture for "+guard.label)
		elif g.patrol.unconscious(guard):
			check(guard.dizzy>6 and not g.guard_models[i]._eye_whites[0].visible,"sleeping guard stays down")
		else:
			_facing(guard,g.guard_models[i],origin)
	check(roster[0].bribe>50 and g.stock.cash==0,"reaction preserves an existing bribe")
	var waking:Dictionary = roster[1].duplicate()
	waking.dizzy = 0.
	waking.phase = "recover"
	check(not g.patrol.face_blast(waking),"recovering guard finishes climbing out")
	_facing(g.search.data.handler,g.search._models.back(),origin)
	for i in g.clock.rescue.hunters.size():
		_facing(g.clock.rescue.hunters[i],g.rescues._scene.squad[i],origin)
	var snapshot:Dictionary = bytes_to_var(var_to_bytes(g.snapshot()))
	var stopped:Vector3 = village.pos
	g.patrol._tick_events(1.6)
	_advance_guards(8)
	check(village.pos!=stopped and not g.guard_models[3]._eye_whites[0].visible,"village patrol resumes before the cloud clears")
	check(g.guard_models[3].carry_palm(0).global_position.y<village.pos.y+1.1,"hands leave cheeks after the startle")
	g.receive_state(snapshot)
	# Let the interpolated remote character turn, without advancing the host.
	for i in 6:
		g._process(.05)
	_facing(g.patrol.guards[3],g.guard_models[3],origin)
	# A second blast pulls attention only once its own wave arrives.
	var next:Vector3 = g.world.targets.bridge.pos
	var otto:Dictionary = g.patrol.guards[0]
	g.sabotage.blast(next)
	_advance_guards(2)
	_facing(otto,g.guard_models[0],origin)
	_advance_guards(15)
	_facing(otto,g.guard_models[0],next)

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
	guards()
	await create_timer(2.65).timeout
	g.queue_free()
	await create_timer(.2).timeout
	print(checks," demolition checks, ",failures," failures")
	quit(1 if failures else 0)
