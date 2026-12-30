extends SceneTree
## Standalone headless test. Run with a disposable XDG_DATA_HOME.
var g
var p
var failures = 0
var checked = 0
func _initialize():
	run.call_deferred()

func check(ok,label):
	checked += 1
	if not ok:
		failures += 1
		push_error(label)

func act(key):
	p.state.busy = 0.0
	g.act(1,key)

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://test-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 60.0
	await physics_frame
	await physics_frame
	var cell = Vector3i(-4,-1,3)
	g._prop(1,p,"stash")
	check(g.stock.wood==3,"daily supply")
	act("dig")
	check(g.terrain.cells.has(cell),"surface dig")
	for i in 68:
		p.walk(1.0/60)
		await physics_frame
	check(absf(p.position.y+3)<0.12,"falls into voxel")
	act("brace")
	check(g.terrain.cells[cell].braced and g.stock.wood==2,"brace")
	act("cover")
	check(g.terrain.cells[cell].hidden and g.stock.wood==1,"conceal")
	act("cover")
	act("climb")
	check(p.position.y>0,"exit")
	act("climb")
	check(p.position.y< -2,"enter")
	p.tilt=-1.32
	act("dig")
	check(g.terrain.cells.has(cell+Vector3i.DOWN),"dig under tunnel")
	p.warp(Vector3(cell+Vector3i.DOWN)*3)
	p.tilt=1.32
	act("climb")
	check(absf(p.position.y+3)<0.12,"climb from deep shaft")
	p.tilt=0
	act("dig")
	var room = cell+Vector3i.FORWARD
	check(g.terrain.cells.has(room),"horizontal dig")
	p.warp(Vector3(room)*3)
	g.stock.wood=6
	act("brace")
	act("press")
	act("use")
	check(g.machines[room].remaining>0,"press running")
	g.machines[room].remaining=0.01
	g.simulate(0.02)
	check(g.stock.goods==2,"press output")
	g._prop(1,p,"buyer")
	check(g.stock.cash==20 and g.stock.goods==0,"sell")
	g._prop(1,p,"shop")
	check(g.stock.wood==8 and g.stock.cash==14,"buy")
	g._prop(1,p,"rescue")
	g._prop(1,p,"escape")
	check(g.stock.rescues==1 and g.stock.cash==39,"rescue")
	act("drink")
	check(p.state.drunk>0,"drink")
	var dog = g.patrol.guards[2]
	dog.bribe = 0
	g._bribe(1,p,dog)
	check(g.stock.bones==0 and dog.bribe>0,"bribe dog")
	for id in g.world.props:
		if g.world.props[id].kind=="bed":
			for i in g.world.props[id].max:
				g._prop(1,p,id)
			break
	check(p.state.jail>0 and p.position==g.world.jail,"bed collapse")
	p.state.jail=0.01
	g._tick_pow(p,0.02)
	check(p.state.jail==0 and p.position.distance_to(g.world.release_pos)<1,"release")
	g.punish(p,"Repeat offender")
	check(p.state.duty>0,"extra duty")
	g._prop(1,p,"duty")
	check(p.state.duty==0,"report")
	p.warp(Vector3(-12,-3,6))
	p.yaw=PI
	act("bulkhead")
	check(g.tunnels.doors.get(room+cell,false),"bulkhead protects the press")
	g.raise_alarm(100)
	g._schedule(41)
	check(g.clock.phase=="SEARCH","miss roll call")
	var guard = g.patrol.guards[0]
	guard.bribe=0
	guard.pos=Vector3(-12,0,9)
	g.patrol.sight_clock=0
	g.patrol.tick(0.1)
	check(g.terrain.cells.has(cell) and guard.phase=="approach","search spots exposed shaft")
	for i in 90:
		g.patrol.tick(0.1)
	check(not g.terrain.cells.has(cell) and not g.terrain.cells.has(cell+Vector3i.DOWN),"raid destroys exposed ladder network")
	check(g.terrain.cells.has(room) and g.machines.has(room),"disguised room survives")
	p.warp(Vector3.ZERO)
	g._schedule(0.2)
	check(g.clock.phase=="FREE","check in")
	g.save_game()
	g.stock.wood=200
	check(g.load_game() and g.stock.wood!=200 and g.machines.has(room),"save restore")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(1.4).timeout
	print("%d camp checks, %d failures"%[checked,failures])
	quit(1 if failures else 0)
