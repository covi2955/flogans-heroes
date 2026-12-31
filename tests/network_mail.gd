extends SceneTree
## A real guest takes the dispatch and operates the fuse. Both peers follow
## the courier through the gate and along the published route to the bridge.
const Mail = preload("res://mail_run.gd")
const START := Mail.POST+Vector3(-1.63,0.02,0)
enum Stage { JOIN, INBOUND, POST, PACKET, UP, DOWN, SET, ARMED, ROAD, BRIDGE, IMPACT }
var witness = preload("res://tests/peer_barrier.gd").new()
var stage := Stage.JOIN
var game
var host:bool
var courier
var bike:int
var score:int
var bridge:Dictionary
var setting:int

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func press(key:Key,shift:=false):
	if host:
		return
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.shift_pressed = shift
		event.pressed = down
		Input.parse_input_event(event)

func plant():
	if host:
		return
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)

# Run the real bike controller and courier clock together. Nothing changes
# the advertised stops or planted fuse to make the target line up.
func drive_until(at:float):
	while game.clock.elapsed<at and not game.missions.mail.state().is_empty():
		var dt := minf(.05,at-game.clock.elapsed)
		game.clock.elapsed += dt
		game.vehicles.tick(dt)
		game.missions.mail.tick()

func confirmed() -> bool:
	if not host:
		witness.arrived_at_host.rpc_id(1)
		return true
	if witness.arrived.is_empty():
		return false
	witness.arrived.clear()
	return true

# Both peers must see the wave reach the yard and the synchronized guard
# turn. The bridge is well beyond the range of ordinary alarm clocks.
func reacted() -> bool:
	var guard:Dictionary = game.patrol.guards[0]
	var model:Node3D = game.guard_models[0]
	var toward:Vector3 = guard.pos.direction_to(bridge.pos)
	if guard.speed>0 or (-model.global_basis.z).dot(toward)<.95:
		return false
	var head:Node3D = model.get_node("Root/Head")
	for i in 2:
		if not head.get_node("Eye%d/White"%i).visible:
			return false
		if model.carry_palm(i).global_position.distance_to(head.global_position)>.39:
			return false
	return true

func advance() -> bool:
	var mail = game.missions.mail
	if stage==Stage.JOIN:
		for peer in game.players:
			if peer!=1:
				courier = game.players[peer]
				score = game.intel.data.score
				if host:
					courier.warp(START)
					courier.state.hands = ["demolition",""]
					mail.start()
					mail.state().packet = true
					# Skip the empty northern road, keeping the camp approach.
					drive_until(game.clock.elapsed+9.0)
				else:
					game.yaw = -PI/2
					game.tilt = -0.28
				stage = Stage.INBOUND
		return false
	var m:Dictionary = mail.state()
	var car:Dictionary = game.vehicles.get_car(m.get("car",bike))
	var hands:Array = courier.state.hands
	var timer:int = game.sabotage.selected(courier)
	var elapsed:float = game.clock.elapsed
	if stage==Stage.IMPACT:
		var bridge_site:Dictionary = game.world.targets.bridge
		return (m.is_empty() and car.is_empty() and hands==["","file"]
			and game.patrol.fx.has_blast() and reacted()
			and bridge_site.ruins.visible and not bridge_site.intact.visible
			and game.clock.get("destroyed",{})=={"bridge":true}
			and game.intel.data.score==score+bridge_site.points)
	if m.is_empty() or car.is_empty() or car.driver!="courier":
		return false
	match stage:
		Stage.INBOUND:
			if m.phase=="inbound" and car.speed>0 and car.cargo:
				bike = m.car
				stage = Stage.POST
		Stage.POST:
			if (m.phase=="post" and m.packet and car.pos==Mail.POST and car.route.is_empty()
					and courier.position.distance_to(START)<0.35 and hands==["demolition",""]):
				var stops:Array = mail.schedule()
				if stops.size()!=9 or stops[4].target!="bridge" or stops[4].points!=game.world.targets.bridge.points:
					return false
				bridge = stops[4].duplicate()
				press(KEY_F)
				stage = Stage.PACKET
		Stage.PACKET:
			if not m.packet and hands==["demolition","file"]:
				press(KEY_BRACKETRIGHT)
				stage = Stage.UP
		Stage.UP:
			if timer==game.sabotage.DEFAULT_TIMER+1:
				press(KEY_BRACKETLEFT)
				press(KEY_BRACKETLEFT)
				stage = Stage.DOWN
		Stage.DOWN:
			if timer==game.sabotage.DEFAULT_TIMER-1:
				if not host:
					# Set the delivery halfway through the scheduled bridge stop.
					setting = roundi((bridge.at+bridge.until)*.5-elapsed)
					var extra:int = setting-timer
					for i in floori(extra/10.0):
						press(KEY_BRACKETRIGHT,true)
					for i in extra%10:
						press(KEY_BRACKETRIGHT)
				stage = Stage.SET
		Stage.SET:
			if host or timer==setting:
				plant()
				stage = Stage.ARMED
		Stage.ARMED:
			if (bridge.at<m.fuse and m.fuse<bridge.until and hands==["","file"]
					and game.intel.data.score==score and confirmed()):
				if host:
					drive_until(m.leave+.5)
				stage = Stage.ROAD
		Stage.ROAD:
			if m.phase=="route" and game.world.gate_open and car.speed>0 and m.fuse>elapsed and confirmed():
				if host:
					drive_until(bridge.at+.5)
				stage = Stage.BRIDGE
		Stage.BRIDGE:
			if (m.phase=="post" and car.pos.distance_to(bridge.pos)<.1 and not game.world.gate_open
					and game.intel.data.score==score and confirmed()):
				if host:
					drive_until(m.fuse-.25)
				stage = Stage.IMPACT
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
	var deadline := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if game.active and advance():
			print("PASS ",args[0]," saw packet theft, fuse keys, courier route, reacting guard and shared bridge award")
			witness.finish(1)
			return
	push_error("%s stalled at %s, %s, %s"%[args[0],Stage.keys()[stage],game.missions.mail.state(),game.ui.feed.text])
	quit(1)
