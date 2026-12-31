extends SceneTree
## Headless host simulation of both extraction types.
var g
var p
var rescues
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func order(player):
	player.state.busy = 0.0
	g.act(g.players.find_key(player),"use")

func ready_grid():
	await physics_frame
	await physics_frame
	if not g.patrol.initialized:
		g.patrol.build_grid()
	rescues.render(.25)

func pilot():
	rescues.start("pilot")
	await ready_grid()
	var r:Dictionary = g.clock.rescue
	check(r.site in rescues.CLEARINGS and r.hunters.size()==2,"pilot and two searchers in the woods")
	check(rescues._scene.smoke.size()>0 and rescues._scene.squad.size()==2,"wreckage and guard models")
	rescues.start("vip")
	check(g.clock.rescue.kind=="pilot","cannot overwrite active extraction")
	order(p)
	check(r.leader=="" and rescues.hint(p)=="","no distant orders")
	var guard:Dictionary = r.hunters[0]
	var origin:Vector3 = guard.pos
	for i in 120:
		rescues.tick(.1)
	check(guard.pos.distance_to(origin)>4 and not g.clock.rescue.is_empty(),"searchers sweep without instant discovery")
	p.warp(r.pos+Vector3.LEFT)
	check(rescues.hint(p).contains("follow"),"offer to follow")
	order(p)
	check(r.leader==p.state.name and not r.hidden,"order accepted")
	var start:Vector3 = r.pos
	p.warp(start+Vector3.FORWARD*5)
	for i in 9:
		rescues.tick(.1)
	check(start.distance_to(r.pos)>2,"escort walks to leader")
	order(p)
	check(r.hidden and r.leader=="" and r.speed==0,"stay crouches")
	var friend = g.players[2]
	friend.warp(r.pos+Vector3.RIGHT)
	order(friend)
	check(r.leader==friend.state.name,"friend takes over")
	g.remove_pow(2)
	rescues.tick(.05)
	check(r.hidden and r.leader=="","escort hides after disconnect")
	guard.pos = r.pos+Vector3.BACK*6
	guard.yaw = 0.0
	guard.alert = 0.0
	check(not rescues._seen(guard,r),"crouching shortens detection distance")
	order(p)
	rescues.tick(.05)
	check(guard.shock>0 and guard.alert>0,"hunter spots exposed pilot")
	var packet = bytes_to_var(var_to_bytes(g.snapshot()))
	check(packet.clock.rescue.leader==p.state.name and packet.clock.rescue.hunters[0].alert>0,"replicated escort and pursuit")
	var previous:float = guard.pos.distance_to(r.pos)
	for i in 14:
		rescues.tick(.1)
	check(guard.pos.distance_to(r.pos)<previous,"hunter pursues")
	for i in 35:
		rescues.tick(.1)
	check(g.clock.rescue.is_empty() and rescues.objective()=="" and g.intel.data.score==0,"capture ends mission without reward")

func courier():
	rescues.start("vip")
	await ready_grid()
	var r:Dictionary = g.clock.rescue
	check(r.pos==Vector3(0,0,87) and r.hunters.is_empty(),"VIP waits in far south")
	p.warp(r.pos+Vector3.RIGHT)
	order(p)
	g.save_game()
	var copy:Dictionary = r.duplicate(true)
	r.pos = Vector3.ZERO
	check(g.load_game() and g.clock.rescue==copy,"save restores escort and deadline")
	r = g.clock.rescue
	# Walk the final stretch rather than starting inside the success zone.
	await ready_grid()
	r.pos = g.world.CONTACT+Vector3.BACK*4
	p.warp(g.world.CONTACT+Vector3.BACK)
	for i in 35:
		rescues.tick(.1)
	check(g.clock.rescue.is_empty() and g.intel.data.score==600,"safe arrival scores exactly once")
	rescues.start("pilot")
	await ready_grid()
	r = g.clock.rescue
	r.pos = g.world.CONTACT+Vector3.BACK*2
	order(p)
	rescues.tick(.1)
	check(g.clock.rescue.is_empty() and g.intel.data.score==1400,"pilot awards 800 shared intel")
	rescues.start("vip")
	rescues.tick(rescues.DURATION)
	check(g.clock.rescue.is_empty() and g.intel.data.score==1400,"expired extraction awards nothing")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.save_path = "user://rescues-%d.save"%OS.get_process_id()
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.add_pow(2,"Escort")
	p = g.me
	rescues = g.rescues
	await pilot()
	await courier()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(.65).timeout
	g.queue_free()
	await create_timer(.25).timeout
	print("%d extraction checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
