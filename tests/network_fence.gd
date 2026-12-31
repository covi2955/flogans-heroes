extends SceneTree
## The guest uses the real interact key. The host must see the interrupted
## lift, the crossing, and a second attempt spotted by a turning guard.
const SITE := Vector3(-7.5,0.02,-17)
const LOOKOUT := Vector3(-4,0,-14.5)
enum Stage { JOIN, READY, PARTIAL, CANCELLED, CROSSING, OUTSIDE, RESET, LIFTING, ALERT, CHASE, CAUGHT }

class Witness:
	extends "res://tests/peer_barrier.gd"
	var confirmed := -1

	@rpc("any_peer","reliable")
	func observed(step:int):
		if multiplayer.is_server():
			confirmed = step

var witness := Witness.new()
var game
var host: bool
var prisoner
var stage := Stage.JOIN

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func interact(pressed:bool):
	if host:
		return
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.keycode = KEY_F
	event.pressed = pressed
	Input.parse_input_event(event)

func both_saw() -> bool:
	if host:
		return witness.confirmed>=stage
	witness.observed.rpc_id(1,stage)
	return true

func advance() -> bool:
	if stage==Stage.JOIN:
		for p in game.players.values():
			if p.state.name=="runner":
				prisoner = p
				if host:
					p.warp(SITE)
				else:
					game.yaw = 0.0
					game.tilt = -0.5
				stage = Stage.READY
		return false
	var guard:Dictionary = game.patrol.guards[0]
	var state:Dictionary = prisoner.state
	var fence:Dictionary = state.get("fence",{})
	var inside:bool = game.inside(prisoner.position)
	# The prisoner steps closer to the rail during a lift, even when cancelled.
	var ready:bool = inside and prisoner.position.distance_to(SITE)<0.6 and fence.is_empty() and state.busy<=0
	match stage:
		Stage.READY:
			if ready:
				interact(true)
				stage = Stage.PARTIAL
		Stage.PARTIAL:
			if fence.get("lift",0.0)>0.2 and fence.get("crossing",0.0)==0.0 and inside:
				interact(false)
				stage = Stage.CANCELLED
		Stage.CANCELLED:
			if ready and not state.wanted and game.security.points==0:
				interact(true)
				stage = Stage.CROSSING
		Stage.CROSSING:
			if fence.get("crossing",0.0)>0 and fence.crossing<1:
				stage = Stage.OUTSIDE
		Stage.OUTSIDE:
			if (not inside and prisoner.position.z < -18.75 and fence.is_empty() and not state.wanted
					and game.security.points==0 and state.hands==["spoon",""] and both_saw()):
				interact(false)
				if host:
					# Restage the same approach, with Otto looking the other way.
					prisoner.warp(SITE)
					guard.pos = LOOKOUT
					guard.yaw = PI
					guard.bribe = 0.0
					guard.pause = 60.0
				stage = Stage.RESET
		Stage.RESET:
			if ready and guard.pos.distance_to(LOOKOUT)<0.1 and guard.bribe<=0:
				interact(true)
				stage = Stage.LIFTING
		Stage.LIFTING:
			if fence.get("lift",0.0)>0.2 and not state.wanted and both_saw():
				if host:
					var direction:Vector3 = prisoner.position-guard.pos
					guard.yaw = atan2(-direction.x,-direction.z)
				stage = Stage.ALERT
		Stage.ALERT:
			if (inside and fence.is_empty() and state.wanted and guard.suspect==state.name
					and game.patrol.level(guard)==game.patrol.Level.ALERT and game.security.points==1
					and game.clock.phase=="FREE" and state.capture==0):
				interact(false)
				stage = Stage.CHASE
		Stage.CHASE:
			if guard.chase=="run" and guard.pos.distance_to(LOOKOUT)>0.25 and inside:
				stage = Stage.CAUGHT
		Stage.CAUGHT:
			return game.stock.caught==1 and (state.capture>0 or state.jail>0)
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
			guard.bribe = 90.0
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+40000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(game):
			break
		if game.active and advance():
			print("PASS ",args[0]," saw cancelled lift, unseen escape, Alert pursuit and capture")
			witness.finish(1)
			return
	if is_instance_valid(prisoner):
		print("Position ",prisoner.position," fence ",prisoner.state.get("fence"),
			" guard ",game.patrol.guards[0]," last notice ",game.ui.feed.text)
	push_error("%s failed at %s"%[args[0],Stage.keys()[stage]])
	quit(1)
