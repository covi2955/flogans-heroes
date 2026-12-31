extends SceneTree
## Run via bash tests/network_intel.sh hijinks. A guest plants and steers
## the daisy, gets drenched by the host, puts on both disguise pieces
## and pulls a roll-call dummy's string for the absent host.
const ROOM := Vector3i(0,-1,-2)
enum Stage { JOIN, PLANT, LOOK, POUR, EXIT, UNIFORM, MUSTACHE, DUMMY, ROLL_CALL, PULL, ANSWER, DONE }
var stage := Stage.JOIN
var host:bool
var g
var guest

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func pull_string(pressed:bool):
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.pressed = pressed
	g._input(event)

func advance():
	if g.players.size()!=2:
		return
	if not guest:
		guest = g.players.values().filter(func(p): return p!=g.players[1]).front()
	var s = guest.state
	var site:Dictionary = g.clock.get("scopes",{}).get(ROOM,{})
	var doll:Dictionary = g.clock.get("dummies",{}).get(1,{})
	var driver = g.players[1]
	match stage:
		Stage.JOIN:
			if host:
				guest.warp(Vector3(0,-2.98,-6))
				s.hands = ["uniform","periscope"]
			elif guest.position.y< -2 and s.hands[1]=="periscope":
				g.link.act("right")
			else:
				return
			stage = Stage.PLANT
		Stage.PLANT:
			if site.is_empty():
				return
			if host:
				if not g.inventory.give(guest,"mustache",1):
					return
			elif s.hands[1]=="mustache":
				g.link.act("use")
			else:
				return
			stage = Stage.LOOK
		Stage.LOOK:
			if s.get("trick",{}).get("cell")!=ROOM or guest.position.y> -2:
				return
			if host:
				if absf(site.yaw-.78)>.01 or absf(site.pitch-.21)>.01:
					return
				g.link.act("use")
			elif g.cam.position.y>1:
				g.yaw = .78
				g.tilt = .21
			else:
				return
			stage = Stage.POUR
		Stage.POUR:
			if not site.has("pour"):
				return
			if host:
				if not g.scope._models[ROOM].can.visible:
					return
			elif g.scope._mask.material.get_shader_parameter("fog")>.7:
				g.link.act("use")
			else:
				return
			stage = Stage.EXIT
		Stage.EXIT:
			if s.has("trick"):
				return
			if not host:
				if g.cam.position.y>0 or g.scope._mask.visible:
					return
				g.link.act("left")
			stage = Stage.UNIFORM
		Stage.UNIFORM:
			if s.get("uniform",false) and s.busy<=0:
				if not host:
					g.link.act("right")
				stage = Stage.MUSTACHE
		Stage.MUSTACHE:
			if not s.get("mustache",false) or s.busy>0:
				return
			if host:
				if s.hands!=["",""] or not (guest.model.uniform and guest.model.mustache):
					return
				guest.warp(Vector3(0,.02,1.3))
				g.inventory.give(guest,"dummy",0)
			elif s.hands[0]=="dummy" and guest.position.y>-.2:
				g.yaw = 0
				g.tilt = -.24
				g.link.act("left")
			else:
				return
			stage = Stage.DUMMY
		Stage.DUMMY:
			if doll.is_empty() or s.hands[0]!="":
				return
			if host:
				g.roll_call()
			stage = Stage.ROLL_CALL
		Stage.ROLL_CALL:
			if g.clock.phase!="ROLL CALL" or not s.present or driver.state.present:
				return
			if not host:
				pull_string(true)
			stage = Stage.PULL
		Stage.PULL:
			if doll.get("operator")!=g.players.find_key(guest) or s.get("trick",{}).get("friend")!=1:
				return
			if not host:
				if not g.dummies.hint(guest).contains("RELEASE") or not g.dummies.models[1].string.visible:
					return
				pull_string(false)
			stage = Stage.ANSWER
		Stage.ANSWER:
			if doll.get("answered")!=driver.state.name or s.has("trick") or doll.has("operator"):
				return
			if driver.position.length()>4.2 and driver.state.present and g.clock.phase=="FREE":
				stage = Stage.DONE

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
		g.terrain.dig(ROOM,false)
		g.terrain.brace(ROOM)
		g.me.warp(Vector3(0,.02,-4.6))
		g.tilt = -.32
		for guard in g.patrol.guards:
			guard.bribe = 90.0
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(g):
			break
		if g.active:
			advance()
			if stage==Stage.DONE:
				print("PASS ",args[0]," saw guest periscope, watering, withdrawal, uniform, mustache and roll-call stand-in")
				if host:
					await create_timer(.6).timeout
				g.multiplayer.multiplayer_peer.close()
				g.queue_free()
				await create_timer(.25).timeout
				quit()
				return
	push_error("%s failed at %s"%[args[0],Stage.keys()[stage]])
	quit(1)
