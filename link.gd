extends Node
## ENet transport. Only the host can send simulation state. Never accept a player ID
## or a world position as part of a client's control command.
const PORT = 27145
const VERSION = 13

# Leave space for the RPC and ENet headers. Larger camps can exceed one
# datagram even after separating machinery from players and patrols.
class SnapshotStream:
	const CHUNK_BYTES := 1152
	const MAX_UNPACKED := 1048576
	var sequence := -1
	var parts := []
	var missing := 0

	static func encode(state:Dictionary) -> Array[PackedByteArray]:
		var packet := var_to_bytes(state).compress(FileAccess.COMPRESSION_DEFLATE)
		var chunks:Array[PackedByteArray] = []
		for start in range(0,packet.size(),CHUNK_BYTES):
			chunks.append(packet.slice(start,start+CHUNK_BYTES))
		return chunks

	# Parts of one update may arrive in any order. Retain only the newest
	# update in flight, so a lost part never holds up later snapshots.
	func accept(number:int,index:int,count:int,part:PackedByteArray) -> Dictionary:
		if number<sequence or index<0 or index>=count or count>1024 or part.size()>CHUNK_BYTES:
			return {}
		if number>sequence:
			sequence = number
			parts.clear()
			parts.resize(count)
			missing = count
		if count!=parts.size() or parts[index]!=null:
			return {}
		parts[index] = part
		missing -= 1
		if missing>0:
			return {}
		var packet:PackedByteArray = parts[0]
		for i in range(1,count):
			packet.append_array(parts[i])
		parts.clear()
		var decoded := packet.decompress_dynamic(MAX_UNPACKED,FileAccess.COMPRESSION_DEFLATE)
		if decoded.is_empty():
			return {}
		var state = bytes_to_var(decoded)
		return state if state is Dictionary else {}

var host := false
var online := false
var ready_ids := {}
var nickname := ""
var code := ""
var port := PORT
var pending := {}
var last_input := {}
var deadline := 0
var last_voice := {}
var game
var _sequence := 0
var _world := SnapshotStream.new()
var _factory := SnapshotStream.new()

func _ready():
	game = get_parent()
	multiplayer.server_relay = false
	multiplayer.peer_connected.connect(_connected)
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(_introduce)
	multiplayer.connection_failed.connect(_failure)
	multiplayer.server_disconnected.connect(_failure)

func _process(_dt):
	var now = Time.get_ticks_msec()
	if deadline > 0 and now > deadline:
		_failure()
	if host:
		for id in pending.keys():
			if now > pending[id]:
				pending.erase(id)
				multiplayer.multiplayer_peer.disconnect_peer(id)

func start_server(number:int, password:String, solo:bool) -> Error:
	if not solo:
		var peer = ENetMultiplayerPeer.new()
		var err = peer.create_server(number, 5)
		if err != OK:
			return err
		multiplayer.multiplayer_peer = peer
		online = true
	host = true
	port = number
	code = password
	ready_ids[1] = true
	game.add_pow(1,nickname)
	return OK

func join(address:String, number:int, password:String) -> Error:
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(address, number)
	if err != OK:
		return err
	port = number
	code = password
	deadline = Time.get_ticks_msec() + 14000
	multiplayer.multiplayer_peer = peer
	return OK

func _failure():
	deadline = 0
	game.leave("Lost contact. Check IP, code and UDP port %d. Both players need the same build." % port)

func _connected(id):
	if host:
		pending[id] = Time.get_ticks_msec() + 10000

func _left(id):
	if host:
		pending.erase(id)
		last_input.erase(id)
		last_voice.erase(id)
		if ready_ids.erase(id):
			game.remove_pow(id)

func _introduce():
	hello.rpc_id(1,VERSION,nickname,code)

@rpc("any_peer","reliable")
func hello(version:int, label:String, password:String):
	var id = multiplayer.get_remote_sender_id()
	if not host or not pending.has(id):
		return
	if version != VERSION or password != code:
		reject.rpc_id(id,"Wrong room code or game version.")
		pending[id] = Time.get_ticks_msec() + 1000
		return
	pending.erase(id)
	ready_ids[id] = true
	game.add_pow(id,clean(label))
	welcome.rpc_id(id,game.map_data(),game.snapshot())

static func clean(label:String) -> String:
	var result = ""
	for c in label.strip_edges().left(16):
		if c.unicode_at(0) >= 32:
			result += c
	return "Spoons" if result.is_empty() else result

@rpc("authority","reliable")
func reject(reason:String):
	deadline = 0
	game.leave(reason)

