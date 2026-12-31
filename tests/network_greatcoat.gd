extends SceneTree
## Run with bash tests/network_intel.sh greatcoat. The guest accepts the
## invitation, looks toward Otto, salutes, then disconnects while mounted.
enum Stage { INVITE, JOIN, INSPECT, PASS, EXIT }
var g
var host:bool
var stage := Stage.INVITE

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func click(button:MouseButton):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	g._input(event)
	event.pressed = false
	g._input(event)

func advance() -> bool:
	var driver = g.players[1]
	var officer:Dictionary = driver.state.get("trick",{})
	if stage==Stage.EXIT:
		return g.players.size()==1 and officer.is_empty() and driver.state.hands[1]=="greatcoat"
	if g.players.size()!=2:
		return false
	var guest = g.players.values().filter(func(p): return p!=driver)[0]
	var guard:Dictionary = g.patrol.guards[0]
	match stage:
		Stage.INVITE:
			if host:
				guest.warp(Vector3(0,0,1.6))
				click(MOUSE_BUTTON_RIGHT)
				stage = Stage.JOIN
			elif officer.has("offer") and g.clock.elapsed>officer.offer-g.coat.INVITE_TIME+0.4 and g.coat.hint(g.me).contains("Climb"):
				var event := InputEventKey.new()
				event.physical_keycode = KEY_F
				event.pressed = true
				g._input(event)
				stage = Stage.JOIN
		Stage.JOIN:
			if officer.get("partner")==g.players.find_key(guest) and guest.state.get("trick",{}).get("partner")==1:
				if host:
					guard.bribe = 0
					guard.pos = Vector3(0,0,-3.6)
					guard.yaw = PI
					guard.pause = 5.0
					g.patrol.sight_clock = 0.0
				stage = Stage.INSPECT
		Stage.INSPECT:
			if officer.get("challenge",{}).get("guard")==guard.label:
				if not host:
					click(MOUSE_BUTTON_LEFT)
				stage = Stage.PASS
		Stage.PASS:
			if officer.get("passed",{}).has(guard.label) and not driver.state.wanted and not guest.state.wanted:
				if not host:
					return g.cam.position.y>2.4 and not driver.model.visible
				stage = Stage.EXIT
	return false

func run():
	var args := OS.get_cmdline_user_args()
	host = args[0]=="host"
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	g.host_save = false
	g.ui.resume.button_pressed = false
	g.ui.port.text = args[1]
	g.ui.nickname.text = args[0]
	g.ui.address.text = "127.0.0.1"
	g.start("host" if host else "join")
	if host and g.active:
		g.me.warp(Vector3(0,0.02,0))
		g.me.state.hands = ["spoon","greatcoat"]
		for guard in g.patrol.guards:
			guard.bribe = 60.0
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(g):
			break
		if g.active and advance():
			print("PASS ",args[0]," verified pairing, guard challenge and salute",", clean disconnect" if host else ", officer view")
			g.multiplayer.multiplayer_peer.close()
			g.queue_free()
			await create_timer(0.3).timeout
			quit()
			return
	if is_instance_valid(g):
		print("Driver ",g.players[1].state," guard ",g.patrol.guards[0])
	push_error("%s failed at %s"%[args[0],Stage.keys()[stage]])
	quit(1)
