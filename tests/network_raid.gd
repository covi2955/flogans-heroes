extends SceneTree
## Run via tests/network_raid.sh. Only the host prepares terrain and moves actors.
## The builder places a door through the normal RPC before the late joiner connects.
const SHAFT := Vector3i(0, -1, 1)
const HALL := Vector3i(0, -1, 0)
const PRESS := HALL + Vector3i.RIGHT
const SAFE := HALL + Vector3i.FORWARD
const STILL := SAFE + Vector3i.FORWARD
const DOOR := HALL + SAFE

enum Stage { BUILD, VERIFY_MAP, WAIT_CLIENTS, DRINK, READY, DESCENDED, WHISTLED }
var stage := Stage.BUILD
var role: String
var game
var barrier = preload("res://tests/peer_barrier.gd").new()

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	role = args[0]
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	barrier.name = "TestBarrier"
	game.add_child(barrier)
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.ui.port.text = args[1]
	game.ui.nickname.text = role
	game.ui.code.text = "raid"
	game.ui.address.text = "127.0.0.1"
	game.start("host" if role == "host" else "join")
	if role == "host" and game.active:
		prepare_camp()
		print("SERVER_READY")
	elif role == "late":
		stage = Stage.VERIFY_MAP

	var deadline := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if not is_instance_valid(game):
			push_error(role + " lost the session")
			quit(1)
			return
		if not game.active:
			continue
		var guard = game.patrol.guards[0]
		match stage:
			Stage.BUILD:
				build()
			Stage.VERIFY_MAP:
				verify_map()
			Stage.WAIT_CLIENTS:
				if clients_ready():
					start_raid()
					stage = Stage.READY
			Stage.DRINK:
				if game.me.state.busy<=0 and game.me.state.hands==["spoon","bottle"]:
					game.link.act("right")
					stage = Stage.READY
			Stage.READY:
				if guard.phase == "descend" and guard.pos.y < -0.3:
					print("DESCENDING ",role)
					stage = Stage.DESCENDED
			Stage.DESCENDED:
				if guard.phase == "whistle" and guard.pos.y < -2.7:
					print("WHISTLING ",role)
					stage = Stage.WHISTLED
			Stage.WHISTLED:
				if raid_complete():
					print("PASS ", role, " saw descent, whistle and selective collapse")
					barrier.finish(2)
					return

	push_error("%s timed out at %s" % [role, Stage.keys()[stage]])
	quit(1)

func prepare_camp():
	for guard in game.patrol.guards:
		guard.bribe = 120.0
	for cell in [SHAFT, HALL, PRESS, SAFE, STILL]:
		game.terrain.dig(cell, cell == SHAFT)
		game.terrain.brace(cell)
	game.machines[PRESS] = {"kind": "press", "remaining": 0.0}
	game.machines[STILL] = {"kind": "still", "remaining": 0.0}
	game.stock.wood = 2
	game.dirty = true

func build():
	if role == "host":
		for pawn in game.players.values():
			if pawn.state.name == "builder":
				pawn.warp(Vector3(HALL) * game.terrain.CELL + Vector3.UP * 0.04)
				stage = Stage.VERIFY_MAP
	elif game.me.position.y < -2.7 and game.terrain.cell_at(game.me.position) == HALL:
		if not passage_clear():
			return
		game.yaw = 0.0
		game.tilt = 0.0
		game.link.act("bulkhead")
		print("BULKHEAD_REQUEST")
		stage = Stage.VERIFY_MAP

func passage_clear() -> bool:
	var start = Vector3(HALL) * game.terrain.CELL + Vector3.UP
	return game.clear_line(start, start + Vector3.FORWARD * game.terrain.CELL)

func verify_map():
	if game.stock.wood != 0 or not game.tunnels.doors.get(DOOR, false):
		return
	for cell in [SHAFT, HALL, PRESS, SAFE, STILL]:
		if not game.terrain.cells.get(cell, {}).get("braced", false):
			return
	if not game.machines.has_all([PRESS, STILL]) or passage_clear():
		return
	if role == "host":
		print("BULKHEAD_BUILT")
		stage = Stage.WAIT_CLIENTS
	elif game.me.state.busy <= 0:
		# Both clients acknowledge the map through gameplay, using one bottle each.
		game.link.act("draw_bottle")
		stage = Stage.DRINK

func clients_ready() -> bool:
	if game.stock.booze!=0 or game.players.size()!=3:
		return false
	for pawn in game.players.values():
		if pawn!=game.me and (pawn.state.drunk<=0 or pawn.state.hands!=["spoon",""]):
			return false
	return true

func start_raid():
	var guard = game.patrol.guards[0]
	guard.pos = game.center(SHAFT)
	guard.bribe = 0.0
	guard.pause = 0.0
	guard.repath = 0.0
	game.patrol.sight_clock = 0.0

func raid_complete() -> bool:
	var cells = game.terrain.cells
	return (cells.size() == 2 and cells.has_all([SAFE, STILL])
		and game.tunnels.doors.is_empty()
		and game.machines.size() == 1 and game.machines.get(STILL, {}).get("kind") == "still")
