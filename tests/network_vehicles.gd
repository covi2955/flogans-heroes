extends SceneTree
## Guest steals the jeep and drives north through the camp gate.
const START := Vector3(-1.54,0.02,-9)
enum Stage { JOIN, READY, SEATED, GATE, ROAD, PARKED }
var witness = preload("res://tests/peer_barrier.gd").new()
var stage := Stage.JOIN
var host:bool
var game
var driver
var id:int

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func press(key:Key,down:=true):
	if host:
		return
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)

func advance() -> bool:
	if stage==Stage.JOIN:
		for peer in game.players:
			if peer!=1:
				driver = game.players[peer]
				id = peer
				if host:
					driver.warp(START)
				else:
					game.yaw = -PI/2
					game.tilt = -0.32
				stage = Stage.READY
		return false
	var car:Dictionary = game.vehicles.get_car(game.clock.get("test_jeep",0))
	if car.is_empty():
		return false
	match stage:
		Stage.READY:
			if driver.position.distance_to(START)<0.35:
				press(KEY_F)
				press(KEY_F,false)
				stage = Stage.SEATED
		Stage.SEATED:
			if car.stolen and car.pilot==id and driver.state.has("trick") and game.vehicles._views[car.id]._driver:
				press(KEY_W)
				press(KEY_SHIFT)
				stage = Stage.GATE
		Stage.GATE:
			if car.pos.z < -14 and car.pilot==id and game.world.gate_open and car.speed>6:
				stage = Stage.ROAD
		Stage.ROAD:
			if car.pos.z < -26 and not game.world.gate_open:
				press(KEY_W,false)
				press(KEY_SHIFT,false)
				press(KEY_F)
				press(KEY_F,false)
				stage = Stage.PARKED
		Stage.PARKED:
			return car.stolen and not car.pilot and not driver.state.has("trick") and car.speed==0 and driver.position.distance_to(car.pos)>1.1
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
		game.clock.test_jeep = game.vehicles.spawn("jeep",Vector3(0,0,-9),0)
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+18000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if game.active and advance():
			print("PASS ",args[0]," saw theft, seated guest, open gate, closed gate and parking")
			witness.finish(1)
			return
	push_error("%s stalled at %s, %s"%[args[0],Stage.keys()[stage],game.clock.vehicles])
	quit(1)
