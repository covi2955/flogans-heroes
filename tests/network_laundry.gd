extends SceneTree
## The passenger joins a loaded cart, steers from hiding and gets launched
## on impact. Both peers must agree on the riders, speed and loose items.
const DOCK := Vector3(-8,0.02,1.5)
enum Stage { JOIN, READY, HIDDEN, STEERING, SPRINT, CRASH, LANDED }

var witness = preload("res://tests/peer_barrier.gd").new()
var stage := Stage.JOIN
var host:bool
var game
var rider
var seat:int

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func press(key:Key,down:=true):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)

func advance() -> bool:
	var c:Dictionary = game.clock.carts[0]
	if stage==Stage.JOIN:
		for id in game.players:
			if id!=1:
				seat = id
				rider = game.players[id]
				if host:
					rider.warp(DOCK)
					rider.state.hands = ["spoon","pick"]
				else:
					game.yaw = PI
					game.tilt = -0.32
				stage = Stage.READY
		return false
	var role:String = rider.state.get("trick",{}).get("role","")
	match stage:
		Stage.READY:
			if c.pusher==1 and c.items==["gun"] and rider.position.distance_to(DOCK)<0.3 and rider.state.hands==["spoon","pick"]:
				if not host:
					press(KEY_L)
					press(KEY_L,false)
				stage = Stage.HIDDEN
		Stage.HIDDEN:
			if c.rider==seat and role=="rider" and not (rider.model.visible if host else game.hands.visible) and game.carts.concealed(rider,{}):
				if not host:
					press(KEY_A)
				stage = Stage.STEERING
		Stage.STEERING:
			if c.lean < -0.5:
				if host:
					press(KEY_W)
					press(KEY_SHIFT)
				else:
					press(KEY_A,false)
				stage = Stage.SPRINT
		Stage.SPRINT:
			if c.speed>7 and c.rider==seat and c.pusher==1:
				stage = Stage.CRASH
		Stage.CRASH:
			if c.has("burst") and role=="toss" and not c.rider and not c.pusher:
				if host:
					press(KEY_W,false)
					press(KEY_SHIFT,false)
				stage = Stage.LANDED
		Stage.LANDED:
			var items := []
			for drop in game.inventory.drops.values():
				items.append(drop.item)
			items.sort()
			return (not c.has("burst") and role=="" and rider.state.hands==["",""] and c.items.is_empty()
				and items==["gun","pick","spoon"] and (not host or rider.model.visible))
	return false

func run():
	var args := OS.get_cmdline_user_args()
	host = args[0]=="host"
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	witness.name = "TestBarrier"
	game.add_child(witness)
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.ui.port.text = args[1]
	game.ui.nickname.text = args[0]
	game.ui.address.text = "127.0.0.1"
	game.start("host" if host else "join")
	if host and game.active:
		for guard in game.patrol.guards:
			guard.bribe = 120.0
		game.me.warp(Vector3(-9.4,0.02,3))
		game.yaw = -PI/2
		game.tilt = -0.32
		game.me.state.hands = ["gun",""]
		await physics_frame
		await physics_frame
		game.link.act("left")
		await create_timer(0.4).timeout
		press(KEY_F)
		press(KEY_F,false)
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+24000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if game.active and advance():
			print("PASS ",args[0]," saw boarding, lean, sprint, flying passenger and three drops")
			witness.finish(1)
			return
	push_error("%s stalled at %s, %s, %s"%[args[0],Stage.keys()[stage],game.clock.carts[0],game.ui.feed.text])
	quit(1)
