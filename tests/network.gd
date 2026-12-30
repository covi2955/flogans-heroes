extends SceneTree
## Run via tests/network.sh. Each instance owns a real ENet socket.
enum Dig { START, PARTIAL, CANCEL, FINISH, DESCEND, HOLD, LAND, BRACE }
var game
var server
var joiner
var stage = 0
var cell = Vector3i(-4,-1,3)
var late = false
var limit = 0
var release_at = 0
var saw_hold := false
var barrier = preload("res://tests/peer_barrier.gd").new()

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	server = args.has("host")
	joiner = args.has("dig")
	late = args.has("late")
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	barrier.name = "TestBarrier"
	game.add_child(barrier)
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.ui.port.text = args[1]
	game.ui.nickname.text = args[0]
	game.ui.code.text = "tester"
	game.ui.address.text = "127.0.0.1"
	limit = Time.get_ticks_msec()+40000
	if server:
		game.start("host",{"wood":8})
		print("SERVER_READY")
	else:
		game.start("join")
	while Time.get_ticks_msec()<limit:
		await process_frame
		if not is_instance_valid(game):
			push_error("Session lost")
			quit(1)
			return
		if not game.active:
			continue
		var now = Time.get_ticks_msec()
		if server:
			if not saw_hold:
				for prisoner in game.players.values():
					if prisoner.state.name=="dig" and prisoner.state.ladder==cell and prisoner.position.y < -0.8 and prisoner.position.y > -2.65 and is_zero_approx(prisoner.velocity.y):
						saw_hold = true
						print("LADDER_HOLD_CONFIRMED")
			if saw_hold and game.terrain.cells.has(cell) and game.terrain.cells[cell].braced and stage==0:
				print("BRACE_CONFIRMED")
				stage = 1
			if stage==1 and saw_drink():
				print("PASS host")
				barrier.finish(5)
				return
		elif joiner:
			if advance_digger(now):
				print("PASS dig")
				barrier.finish(5)
				return
		elif late and stage==0 and game.players.size()==6 and game.terrain.cells.has(cell) and game.terrain.cells[cell].braced and game.stock.wood==7:
			game.link.act("draw_bottle")
			stage=1
		elif late and stage==1 and game.me.state.hands==["spoon","bottle"] and game.me.state.busy<=0:
			game.link.act("right")
			stage=2
		elif late and stage==2 and saw_drink():
			print("PASS late")
			barrier.finish(5)
			return
		elif not late and saw_drink():
			print("PASS ",args[0])
			barrier.finish(5)
			return
	push_error("Network timeout for %s in stage %s"%[args[0],Dig.keys()[stage] if joiner else str(stage)])
	quit(1)

func saw_drink() -> bool:
	if game.stock.booze!=1 or game.players.size()!=6:
		return false
	for prisoner in game.players.values():
		var s = prisoner.state
		if s.name=="late":
			return s.drunk>0 and s.hands==["spoon",""]
	return false

func advance_digger(now:int) -> bool:
	var state = game.me.state
	var dug = game.terrain.cells.has(cell)
	match stage:
		Dig.START:
			print("DIG_REQUEST")
			hold_mouse(true)
			stage = Dig.PARTIAL
		Dig.PARTIAL:
			# Only a host snapshot can confirm this progress to a joining player.
			if state.excavation.get("elapsed",0.0)>=0.35 and state.excavation.slot==0 and not dug and state.dirt==0:
				hold_mouse(false)
				stage = Dig.CANCEL
		Dig.CANCEL:
			if state.excavation.is_empty() and state.busy<=0 and not dug and state.dirt==0:
				print("DIG_CANCEL_CONFIRMED")
				hold_mouse(true)
				stage = Dig.FINISH
		Dig.FINISH:
			if dug and state.dirt==1 and state.ladder==cell:
				hold_mouse(false)
				descend(true)
				stage = Dig.DESCEND
		Dig.DESCEND:
			if game.me.position.y < -1.2:
				descend(false)
				release_at = now + 450
				stage = Dig.HOLD
		Dig.HOLD:
			if now>=release_at:
				descend(true)
				stage = Dig.LAND
		Dig.LAND:
			if game.me.target.y < -2.92 and not game.me.ladder.active():
				descend(false)
				game.link.act("brace")
				stage = Dig.BRACE
		Dig.BRACE:
			return dug and game.terrain.cells[cell].braced and saw_drink()
	return false

func hold_mouse(pressed:bool):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)

func descend(pressed:bool):
	# Exercise both local prediction and the normal ENet input channel.
	var event = InputEventKey.new()
	event.physical_keycode = KEY_S
	event.pressed = pressed
	Input.parse_input_event(event)
