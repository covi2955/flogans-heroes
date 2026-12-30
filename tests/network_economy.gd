extends SceneTree
## A guest steals ammo, sells it and spends the proceeds on a press.
## The host only moves the courier between locations. Both peers verify state.
const BUNKER := Vector3(3.4,0.02,15.8)
const STORE := Vector3(-9,0.02,-32)
const ROOM := Vector3i(0,-1,-3)
enum Step { JOIN, TAKE, SELL, BUY, ASSEMBLE, DONE }
var step := Step.JOIN
var g
var host:bool
var courier

var barrier = preload("res://tests/peer_barrier.gd").new()

func _initialize():
	run.call_deferred()

func press(key:Key,target:String=""):
	if host:
		return
	if target!="":
		var d:Vector3 = g.world.props[target].pos-courier.position-Vector3.UP*1.48
		g.yaw = atan2(-d.x,-d.z)
		g.tilt = asin(d.normalized().y)
		g.set_move(g.multiplayer.get_unique_id(),Vector2.ZERO,g.yaw,g.tilt,false,false)
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	g._input(event)

func advance():
	if step==Step.JOIN:
		for p in g.players.values():
			if p.state.name=="courier":
				courier = p
				if host:
					courier.warp(BUNKER)
				step = Step.TAKE
		return
	var s = courier.state
	if not host and s.busy>0:
		return
	match step:
		Step.TAKE:
			if courier.position.distance_to(BUNKER)<0.5:
				press(KEY_E,"ammo")
				step = Step.SELL
		Step.SELL:
			if s.cargo=="ammo" and g.stock.cash==0 and g.stock.loot_at.ammo>0:
				if host:
					courier.warp(STORE)
				if host or courier.position.distance_to(STORE)<0.5:
					press(KEY_E,"shop")
					step = Step.BUY
		Step.BUY:
			if s.cargo=="" and g.stock.cash==20 and g.stock.sales==20:
				press(KEY_1,"shop")
				step = Step.ASSEMBLE
		Step.ASSEMBLE:
			if s.cargo=="press" and g.stock.cash==0:
				if host:
					courier.warp(Vector3(ROOM)*3)
				if host or courier.position.distance_to(Vector3(ROOM)*3)<0.5:
					press(KEY_1)
					step = Step.DONE

func run():
	var args = OS.get_cmdline_user_args()
	host = args[0]=="host"
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	barrier.name = "TestBarrier"
	g.add_child(barrier)
	g.host_save = false
	g.ui.resume.button_pressed = false
	g.ui.port.text = args[1]
	g.ui.nickname.text = args[0]
	g.ui.address.text = "127.0.0.1"
	g.start("host" if host else "join")
	if host and g.active:
		for guard in g.patrol.guards:
			guard.bribe = 100.0
			guard.pause = 100.0
		g.terrain.dig(ROOM,false)
		g.terrain.brace(ROOM)
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+25000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(g):
			break
		if not g.active:
			continue
		advance()
		if step==Step.DONE and courier.state.cargo=="" and g.stock.cash==0 and g.machines.get(ROOM,{}).get("kind","")=="press":
			print("PASS ",args[0]," saw ammo, sale, kit and assembly")
			barrier.finish(1)
			return
	if is_instance_valid(g) and is_instance_valid(courier):
		print("final ",courier.position," cash ",g.stock.cash," cargo ",courier.state.cargo, " feed ",g.ui.feed.text)
	push_error("%s failed at %s" % [args[0],Step.keys()[step]])
	quit(1)
