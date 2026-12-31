extends SceneTree
## A guest tries to plant both charges at the same site, first while the fuse
## is running and again after demolition. Only tomorrow's rebuild accepts one.
const TARGET := "bunker"
enum Stage { JOIN, READY, TIMER, PLANTED, DUPLICATE, BLAST, RUINS, NEW_DAY, REARM, COMPLETE }
var stage := Stage.JOIN
var witness = preload("res://tests/peer_barrier.gd").new()
var game
var host:bool
var guest
var station:Vector3
var day:int
var score:int
var deadline:float

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func aim():
	var delta:Vector3 = game.world.targets[TARGET].pos-guest.position-Vector3.UP*1.61
	game.yaw = atan2(-delta.x,-delta.z)
	game.tilt = asin(delta.normalized().y)

func set_timer():
	if host:
		return
	aim()
	var event := InputEventKey.new()
	event.physical_keycode = KEY_BRACKETLEFT
	event.keycode = KEY_BRACKETLEFT
	event.shift_pressed = true
	for down in [true,false]:
		event.pressed = down
		game._input(event)

func plant(button:MouseButton):
	if host:
		return
	aim()
	var event := InputEventMouseButton.new()
	event.button_index = button
	for down in [true,false]:
		event.pressed = down
		game._input(event)

# This barrier uses the same reliable channel as the hand actions. The host
# must receive each attempted duplicate before advancing to the next deadline.
func confirmed() -> bool:
	if not host:
		witness.arrived_at_host.rpc_id(1)
		return true
	if witness.arrived.is_empty():
		return false
	witness.arrived.clear()
	return true

func advance() -> bool:
	if stage==Stage.JOIN:
		for id in game.players:
			if id!=1:
				guest = game.players[id]
				day = game.clock.day
				score = game.intel.data.score
				var marker:Vector3 = game.world.targets[TARGET].pos
				station = Vector3(marker.x-1.85,.02,marker.z)
				if host:
					guest.warp(station)
					guest.state.hands = ["demolition","demolition"]
				stage = Stage.READY
		return false
	var charges:Dictionary = game.clock.get("charges",{})
	var destroyed:Dictionary = game.clock.get("destroyed",{})
	var site:Dictionary = game.world.targets[TARGET]
	var points:int = site.points
	var intact:bool = site.intact.visible and not site.ruins.visible
	var ruined:bool = site.ruins.visible and not site.intact.visible
	var hands:Array = guest.state.hands
	var award:int = game.intel.data.score-score
	var armed:bool = game.sabotage.markers[TARGET].alarm.visible
	var timer:int = game.sabotage.DEFAULT_TIMER-10
	match stage:
		Stage.READY:
			if intact and hands==["demolition","demolition"] and guest.position.distance_to(station)<.35:
				set_timer()
				stage = Stage.TIMER
		Stage.TIMER:
			if game.sabotage.selected(guest)==timer:
				plant(MOUSE_BUTTON_LEFT)
				stage = Stage.PLANTED
		Stage.PLANTED:
			if armed and charges.has(TARGET) and hands==["","demolition"] and guest.state.busy<=0:
				deadline = charges[TARGET].at
				if not destroyed.is_empty() or award!=0 or absf(deadline-game.clock.elapsed-timer)>1:
					return false
				plant(MOUSE_BUTTON_RIGHT)
				stage = Stage.DUPLICATE
		Stage.DUPLICATE:
			if charges.get(TARGET,{}).get("at")==deadline and charges.size()==1 and hands==["","demolition"] and confirmed():
				if host:
					game.clock.elapsed = deadline-.15
				stage = Stage.BLAST
		Stage.BLAST:
			if ruined and game.patrol.fx.has_blast() and not armed and charges.is_empty() and destroyed=={TARGET:true} and award==points and hands==["","demolition"]:
				plant(MOUSE_BUTTON_RIGHT)
				stage = Stage.RUINS
		Stage.RUINS:
			if charges.is_empty() and destroyed=={TARGET:true} and award==points and hands==["","demolition"] and confirmed():
				if host:
					game.clock.time = 1439.9
				stage = Stage.NEW_DAY
		Stage.NEW_DAY:
			if intact and game.clock.day==day+1 and charges.is_empty() and destroyed.is_empty() and award==points and hands==["","demolition"]:
				plant(MOUSE_BUTTON_RIGHT)
				stage = Stage.REARM
		Stage.REARM:
			if armed and charges.has(TARGET) and charges[TARGET].at>deadline and hands==["",""] and award==points and confirmed():
				if host:
					game.clock.elapsed = charges[TARGET].at-.15
				stage = Stage.COMPLETE
		Stage.COMPLETE:
			return ruined and game.patrol.fx.has_blast() and not armed and charges.is_empty() and destroyed=={TARGET:true} and award==2*points and hands==["",""]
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
	game.clock.agenda = []
	if host and game.active:
		for guard in game.patrol.guards:
			guard.bribe = 120.0
		print("SERVER_READY")
	var until := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<until:
		await process_frame
		if game.active and advance():
			print("PASS ",args[0]," saw manual planting, duplicate rejection, daily rebuild and two bunker awards")
			witness.finish(1)
			return
	push_error("%s stalled at %s, charges %s, damage %s, score %s, feed %s"%[args[0],Stage.keys()[stage],game.clock.get("charges",{}),game.clock.get("destroyed",{}),game.intel.data.score,game.ui.feed.text])
	quit(1)
