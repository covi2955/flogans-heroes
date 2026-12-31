extends RefCounted
## Optional GD-EOS 0.8.1 provider. Install with tools/setup_online.py.
## The SDK is process-wide. Keep login across camp reloads, but invalidate
## unfinished lobby operations on cancellation so late results cannot rejoin.
signal interrupted(message:String)
signal login_finished(error:String)

const Camps = preload("res://lobbies.gd")
const REQUIRED := ["product_id","sandbox_id","deployment_id","client_id","client_secret"]
const NOT_CONFIGURED := "Internet camps need an EOS game client. LAN and direct IP still work."
var _platform := false
var _logging_in := false
var _user:EOSProductUserId
var _lobby := ""
var _owner := false
var _epoch := 0
var _peer:EOSMultiplayerPeer
var _queued := {}
var _saving := false
var _requests := {}

func _settings() -> ConfigFile:
	var config := ConfigFile.new()
	if config.load("user://eos.cfg")!=OK:
		config.load("res://eos.cfg")
	return config

func configuration_error() -> String:
	var config := _settings()
	for key in REQUIRED:
		var value = config.get_value("eos",key,"")
		if not value is String or value.strip_edges().is_empty() or value.length()>64:
			return NOT_CONFIGURED
	return ""

func _initialize() -> String:
	if _platform:
		return ""
	if not configuration_error().is_empty():
		return NOT_CONFIGURED
	var config := _settings()
	var init := EOSInitializeOptions.new()
	init.product_name = "FlogansHeroes"
	init.product_version = ProjectSettings.get_setting("application/config/version")
	var result := EOS.initialize(init)
	if result not in [EOS.Success,EOS.AlreadyConfigured]:
		return _failure("initialize online services",result)
	var options := EOSPlatform_Options.new()
	options.product_id = config.get_value("eos","product_id")
	options.sandbox_id = config.get_value("eos","sandbox_id")
	options.deployment_id = config.get_value("eos","deployment_id")
	options.client_credentials = EOSPlatform_ClientCredentials.new()
	options.client_credentials.client_id = config.get_value("eos","client_id")
	options.client_credentials.client_secret = config.get_value("eos","client_secret")
	options.flags = EOSPlatform.PF_DISABLE_OVERLAY
	result = EOSPlatform.platform_create(options)
	if result!=EOS.Success:
		return _failure("start the online platform",result)
	# GD-EOS hooks process_frame itself. Never double-tick its callbacks.
	_platform = true
	EOSConnect.auth_expiration.connect(_refresh)
	EOSConnect.login_status_changed.connect(_login_changed)
	EOSLobby.lobby_member_status_received.connect(_membership)
	return ""

static func _failure(step:String,result:int) -> String:
	return "Could not %s (%s)." % [step,EOS.result_to_string(result)]

func _ready_user() -> String:
	if _logging_in:
		return await login_finished
	if _user!=null:
		return ""
	var reason := _initialize()
	if not reason.is_empty():
		return reason
	_logging_in = true
	reason = await _sign_in()
	_logging_in = false
	login_finished.emit(reason)
	return reason

func _sign_in() -> String:
	var result:EOS.Result = await EOSConnect.create_device_id(OS.get_name())
	if result not in [EOS.Success,EOS.DuplicateNotAllowed]:
		return _failure("register this device",result)
	var response := await _login()
	if response.result_code==EOS.InvalidUser:
		var created:EOSConnect_CreateUserCallbackInfo = await EOSConnect.create_user(response.continuance_token)
		if created.result_code!=EOS.Success:
			return _failure("register a player",created.result_code)
		# GD-EOS sets the local P2P identity from a successful login callback.
		response = await _login()
	if response.result_code!=EOS.Success:
		return _failure("sign in for multiplayer",response.result_code)
	if EOSP2P.set_relay_control(EOSP2P.RC_AllowRelays)!=EOS.Success:
		return "Could not enable internet relay fallback."
	_user = response.local_user_id
	return ""

func _login() -> EOSConnect_LoginCallbackInfo:
	var credentials := EOSConnect_Credentials.new()
	credentials.type = EOS.ECT_DEVICEID_ACCESS_TOKEN
	var profile := EOSConnect_UserLoginInfo.new()
	profile.display_name = "Camp Player"
	return await EOSConnect.login(credentials,profile)

func _refresh(_local:EOSProductUserId):
	if _user!=null and not _logging_in:
		var response := await _login()
		if response.result_code!=EOS.Success:
			_lost()

