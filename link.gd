extends Node
## Shared ENet and internet transport. Only the host can send simulation state. Never accept a player ID
## or a world position as part of a client's control command.
const PORT = 27145
const VERSION = 17

# Leave space for the RPC and transport headers. Larger camps can exceed one
# datagram even after separating machinery from players and patrols.
class SnapshotStream:
	const CHUNK_BYTES := 1024
	const MAX_UNPACKED := 1048576
	var max_unpacked := MAX_UNPACKED
	var sequence := -1
	var parts := []
	var missing := 0
	var _last_packet := PackedByteArray()

	func _init(limit:int=MAX_UNPACKED):
		max_unpacked = limit

	static func encode(state:Dictionary) -> Array[PackedByteArray]:
		return compress_chunks(var_to_bytes(state))

	static func compress_chunks(bytes:PackedByteArray) -> Array[PackedByteArray]:
		var packet := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
		var chunks:Array[PackedByteArray] = []
		for start in range(0,packet.size(),CHUNK_BYTES):
			chunks.append(packet.slice(start,start+CHUNK_BYTES))
		return chunks

	# Parts of one update may arrive in any order. Retain only the newest
	# update in flight, so a lost part never holds up later snapshots.
	func accept(number:int,index:int,count:int,part:PackedByteArray,skip_unchanged:=false) -> Dictionary:
		if number<sequence or index<0 or index>=count or count>max_unpacked/CHUNK_BYTES or part.size()>CHUNK_BYTES:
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
		var packet:PackedByteArray = parts[0] if count==1 else parts[0].duplicate()
		for i in range(1,count):
			packet.append_array(parts[i])
		parts.clear()
		# Advance the sequence even on repeated frames. An older, different
		# frame arriving late must not roll back an idle machine or conveyor.
		if skip_unchanged and packet==_last_packet:
			return {}
		var decoded := packet.decompress_dynamic(max_unpacked,FileAccess.COMPRESSION_DEFLATE)
		if decoded.is_empty():
			return {}
		var state = bytes_to_var(decoded)
		if not state is Dictionary:
			return {}
		if skip_unchanged:
			_last_packet = packet
		return state

var host := false
var online := false
var ready_ids := {}
var capacity := 6
var nickname := ""
var code := ""
var port := PORT
var pending := {}
var _rejected := {}
var last_input := {}
var deadline := 0
var last_voice := {}
var game
var _sequence := 0
# A mature camp can contain many more tunnel cells than active objects.
var _reliable := SnapshotStream.new(16*1024*1024)
var _move_number := 0
var _moves := {}
var _voice_number := 0
var _voices := {}
var _world := SnapshotStream.new()
var _factory := SnapshotStream.new()
var _factory_bytes := PackedByteArray()
var _factory_packets:Array[PackedByteArray] = []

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
				_rejected.erase(id)
				multiplayer.multiplayer_peer.disconnect_peer(id)

func start_server(number:int, password:String, solo:bool,limit:int=6) -> Error:
	port = number
	if not solo:
		var peer = ENetMultiplayerPeer.new()
		var err = peer.create_server(number, 5)
		if err != OK:
			return err
		start_host_peer(peer,password,limit)
	else:
		start_host_peer(null,"",1)
	return OK

func start_host_peer(peer:MultiplayerPeer,password:String,limit:int):
	deadline = 0
	host = true
	capacity = clampi(limit,1,6)
	code = password
	if peer!=null:
		multiplayer.multiplayer_peer = peer
		online = true
	ready_ids[1] = true
	game.add_pow(1,nickname)

func join(address:String, number:int, password:String) -> Error:
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(address, number)
	if err != OK:
		return err
	port = number
	connect_peer(peer,password)
	return OK

func connect_peer(peer:MultiplayerPeer,password:String):
	code = password
	deadline = Time.get_ticks_msec() + 20000
	multiplayer.multiplayer_peer = peer

func _failure():
	deadline = 0
	if game.lobbies.scope=="internet":
		game.leave("Could not reach the internet camp. Refresh the list or try LAN.")
	else:
		game.leave("Lost contact. Check the address and UDP port %d. Both players need the same build." % port)

func _connected(id):
	if host:
		pending[id] = Time.get_ticks_msec() + 10000

func _left(id):
	if host:
		pending.erase(id)
		_rejected.erase(id)
		last_input.erase(id)
		last_voice.erase(id)
		_moves.erase(id)
		_voices.erase(id)
		if ready_ids.erase(id):
			game.remove_pow(id)

func _introduce():
	hello.rpc_id(1,VERSION,nickname,code)

