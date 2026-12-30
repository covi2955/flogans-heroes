extends SceneTree
## Completion uses host time and a fixed target, even with two diggers.
var g
var p
var checks := 0
var failures := 0
const HERE := Vector3i(0,-1,-3)

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func start(id:=1,button:="left"):
	g.players[id].state.busy = 0.0
	g.act(id,button)
	check(not g.players[id].state.excavation.is_empty(),"valid dig starts")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.host_save = false
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 600
	await physics_frame
	await physics_frame
	p.warp(Vector3(0,0.01,-9))
	var guard = g.patrol.guards[0]
	guard.pos = p.position + Vector3.BACK*4
	guard.yaw = 0
	guard.bribe = 0
	check(g.patrol.witnesses(guard,p),"spoon test has a witness")
	start()
	g.digging.tick(p,2)
	g.ui.update(0.01,p)
	check(is_equal_approx(g.ui.economy_ui.ring.fraction,0.5),"half-full circle")
	g.act(1,"dig_stop")
	g.digging.tick(p,3)
	check(g.terrain.cells.is_empty() and p.state.dirt==0,"release discards progress")
	start()
	g.ui.toggle_pause()
	check(p.state.excavation.is_empty(),"pause breaks hold")
	g.ui.toggle_pause()
	start()
	g.digging.tick(p,3.99)
	check(g.terrain.cells.is_empty(),"cannot finish a spoon early")
	g.digging.tick(p,0.01)
	check(g.terrain.cells.has(HERE) and p.state.dirt==1,"spoon takes four seconds")
	check(guard.alert==0 and p.state.heat==0 and g.clock.alarm==0,"spoon never attracts a witness")

	p.warp(Vector3(HERE)*3)
	start()
	p.yaw = PI
	g.digging.tick(p,4)
	check(p.state.excavation.is_empty() and g.stock.dug==1,"turning to another wall cancels")
	p.yaw = 0
	start()
	g.add_pow(2,"Partner")
	var other = g.players[2]
	other.warp(p.position)
	start(2)
	g.digging.tick(other,4)
	g.digging.tick(p,4)
	check(g.stock.dug==2 and other.state.dirt==1 and p.state.dirt==1,"only one player gets the same voxel")

	p.state.hands = ["shovel","pick"]
	for slot in 2:
		var tool:String = p.state.hands[slot]
		p.yaw = PI/2 if tool=="shovel" else -PI/2
		var duration := 1.4 if tool=="shovel" else 0.55
		var target = g.dig_target(p)
		start(1,"left" if slot==0 else "right")
		check(p.state.excavation.slot==slot and other.state.hands==["spoon",""],"only the clicked tool controls a dig")
		g.digging.tick(p,duration-0.01)
		check(not g.terrain.cells.has(target),"early "+tool)
		g.act(1,"right_stop" if slot==0 else "left_stop")
		g.digging.tick(p,0.01)
		check(g.terrain.cells.has(target),"completed "+tool)
		check(guard.alert==0,"finishing a dig has no separate sight roll")
	check(g.inventory.risk("pick")>g.inventory.risk("shovel"),"pick draws more attention")
	p.yaw = PI
	start()
	g.punish(p,"Test")
	g.digging.tick(p,10)
	check(p.state.excavation.is_empty() and g.stock.dug==4,"capture cancels unfinished dig")
	print("%d digging checks, %d failures" % [checks,failures])
	g.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