func _login_changed(info:EOSConnect_LoginStatusChangedCallbackInfo):
	if info.current_status==EOS.LS_NotLoggedIn:
		_lost()

func _lost():
	_user = null
	if not _lobby.is_empty():
		interrupted.emit("Online sign-in expired. Return to Find a Camp to reconnect.")

static func _bucket(version:int) -> String:
	return "FH%d" % version

static func _attribute(key:String,value) -> EOSLobby_AttributeData:
	var attr := EOSLobby_AttributeData.new()
	attr.key = key
	attr.value = value
	return attr

static func _get_value(details:EOSLobbyDetails,key:String):
	var attr := details.copy_attribute_by_key(key)
	return attr.data.value if attr and attr.data else null

func browse(version:int,code:String) -> Dictionary:
	var reason := await _ready_user()
	if not reason.is_empty():
		return {"error":reason}
	var search := EOSLobby.create_lobby_search(64)
	if not search:
		return {"error":"Could not start the camp search."}
	var bucket := _bucket(version)
	var result:EOS.Result
	if code.is_empty():
		result = search.set_parameter(_attribute("FHBUILD",bucket),EOS.CO_EQUAL)
	else:
		result = search.set_lobby_id(bucket+code)
	if result==EOS.Success:
		result = await search.find(_user)
	if result!=EOS.Success:
		return {"error":_failure("find camps",result)}
	var rooms := []
	for i in search.get_search_result_count():
		var details := search.copy_search_result_by_index(i)
		var room := _read_room(details,bucket,code)
		if not room.is_empty():
			rooms.append(room)
	rooms.sort_custom(func(a,b): return a.name.naturalnocasecmp_to(b.name)<0)
	return {"rooms":rooms}

static func _read_room(details:EOSLobbyDetails,bucket:String,code:String) -> Dictionary:
	if not details:
		return {}
	var info := details.copy_info()
	if not info or info.bucket_id!=bucket or not info.lobby_id.begins_with(bucket):
		return {}
	if not Camps.valid_invite(info.lobby_id.trim_prefix(bucket)):
		return {}
	if code.is_empty() and info.permission_level!=EOSLobby.LPL_PUBLICADVERTISED:
		return {}
	if not code.is_empty() and info.lobby_id!=bucket+code:
		return {}
	var title = _get_value(details,"FHTITLE")
	var day = _get_value(details,"FHDAY")
	var security = _get_value(details,"FHSECURITY")
	var locked = _get_value(details,"FHLOCKED")
	if not title is String or Camps.clean_title(title).is_empty() or not locked is bool:
		return {}
	if security not in ["LOW","MEDIUM","HIGH"] or not day is int or day<1 or day>9999999:
		return {}
	if info.max_members<2 or info.max_members>6 or info.available_slots<0 or info.available_slots>=info.max_members:
		return {}
	return {"scope":"internet","id":info.lobby_id,"name":Camps.clean_title(title),
		"security":security,"day":day,"locked":locked,"capacity":info.max_members,
		"players":info.max_members-info.available_slots,"details":details}

func host(room:Dictionary) -> Dictionary:
	var generation := _epoch
	var reason := await _ready_user()
	if generation!=_epoch or not reason.is_empty():
		return {"error":reason}
	var options := EOSLobby_CreateLobbyOptions.new()
	options.local_user_id = _user
	options.max_lobby_members = room.capacity
	options.bucket_id = _bucket(room.version)
	options.lobby_id = options.bucket_id+room.invite
	options.disable_host_migration = true
	options.permission_level = EOSLobby.LPL_JOINVIAPRESENCE if room.private else EOSLobby.LPL_PUBLICADVERTISED
	var created:EOSLobby_CreateLobbyCallbackInfo = await EOSLobby.create_lobby(options)
	if created.result_code!=EOS.Success:
		return {"error":_failure("create the camp",created.result_code)}
	if generation!=_epoch:
		EOSLobby.destroy_lobby(options.local_user_id,created.lobby_id)
		return {"error":"Cancelled."}
	_owner = true
	_lobby = created.lobby_id
	_peer = EOSMultiplayerPeer.new()
	_peer.auto_accepting_connection_requests = false
	_peer.incoming_connection_request.connect(_incoming)
	if _peer.create_server(_lobby)!=OK:
		stop()
		return {"error":"Could not open the host connection."}
	var result := await _publish(room)
	if generation!=_epoch:
		return {"error":"Cancelled."}
	if result!=EOS.Success:
		stop()
		return {"error":_failure("publish the camp",result)}
	return {"peer":_peer}