@rpc("any_peer","reliable")
func hello(version:int, label:String, password:String):
	var id = multiplayer.get_remote_sender_id()
	if not host or not pending.has(id) or _rejected.has(id):
		return
	if version != VERSION or password != code or ready_ids.size()>=capacity:
		reject.rpc_id(id,"Camp full." if ready_ids.size()>=capacity else "Wrong password or game version.")
		_rejected[id] = true
		pending[id] = Time.get_ticks_msec() + 1000
		return
	pending.erase(id)
	ready_ids[id] = true
	game.add_pow(id,clean(label))
	_send_transfer(id,SnapshotStream.encode({"map":game.map_data(),"initial":game.snapshot()}))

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

# Reliable packets have the same size limit as transient updates on EOS.
# Each transfer is delivered in order, including map edits while joining.
func _send_transfer(id:int,parts:Array):
	_sequence += 1
	for i in parts.size():
		transfer.rpc_id(id,_sequence,i,parts.size(),parts[i])

@rpc("authority","reliable")
func transfer(number:int,index:int,count:int,part:PackedByteArray):
	var data := _reliable.accept(number,index,count,part)
	if data.is_empty() or not data.get("map") is Dictionary:
		return
	if not online:
		if not data.get("initial") is Dictionary:
			return
		deadline = 0
		online = true
		code = ""
		game.apply_map(data.map)
		game.receive_state(data.initial)
		game.enter()
	else:
		game.apply_map(data.map)

# Retain bytes, not live job dictionaries. In-place edits to a bin or belt
# must invalidate the cache. Still resend at the normal rate for packet loss.
func _factory_update(jobs:Dictionary,links:Array) -> Array[PackedByteArray]:
	var bytes := var_to_bytes({"jobs":jobs,"links":links})
	if bytes!=_factory_bytes:
		_factory_bytes = bytes
		_factory_packets = SnapshotStream.compress_chunks(bytes)
	return _factory_packets

func publish(map_changed:bool):
	if not host or ready_ids.size() == 1:
		return
	var changes:Array = SnapshotStream.encode({"map":game.map_data()}) if map_changed else []
	var state:Dictionary = game.snapshot()
	var factory := _factory_update(state.jobs,state.links)
	state.erase("jobs")
	state.erase("links")
	var world := SnapshotStream.encode(state)
	_sequence += 1
	for id in ready_ids:
		if id != 1:
			if map_changed:
				_send_transfer(id,changes)
			for i in world.size():
				frame.rpc_id(id,_sequence,i,world.size(),world[i])
			for i in factory.size():
				factory_frame.rpc_id(id,_sequence,i,factory.size(),factory[i])

@rpc("authority","call_remote","unreliable",1)
func frame(number:int,index:int,count:int,part:PackedByteArray):
	if online:
		var state := _world.accept(number,index,count,part)
		if not state.is_empty():
			game.receive_state(state)

@rpc("authority","call_remote","unreliable",5)
func factory_frame(number:int,index:int,count:int,part:PackedByteArray):
	if online:
		var state := _factory.accept(number,index,count,part,true)
		if not state.is_empty():
			game.receive_factory(state)

func input_state(axis:Vector2,yaw:float,tilt:float,run:bool,sneak:bool):
	if host:
		game.set_move(1,axis,yaw,tilt,run,sneak)
	elif online:
		_move_number += 1
		move.rpc_id(1,_move_number,axis,yaw,tilt,run,sneak)

@rpc("any_peer","call_remote","unreliable",2)
func move(number:int,axis:Vector2,yaw:float,tilt:float,run:bool,sneak:bool):
	var id = multiplayer.get_remote_sender_id()
	if not host or not ready_ids.has(id) or not axis.is_finite() or not is_finite(yaw) or not is_finite(tilt):
		return
	var now = Time.get_ticks_msec()
	if number<=_moves.get(id,0) or now - last_input.get(id,-20) < 8:
		return
	_moves[id] = number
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

# GD-EOS promotes unreliable_ordered to reliable. Drop reordered input and
# voice frames locally so loss never stalls the next control or audio packet.
func speak(samples:PackedByteArray):
	_voice_number += 1
	if host:
		relay(1,_voice_number,samples)
	elif online:
		mic.rpc_id(1,_voice_number,samples)

@rpc("any_peer","call_remote","unreliable",3)
func mic(number:int,samples:PackedByteArray):
	var id = multiplayer.get_remote_sender_id()
	if host and ready_ids.has(id):
		relay(id,number,samples)

func relay(id:int,number:int,samples:PackedByteArray):
	var now = Time.get_ticks_msec()
	if number<=_voices.get(id,0) or samples.size() != 960 or now - last_voice.get(id,-50) < 20:
		return
	_voices[id] = number
	last_voice[id] = now
	game.heard(id,samples)
	for other in ready_ids:
		if other != 1 and id != other and game.nearby(id,other):
			voice.rpc_id(other,id,number,samples)

@rpc("authority","call_remote","unreliable",4)
func voice(id:int,number:int,samples:PackedByteArray):
	if online and samples.size()==960 and number>_voices.get(id,0):
		_voices[id] = number
		game.heard(id,samples)
