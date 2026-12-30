extends SceneTree
## Excavate and traverse an escape route under the locked north gate.
var g
func _initialize():
	run.call_deferred()

func dig():
	g.me.state.busy = 0
	g.act(1,"left")
	g.digging.tick(g.me,4.1)

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.host_save = false
	g.ui.resume.button_pressed = false
	g.start("solo",{"wood":20})
	g.set_physics_process(false)
	for guard in g.patrol.guards:
		guard.bribe = 90
	var p = g.me
	p.warp(Vector3(0,0.05,-9))
	await physics_frame
	await physics_frame
	dig()
	await physics_frame
	for i in 140:
		g.set_move(1,Vector2.DOWN,0,0,false,false)
		p.walk(1.0/60)
		if not p.ladder.active():
			break
	if p.position.y> -2.9:
		return fail("never entered shaft")
	for i in 5:
		p.state.busy = 0
		g.act(1,"brace")
		dig()
		for j in 43:
			p.axis = Vector2.UP
			p.input_age = 0
			p.walk(1.0/60)
			await physics_frame
	if p.position.z> -23:
		return fail("tunnel blocked")
	p.tilt = 1.2
	p.axis = Vector2.ZERO
	dig()
	await physics_frame
	p.state.busy = 0
	g.act(1,"climb")
	for i in 170:
		g.set_move(1,Vector2.UP,0,1.2,false,false)
		p.walk(1.0/60)
		if not p.ladder.active():
			break
	if p.position.y < -0.05 or g.inside(p.position):
		return fail("exit failed")
	await create_timer(1.0).timeout
	print("PASS  Escape from camp ",p.position)
	quit()

func fail(note):
	push_error(note+str(g.me.position))
	quit(1)