func join(room:Dictionary) -> Dictionary:
	var generation := _epoch
	var reason := await _ready_user()
	if generation!=_epoch or not reason.is_empty():
		return {"error":reason}
	var options := EOSLobby_JoinLobbyOptions.new()
	options.local_user_id = _user
	options.lobby_details = room.details
	var joined:EOSLobby_JoinLobbyCallbackInfo = await EOSLobby.join_lobby(options)
	if joined.result_code!=EOS.Success:
		return {"error":_failure("join the camp",joined.result_code)}
	if generation!=_epoch:
		EOSLobby.leave_lobby(options.local_user_id,joined.lobby_id)
		return {"error":"Cancelled."}
	_lobby = joined.lobby_id
	var details := EOSLobby.copy_lobby_details(_lobby,_user)
	var host_id := details.get_lobby_owner() if details else null
	_peer = EOSMultiplayerPeer.new()
	if not host_id or _peer.create_client(_lobby,host_id)!=OK:
		stop()
		return {"error":"The host is unavailable. Refresh the camp list."}
	return {"peer":_peer}

func _publish(room:Dictionary) -> EOS.Result:
	var change := EOSLobby.update_lobby_modification(_user,_lobby)
	if not change:
		return EOS.get_last_result_code()
	# EOS tracks occupied slots. Only explicitly public metadata goes here.
	var attrs := {"FHBUILD":_bucket(room.version),"FHTITLE":room.name,"FHDAY":room.day,
		"FHSECURITY":room.security,"FHLOCKED":room.locked}
	for key in attrs:
		var result := change.add_attribute(_attribute(key,attrs[key]),EOSLobby.LAT_PUBLIC)
		if result!=EOS.Success:
			return result
	var updated:EOSLobby_UpdateLobbyCallbackInfo = await EOSLobby.update_lobby(change)
	return updated.result_code

func update_room(room:Dictionary):
	_queued = room
	if _saving:
		return
	_saving = true
	var generation := _epoch
	while not _queued.is_empty() and _owner:
		var next := _queued
		_queued = {}
		var result := await _publish(next)
		if generation!=_epoch:
			return
		if result!=EOS.Success:
			push_warning(_failure("refresh the camp listing",result))
	_saving = false

func _incoming(info:EOSMultiPlayerConnectionInfo):
	if not _owner or info.socket_id!=_lobby:
		return
	var remote := info.remote_user_id
	# GD-EOS can wrap the same SDK handle in different connection and
	# lobby callback objects. Compare the product user IDs themselves.
	var uid := remote.to_string()
	if uid.is_empty():
		_peer.deny_connection_request(remote)
		return
	var details := EOSLobby.copy_lobby_details(_lobby,_user)
	if details:
		for i in details.get_member_count():
			var member := details.get_member_by_index(i)
			if member and member.to_string()==uid:
				_peer.accept_connection_request(remote)
				return
	# P2P and lobby membership notifications can arrive in either order.
	if _requests.size()>=6:
		_peer.deny_connection_request(remote)
		return
	_requests[uid] = true
	_expire_request(remote,_epoch)

func _expire_request(remote:EOSProductUserId,generation:int):
	await Engine.get_main_loop().create_timer(5.0).timeout
	if generation==_epoch and _requests.erase(remote.to_string()):
		_peer.deny_connection_request(remote)

func _membership(info:EOSLobby_LobbyMemberStatusReceivedCallbackInfo):
	if _lobby.is_empty() or info.lobby_id!=_lobby:
		return
	if info.current_status==EOSLobby.LMS_CLOSED:
		interrupted.emit("The internet camp closed.")
		return
	var member := info.target_user_id
	if not member or member.to_string().is_empty() or not _user:
		return
	if info.current_status==EOSLobby.LMS_JOINED:
		if _owner and _requests.erase(member.to_string()):
			_peer.accept_connection_request(member)
		return
	if member.to_string()==_user.to_string():
		interrupted.emit("You left the internet camp.")
	elif _owner and _peer and _peer.has_user_id(member):
		_peer.disconnect_peer(_peer.find_unique_id(member))

func stop():
	_epoch += 1
	_queued = {}
	_saving = false
	_requests.clear()
	var id := _lobby
	_lobby = ""
	if _peer and _peer.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED:
		_peer.close()
	_peer = null
	if not id.is_empty() and _user:
		if _owner:
			EOSLobby.destroy_lobby(_user,id)
		else:
			EOSLobby.leave_lobby(_user,id)
	_owner = false
