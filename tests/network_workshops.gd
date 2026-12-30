extends SceneTree
## Two players share a still. The guest adds sugar, the host takes the rum
## to town, then the guest makes and fires a pop gun. Run via
## bash tests/network_intel.sh workshops.
const STILL := Vector3i(0,-1,-3)
const PRESS := Vector3i(1,-1,-3)
const STORE := Vector3(-9,0.02,-32)
const YARD := Vector3(0,0.02,2)
const TARGET := Vector3(0,0,-2)
enum Step { JOIN, BREW, RUNNING, READY, COLLECTED, SOLD, PRESSING, COLLECT, EQUIPPED, FIRE, STARS, AWAKE }

# Confirm transient snapshots before the host advances timers. The guest
# never sends a game result, only confirmation it saw the same state.
class Witness:
	extends "res://tests/peer_barrier.gd"
	var confirmed := -1

	@rpc("any_peer","reliable")
	func observed(step:int):
		if multiplayer.is_server():
			confirmed = step

var witness := Witness.new()
var g
var host:bool
var courier
var step := Step.JOIN

func _initialize():
	run.call_deferred()

func both_saw() -> bool:
	if host:
		return witness.confirmed>=step
	witness.observed.rpc_id(1,step)
	return true

func interact():
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.pressed = true
	g._input(event)

func right_click(point:Vector3,height:float):
	var d:Vector3 = point-g.me.position-Vector3.UP*height
	g.yaw = atan2(-d.x,-d.z)
	g.tilt = asin(d.normalized().y)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	g._input(event)
	event.pressed = false
	g._input(event)

func advance() -> bool:
	var owner = g.players[1]
	if step==Step.JOIN:
		for player in g.players.values():
			if player.state.name=="courier":
				courier = player
				if host:
					g.inventory.give(player,"sugar")
					player.warp(Vector3(STILL)*3)
					owner.warp(Vector3(STILL)*3+Vector3.RIGHT*0.85)
				step = Step.BREW
		return false
	var still:Dictionary = g.machines[STILL]
	var press:Dictionary = g.machines[PRESS]
	var guard:Dictionary = g.patrol.guards[0]
	var hands:Array = courier.state.hands
	match step:
		Step.BREW:
			if hands==["spoon","sugar"] and courier.position.distance_to(Vector3(STILL)*3)<0.45:
				if not host:
					right_click(Vector3(STILL)*3+Vector3(0,1,-1),1.61)
				step = Step.RUNNING
		Step.RUNNING:
			if hands==["spoon",""] and still.remaining>0 and still.get("product")=="rum" and both_saw():
				if host:
					still.remaining = 0.15
				step = Step.READY
		Step.READY:
			if still.get("ready")=="rum" and both_saw():
				if host:
					interact()
				step = Step.COLLECTED
		Step.COLLECTED:
			if owner.state.hands==["spoon","rum"] and not still.has("ready") and owner.state.busy<=0 and both_saw():
				if host:
					owner.warp(STORE)
					right_click(g.world.props.shop.pos,1.48)
					courier.warp(Vector3(PRESS)*3)
				step = Step.SOLD
		Step.SOLD:
			var paid:bool = g.stock.cash==g.economy.PRICES.rum and g.stock.sales==g.stock.cash
			if (paid and owner.state.hands==["spoon",""] and owner.state.drunk==0
					and courier.position.distance_to(Vector3(PRESS)*3)<0.45):
				if not host:
					interact()
				step = Step.PRESSING
		Step.PRESSING:
			if g.stock.scrap==0 and press.remaining>0 and press.get("product")=="gun" and both_saw():
				if host:
					press.remaining = 0.15
				step = Step.COLLECT
		Step.COLLECT:
			if press.get("ready")=="gun" and courier.state.busy<=0:
				if not host:
					interact()
				step = Step.EQUIPPED
		Step.EQUIPPED:
			if hands==["spoon","gun"] and not press.has("ready"):
				if host:
					courier.warp(YARD)
					guard.pos = TARGET
					guard.yaw = 0.0
					guard.bribe = 0.0
				step = Step.FIRE
		Step.FIRE:
			if courier.position.distance_to(YARD)<0.25 and guard.pos.distance_to(TARGET)<0.1 and courier.state.busy<=0:
				if not host:
					right_click(guard.pos+Vector3.UP,1.61)
				step = Step.STARS
		Step.STARS:
			var ring = g.guard_models[0].get_node_or_null("Dizzy")
			if (g.patrol.unconscious(guard) and ring and ring.visible and ring.get_child_count()==4
					and g.guard_models[0].get_node("Root").position.y<0.35 and both_saw()):
				if host:
					courier.warp(Vector3(PRESS)*3)
					guard.dizzy = 0.3
				step = Step.AWAKE
		Step.AWAKE:
			if (not g.patrol.unconscious(guard) and g.patrol.level(guard)==g.patrol.Level.ALERT
					and not g.guard_models[0].get_node("Dizzy").visible):
				return true
	return false

func run():
	Engine.max_fps = 60
	var args = OS.get_cmdline_user_args()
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
		for guard in g.patrol.guards:
			guard.bribe = 60.0
			guard.pause = 60.0
		g.stock.scrap = 4
		for cell in [STILL,PRESS]:
			g.terrain.dig(cell,false)
			g.terrain.brace(cell)
			g.machines[cell] = {"kind":"still" if cell==STILL else "gunpress","remaining":0.0}
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+18000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(g):
			break
		if g.active and advance():
			print("PASS ",args[0]," saw shared rum, sale, gun batch, knockout stars and alert recovery")
			witness.finish(1)
			return
	if is_instance_valid(g):
		print("jobs ",g.machines," cash ",g.stock.cash," last notice ",g.ui.feed.text)
	push_error("%s failed at %s"%[args[0],Step.keys()[step]])
	quit(1)