@rpc("authority","reliable")
func welcome(data:Dictionary, state:Dictionary):
	deadline = 0
	online = true
	game.apply_map(data)
	game.receive_state(state)
	game.enter()

func publish(map_changed:bool):
	if not host or ready_ids.size() == 1:
		return
	var data = game.map_data() if map_changed else {}
	var state:Dictionary = game.snapshot()
	var factory := SnapshotStream.encode({"jobs":state.jobs,"links":state.links})
	state.erase("jobs")
	state.erase("links")
	var world := SnapshotStream.encode(state)
	_sequence += 1
	for id in ready_ids:
		if id != 1:
			if map_changed:
				map_update.rpc_id(id,data)
			for i in world.size():
				frame.rpc_id(id,_sequence,i,world.size(),world[i])
			for i in factory.size():
				factory_frame.rpc_id(id,_sequence,i,factory.size(),factory[i])

@rpc("authority","reliable")
func map_update(data:Dictionary):
	if online:
		game.apply_map(data)

@rpc("authority","call_remote","unreliable",1)
func frame(number:int,index:int,count:int,part:PackedByteArray):
	if online:
		var state := _world.accept(number,index,count,part)
		if not state.is_empty():
			game.receive_state(state)

@rpc("authority","call_remote","unreliable",5)
func factory_frame(number:int,index:int,count:int,part:PackedByteArray):
	if online:
		var state := _factory.accept(number,index,count,part)
		if not state.is_empty():
			game.receive_factory(state)

func input_state(axis:Vector2,yaw:float,tilt:float,run:bool,sneak:bool):
	if host:
		game.set_move(1,axis,yaw,tilt,run,sneak)
	elif online:
		move.rpc_id(1,axis,yaw,tilt,run,sneak)

@rpc("any_peer","call_remote","unreliable_ordered",2)
func move(axis:Vector2,yaw:float,tilt:float,run:bool,sneak:bool):
	var id = multiplayer.get_remote_sender_id()
	if not host or not ready_ids.has(id) or not axis.is_finite() or not is_finite(yaw) or not is_finite(tilt):
		return
	var now = Time.get_ticks_msec()
	if now - last_input.get(id,-20) < 8:
		return
	last_input[id] = now
	game.set_move(id,axis.limit_length(),wrapf(yaw,-PI,PI),clampf(tilt,-1.5,1.5),run,sneak)

func act(key:String):
	# Bind a pickup to the object in the crosshair. If a friend takes it
	# first, the delayed click must not buy planks or open a nearby hatch.
	if key in ["use","left","right"] and game.me!=null and game.me.state.task=="" and game.me.state.jail<=0 and not game.me.state.has("trick"):
		if key=="use" or game.me.state.hands[0 if key=="left" else 1]=="":
			var drop:int = game.inventory.target(game.me)
			if drop:
				key = "pickup_%s_%d" % [key,drop]
	if host:
		game.act(1,key)
	elif online:
		request.rpc_id(1,key,game.yaw,game.tilt)

@rpc("any_peer","reliable")
func request(key:String,angle:float,pitch:float):
	var id = multiplayer.get_remote_sender_id()
	if host and ready_ids.has(id) and key.length() <= 32 and is_finite(angle) and is_finite(pitch):
		game.players[id].yaw = wrapf(angle,-PI,PI)
		game.players[id].tilt = clampf(pitch,-1.5,1.5)
		game.act(id,key)

func notice(id:int, line:String, sound:String):
	if id == 0 or id == 1:
		game.notice(line,sound)
	for other in ready_ids:
		if other != 1 and (id == 0 or other == id) and other in multiplayer.get_peers():
			message.rpc_id(other,line,sound)

@rpc("authority","reliable")
func message(line:String,sound:String):
	game.notice(line,sound)

func speak(samples:PackedByteArray):
	if host:
		relay(1,samples)
	elif online:
		mic.rpc_id(1,samples)

@rpc("any_peer","call_remote","unreliable_ordered",3)
func mic(samples:PackedByteArray):
	var id = multiplayer.get_remote_sender_id()
	if host and ready_ids.has(id):
		relay(id,samples)

func relay(id:int,samples:PackedByteArray):
	var now = Time.get_ticks_msec()
	if samples.size() != 960 or now - last_voice.get(id,-50) < 20:
		return
	last_voice[id] = now
	game.heard(id,samples)
	for other in ready_ids:
		if other != 1 and id != other and game.nearby(id,other):
			voice.rpc_id(other,id,samples)

@rpc("authority","call_remote","unreliable_ordered",4)
func voice(id:int,samples:PackedByteArray):
	game.heard(id,samples)
