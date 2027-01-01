extends Node
## Camp discovery is separate from the simulation. Each provider hands the
## same host-authoritative Link a Godot MultiplayerPeer. Solo never advertises.
signal rooms_changed(rooms:Array)
signal status_changed(message:String)

const Link = preload("res://link.gd")
const ADAPTER := "res://addons/gd-eos/flogans_eos.gd"
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const INVITE_SIZE := 8
var internet_available := false
var internet_hint := "This build supports LAN and direct IP. Internet camps need the online build."
var scope := "direct"
var title := ""
var invite := ""
var capacity := 6
var private_room := false
var selected := {}
var lan = preload("res://lan_directory.gd").new()
var _provider
var _game
var _browsing := ""
var _request := 0
var _id := ""
var _last := {}
var _next_update := 0

func _ready():
	_game = get_parent()
	add_child(lan)
	lan.version = Link.VERSION
	lan.rooms_changed.connect(_lan_rooms)
	set_process(false)
	# The SDK and device login live across camp scene reloads. Merely
	# installing the extension never signs in or advertises a local camp.
	if not get_tree().has_meta("camp_directory"):
		if not ResourceLoader.exists(ADAPTER):
			return
		if not ClassDB.class_exists("EOSMultiplayerPeer"):
			internet_hint = _runtime_error()
			return
		var adapter = load(ADAPTER)
		if not adapter or not adapter.can_instantiate():
			internet_hint = "The online game files could not load. Extract the full Online build into a new folder."
			return
		get_tree().set_meta("camp_directory",adapter.new())
	_provider = get_tree().get_meta("camp_directory")
	internet_hint = _provider.configuration_error()
	internet_available = internet_hint.is_empty()
	_provider.interrupted.connect(_interrupted)

func _runtime_error() -> String:
	if OS.get_name()=="Linux" and not OS.has_feature("editor"):
		var folder := OS.get_executable_path().get_base_dir()
		for library in ["libgdeos.linux.x86_64.so","libEOSSDK-Linux-Shipping.so"]:
			if not FileAccess.file_exists(folder.path_join(library)):
				return "Missing %s. Extract the entire Linux Online ZIP into one folder." % library
		return "Linux could not load the multiplayer libraries. Check the terminal for missing dependencies or a GLIBC version error."
	return "The multiplayer libraries could not load. Reinstall the Online build for your device."

func _interrupted(message:String):
	if scope=="internet" and not _game.quitting:
		_game.leave(message)

func _lan_rooms(rooms:Array):
	if _browsing=="lan":
		rooms_changed.emit(rooms)

static func clean_title(value:String) -> String:
	var name_text := ""
	for c in value.strip_edges().left(28):
		var n := c.unicode_at(0)
		if n>=32 and not (n>=127 and n<=159) and not (n>=0x2028 and n<=0x202e) and not (n>=0x2066 and n<=0x2069):
			name_text += c
	return name_text.strip_edges()

static func valid_invite(value:String) -> bool:
	if value.length()!=INVITE_SIZE:
		return false
	for c in value:
		if not ALPHABET.contains(c):
			return false
	return true

func configure_host(network:String,camp_name:String,limit:int,hidden:bool):
	stop_browsing()
	scope = network
	selected = {}
	title = clean_title(camp_name)
	if title.is_empty():
		title = "Camp 47"
	capacity = clampi(limit,2,6)
	private_room = hidden
	var crypto := Crypto.new()
	invite = ""
	for b in crypto.generate_random_bytes(INVITE_SIZE):
		invite += ALPHABET[b % ALPHABET.length()]
	_id = crypto.generate_random_bytes(16).hex_encode()

func select_room(room:Dictionary):
	stop_browsing()
	selected = room.duplicate()
	scope = selected.get("scope","direct")

func stop_browsing():
	_request += 1
	if _browsing=="lan":
		lan.stop()
	_browsing = ""

func browse(network:String,lookup:String=""):
	if _game.active or _game.link.deadline>0:
		return
	stop_browsing()
	_browsing = network
	var code := lookup.strip_edges().to_upper()
	if not code.is_empty() and not valid_invite(code):
		status_changed.emit("Use the eight letters and numbers from the host’s invite.")
		return
	if network=="lan":
		if lan.browse(code)!=OK:
			status_changed.emit("LAN discovery couldn't start. Try Direct IP.")
		return
	if network!="internet" or not internet_available:
		status_changed.emit(internet_hint)
		return
	var request := _request
	status_changed.emit("Looking for internet camps…")
	var results:Dictionary = await _provider.browse(Link.VERSION,code)
	if request!=_request:
		return
	rooms_changed.emit(results.get("rooms",[]))
	if results.has("error"):
		status_changed.emit(results.error)

func _listing() -> Dictionary:
	return {"id":_id,"name":title,"capacity":capacity,"players":maxi(_game.link.ready_ids.size(),1),
		"day":_game.clock.day,"security":_game.security.NAMES[_game.security.tier],
		"locked":not _game.link.code.is_empty(),"private":private_room,"invite":invite,
		"port":_game.link.port,"version":Link.VERSION}

func begin_internet(host:bool,password:String):
	if not internet_available or (not host and selected.is_empty()):
		status_changed.emit(internet_hint)
		return
	_game.link.deadline = Time.get_ticks_msec()+35000
	_game.link.code = password
	status_changed.emit(("Opening an internet camp…" if host else "Connecting to the host…")+"   Esc to cancel")
	var result:Dictionary
	if host:
		_last = _listing()
		result = await _provider.host(_last)
	else:
		result = await _provider.join(selected)
	if _game.quitting:
		return
	if result.has("error"):
		_game.leave(result.error)
		return
	if host:
		_game.link.start_host_peer(result.peer,password,capacity)
		set_process(true)
		_game.enter()
	else:
		_game.link.connect_peer(result.peer,password)

func advertise_lan():
	if scope!="lan":
		return
	_last = _listing()
	if lan.host(_last)!=OK:
		invite = ""
		_game.notice("Discovery unavailable. Share your IP from Esc instead.","whistle")
		return
	set_process(true)

func _process(_dt):
	var now := Time.get_ticks_msec()
	if now<_next_update:
		return
	_next_update = now+500
	var room := _listing()
	if room==_last:
		return
	if scope=="lan":
		lan.update_room(room)
	elif scope=="internet":
		_provider.update_room(room)
	_last = room

func shutdown():
	if _provider!=null and scope=="internet":
		_provider.stop()
	scope = "direct"
	set_process(false)
	stop_browsing()
	lan.stop()

func _exit_tree():
	shutdown()
