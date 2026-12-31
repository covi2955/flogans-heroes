extends SceneTree
## Start before the client connects. Compare the original downbeat over ENet
## and use real hand presses for a duet, solo, stop and abrupt disconnect.
## Run with bash tests/network_intel.sh band.
enum Stage { OPENING, JOIN, DUET, SOLO, SILENCE, ENCORE, LEAVE }

class Witness:
	extends Node
	var confirmed := -1
	var opening := {}
	var dismissed := false

	@rpc("any_peer","reliable")
	func observed(step:int,first:Dictionary):
		if multiplayer.is_server() and first==opening:
			confirmed = step

	@rpc("authority","reliable")
	func dismiss():
		dismissed = true

var witness := Witness.new()
var g
var host:bool
var guest
var stage := Stage.OPENING
var solo_attention := 0.0

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func play(pressed:bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT if host else MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	Input.parse_input_event(event)

func advance() -> bool:
	var guard:Dictionary = g.patrol.guards[0]
	var count:int = guard.get("musicians",0)
	var clapping:bool = guard.get("clapping",false)
	var song:Dictionary = g.clock.get("band",{})
	var lead:int = g.players[1].state.play_slot
	var same:bool = song==witness.opening
	match stage:
		Stage.OPENING:
			if lead==0 and song.get("song")==1 and g.band.beat()>=2 and count==1 and clapping:
				witness.opening = song.duplicate()
				solo_attention = g.band.attention(guard)
				if host:
					print("SERVER_READY")
				stage = Stage.JOIN
		Stage.JOIN:
			if g.players.size()==2:
				guest = g.players.values().filter(func(p): return p!=g.players[1])[0]
				if host:
					guest.warp(Vector3(1.5,0.02,0))
					g.inventory.give(guest,"violin",1)
				if guest.state.hands[1]=="violin" and same:
					if not host:
						play(true)
					stage = Stage.DUET
		Stage.DUET:
			if lead==0 and guest.state.play_slot==1 and same and count==2 and clapping and g.band.attention(guard)<solo_attention:
				if host:
					if witness.confirmed!=stage:
						return false
					play(false)
				else:
					witness.observed.rpc_id(1,stage,witness.opening)
				stage = Stage.SOLO
		Stage.SOLO:
			if lead<0 and guest.state.play_slot==1 and same and count==1 and clapping and g.band.attention(guard)==solo_attention:
				if not host:
					play(false)
				stage = Stage.SILENCE
		Stage.SILENCE:
			if song.is_empty() and count==0 and not clapping and guest.state.play_slot<0:
				if not host:
					play(true)
				stage = Stage.ENCORE
		Stage.ENCORE:
			if song.get("song")==0 and song.start>witness.opening.start and guest.state.play_slot==1 and count==1 and clapping:
				if host:
					witness.dismiss.rpc()
				stage = Stage.LEAVE
		Stage.LEAVE:
			if not host:
				return witness.dismissed
			return g.players.size()==1 and song.is_empty() and count==0 and not clapping
	return false

func run():
	var args := OS.get_cmdline_user_args()
	host = args[0]=="host"
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	witness.name = "TestBarrier"
	g.add_child(witness)
	g.host_save = false
	g.ui.resume.button_pressed = false
	g.ui.port.text = args[1]
	g.ui.nickname.text = args[0]
	g.ui.address.text = "127.0.0.1"
	g.start("host" if host else "join")
	if host and g.active:
		g.me.warp(Vector3(0,0.02,0))
		g.me.state.hands = ["guitar",""]
		g.me.state.tune = 1
		g.patrol.guards[0].pos = Vector3(0,0,2)
		play(true)
	var deadline := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(g):
			break
		if g.active and advance():
			print("PASS ",args[0]," saw synced duet, guard distraction, handoff, stop and encore")
			g.multiplayer.multiplayer_peer.close()
			g.queue_free()
			await create_timer(0.3).timeout
			quit()
			return
	if is_instance_valid(g):
		print("Opening ",witness.opening," clock ",g.clock," guard ",g.patrol.guards[0])
	push_error("%s failed at %s"%[args[0],Stage.keys()[stage]])
	quit(1)
