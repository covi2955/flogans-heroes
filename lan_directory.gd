extends Node
## IPv4 camp discovery. Only hosts bind the known port. Each browser sends
## a query from its own ephemeral port and receives unicast replies there.
signal rooms_changed(rooms:Array)

const PORT := 27146
const POLL_MS := 1500
const STALE_MS := POLL_MS * 4
const MAX_ROOMS := 64
const MAX_PACKET := 768
const MAX_REPLIES_PER_SECOND := 32
const QUERY := "FH?"
const REPLY := "FH!"

var version := preload("res://link.gd").VERSION
var discovery_port := PORT
var _udp := PacketPeerUDP.new()
var _crypto := Crypto.new()
var _room := {}
var _invite := ""
var _nonce := ""
var _next_query := 0
var _rooms := {}
var _seen := {}
var _window_end := 0
var _replies := 0

func _ready():
	set_process(_udp.is_bound())

func _exit_tree():
	stop()

func stop():
	set_process(false)
	_udp.close()
	_room.clear()
	_invite = ""
	_seen.clear()
	if not _rooms.is_empty():
		_rooms.clear()
		rooms_changed.emit([])

func host(room:Dictionary) -> Error:
	stop()
	var err := _udp.bind(discovery_port,"0.0.0.0")
	if err != OK:
		return err
	version = room.version
	update_room(room)
	set_process(true)
	return OK

func update_room(room:Dictionary):
	# Explicit allowlist. Never serialize the host configuration or password.
	_room = {
		"id":room.id, "name":room.name, "players":room.players,
		"capacity":room.capacity, "day":room.day, "security":room.security,
		"locked":room.locked, "version":room.version, "port":room.port,
		"private":room.private
	}
	_invite = room.invite.strip_edges().to_upper()

func browse(invite:String="") -> Error:
	stop()
	var err := _udp.bind(0,"0.0.0.0")
	if err != OK:
		return err
	_udp.set_broadcast_enabled(true)
	_invite = invite.strip_edges().to_upper()
	_next_query = 0
	set_process(true)
	return OK

func _proof(nonce:String) -> String:
	# The code itself stays off the broadcast network. This is a discovery
	# filter only. The game host must still enforce access on connection.
	if _invite.is_empty():
		return ""
	return _crypto.hmac_digest(HashingContext.HASH_SHA256,_invite.to_utf8_buffer(),nonce.to_utf8_buffer()).hex_encode()

func _query():
	_nonce = _crypto.generate_random_bytes(12).hex_encode()
	var data := JSON.stringify([QUERY,version,_nonce,_proof(_nonce)]).to_utf8_buffer()
	_send("127.0.0.1",discovery_port,data)
	_send("255.255.255.255",discovery_port,data)

func _send(address:String,port:int,data:PackedByteArray):
	if _udp.set_dest_address(address,port)==OK:
		_udp.put_packet(data)

func _process(_delta):
	var now := Time.get_ticks_msec()
	var dirty := false
	# Bound work even on a noisy network. Only accept local IPv4 senders.
	for i in mini(_udp.get_available_packet_count(),32):
		var data := _udp.get_packet()
		var address := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if data.size()>MAX_PACKET or data.size()<8 or not _local(address):
			continue
		var json := JSON.new()
		if json.parse(data.get_string_from_utf8())!=OK:
			continue
		var packet = json.data
		if not packet is Array or packet.size()!=4 or not _integer(packet[1],version,version):
			continue
		if not packet[0] is String or not packet[2] is String or packet[2].length()!=24:
			continue
		if not _room.is_empty():
			_answer(packet,address,port,now)
		elif port==discovery_port and packet[0]==REPLY and packet[2]==_nonce and packet[3] is Dictionary:
			if _accept(packet[3],address,now):
				dirty = true
	if not _room.is_empty():
		return
	if now>=_next_query:
		_query()
		_next_query = now+POLL_MS
	for id in _seen.keys():
		if now-_seen[id]>STALE_MS:
			_seen.erase(id)
			_rooms.erase(id)
			dirty = true
	if dirty:
		var rooms := _rooms.values().duplicate(true)
		rooms.sort_custom(func(a,b): return a.name.naturalnocasecmp_to(b.name)<0)
		rooms_changed.emit(rooms)

func _answer(packet:Array,address:String,port:int,now:int):
	if packet[0]!=QUERY or not packet[3] is String:
		return
	if now>=_window_end:
		_window_end = now+1000
		_replies = 0
	if _replies>=MAX_REPLIES_PER_SECOND:
		return
	if packet[3].is_empty():
		if _room.private:
			return
	elif packet[3]!=_proof(packet[2]):
		return
	_replies += 1
	_send(address,port,JSON.stringify([REPLY,version,packet[2],_room]).to_utf8_buffer())

static func _local(address:String) -> bool:
	# Do not operate a public UDP directory if a router forwards this port.
	var ip := address.split_floats(".")
	if ip.size()!=4:
		return false
	return ip[0] in [10.0,127.0] or (ip[0]==192 and ip[1]==168) or \
		(ip[0]==172 and ip[1]>=16 and ip[1]<=31) or (ip[0]==169 and ip[1]==254)

static func _integer(value,low:int,high:int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value

func _accept(room:Dictionary,address:String,now:int) -> bool:
	# JSON has a single number type. Validate first, then convert and discard
	# unknown fields. Only the packet source can supply the game address.
	if not _integer(room.get("version"),version,version) or not room.get("id") is String:
		return false
	if room.id.length()>64 or not room.id.is_valid_hex_number(false) or room.id[0] in ["-","+"]:
		return false
	if not room.get("name") is String or room.name.length()>48 or room.name.strip_edges().is_empty():
		return false
	for c in room.name:
		var n:int = c.unicode_at(0)
		if n<32 or (n>=127 and n<=159) or (n>=0x2028 and n<=0x202e) or (n>=0x2066 and n<=0x2069):
			return false
	if not room.get("locked") is bool or not room.get("private") is bool or (room.private and _invite.is_empty()):
		return false
	if not _integer(room.get("capacity"),2,6) or not _integer(room.get("players"),1,int(room.capacity)):
		return false
	if not _integer(room.get("day"),1,9999999) or not _integer(room.get("port"),1,65535):
		return false
	if not room.get("security") is String or room.security not in ["LOW","MEDIUM","HIGH"]:
		return false
	var id:String = room.id
	if not _rooms.has(id) and _rooms.size()>=MAX_ROOMS:
		return false
	# The same PC can see the same room over Wi-Fi and loopback.
	if _rooms.has(id) and _rooms[id].address!=address and address!="127.0.0.1":
		return false
	_seen[id] = now
	var entry := {
		"id":id, "name":room.name.strip_edges(), "players":int(room.players),
		"capacity":int(room.capacity), "day":int(room.day), "security":room.security,
		"locked":room.locked, "private":room.private, "version":version,
		"address":address, "port":int(room.port), "scope":"lan"
	}
	if _rooms.get(id)==entry:
		return false
	_rooms[id] = entry
	return true
