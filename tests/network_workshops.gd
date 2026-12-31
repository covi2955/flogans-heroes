extends SceneTree
## Two players share a still. The guest adds sugar, the host takes the rum
## to town, then the guest fires a pop gun and automates its press. Run via
## bash tests/network_intel.sh workshops.
const STILL := Vector3i(0,-1,-3)
const PRESS := Vector3i(1,-1,-3)
const BOILER := PRESS+Vector3i.RIGHT
const BIN := PRESS+Vector3i.BACK
const STORE := Vector3(-9,0.02,-62)
const YARD := Vector3(0,0.02,2)
const TARGET := Vector3(0,0,-2)
enum Step {
	JOIN, BREW, SELECT, STIR, PAUSE, RESUME, RUNNING, READY, COLLECTED,
	SOLD, LOAD, PRESSING, COLLECT, EQUIPPED, FIRE, STARS, AWAKE,
	UPGRADE, BELT, SOURCE, POWER, POWERED, SWITCH, CONVEYOR, TARGET, CONNECT, AUTO, TRANSIT, DELIVERED
}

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
var next_scrap := 4

func _initialize():
	run.call_deferred()

func both_saw() -> bool:
	if host:
		return witness.confirmed>=step
	witness.observed.rpc_id(1,step)
	return true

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

func guest_action(cell:Vector3i,key:String) -> bool:
	if courier.position.distance_to(Vector3(cell)*3)>0.45:
		return false
	if not host:
		if courier.state.busy>0:
			return false
		g.link.act(key)
	return true

func automation() -> bool:
	var press:Dictionary = g.machines[PRESS]
	var bin:Dictionary = g.machines[BIN]
	var links:Array = g.drive.links
	var s = courier.state
	match step:
		Step.UPGRADE:
			if s.hands[1]=="wrench" and g.stock.scrap==2 and guest_action(PRESS,"right"):
				step = Step.BELT
		Step.BELT:
			if press.geared and press.auto and not press.powered and g.stock.scrap==0 and guest_action(PRESS,"right"):
				step = Step.SOURCE
		Step.SOURCE:
			if s.get("wiring")==PRESS:
				if host:
					courier.warp(Vector3(BOILER)*3)
				step = Step.POWER
		Step.POWER:
			if guest_action(BOILER,"right"):
				step = Step.POWERED
		Step.POWERED:
			if links.size()==1 and links[0].kind=="belt" and links[0].powered and press.powered:
				if host:
					courier.warp(Vector3(PRESS)*3)
				step = Step.SWITCH
		Step.SWITCH:
			if guest_action(PRESS,"wire_kind"):
				step = Step.CONVEYOR
		Step.CONVEYOR:
			if s.get("wire_kind")=="conveyor" and guest_action(PRESS,"right"):
				step = Step.TARGET
		Step.TARGET:
			if s.get("wiring")==PRESS:
				if host:
					courier.warp(Vector3(BIN)*3)
				step = Step.CONNECT
		Step.CONNECT:
			if guest_action(BIN,"right"):
				step = Step.AUTO
		Step.AUTO:
			if (links.size()==2 and links[1].kind=="conveyor" and links[1].powered
					and links[1].a==PRESS and links[1].b==BIN and press.running
					and press.product=="gun" and press.worker=="" and press.input.is_empty() and both_saw()):
				if host:
					press.remaining = 0.15
				step = Step.TRANSIT
		Step.TRANSIT:
			if links[1].item=="gun" and links[1].phase>0 and press.output.get("gun")==1 and bin.input.is_empty():
				step = Step.DELIVERED
		Step.DELIVERED:
			return links[1].item=="" and press.output.is_empty() and bin.input=={"gun":1} and s.hands[1]=="wrench"
	return false

func advance() -> bool:
	if step>=Step.UPGRADE:
		return automation()
	var owner = g.players[1]
	if step==Step.JOIN:
		for player in g.players.values():
			if player.state.name=="courier":
				courier = player
				if host:
					g.inventory.give(player,"sugar")
					player.warp(Vector3(STILL)*3)
					owner.warp(Vector3(STILL)*3+Vector3.RIGHT*0.85)
				# Only the guest can reliably observe every intermediate state.
				# The host waits for its acknowledgement after the restart.
				step = Step.RUNNING if host else Step.BREW
		return false
	var still:Dictionary = g.machines[STILL]
	var press:Dictionary = g.machines[PRESS]
	var guard:Dictionary = g.patrol.guards[0]
	var hands:Array = courier.state.hands
	match step:
		Step.BREW:
			if hands==["spoon","sugar"] and guest_action(STILL,"put_right"):
				step = Step.SELECT
		Step.SELECT:
			if hands==["spoon",""] and still.input.get("sugar",0)==1 and guest_action(STILL,"recipe_sugar"):
				step = Step.STIR
		Step.STIR:
			if still.recipe=="sugar" and guest_action(STILL,"work_start"):
				step = Step.PAUSE
		Step.PAUSE:
			if still.running and still.remaining<25 and still.get("product")=="rum":
				g.link.act("work_stop")
				step = Step.RESUME
		Step.RESUME:
			if not still.running and still.remaining>0 and still.input.is_empty() and guest_action(STILL,"work_start"):
				step = Step.RUNNING
		Step.RUNNING:
			if still.running and still.remaining>0 and still.get("product")=="rum" and both_saw():
				if host:
					still.remaining = 0.15
				step = Step.READY
		Step.READY:
			if still.output.get("rum",0)==1 and both_saw():
				if host:
					g.link.act("out_rum")
				step = Step.COLLECTED
		Step.COLLECTED:
			if owner.state.hands==["spoon","rum"] and still.output.is_empty() and owner.state.busy<=0 and both_saw():
				if host:
					owner.warp(STORE)
					right_click(g.world.props.shop.pos,1.48)
					courier.warp(Vector3(PRESS)*3)
				step = Step.SOLD
		Step.SOLD:
			var paid:bool = g.stock.cash==g.economy.PRICES.rum and g.stock.sales==g.stock.cash
			if (paid and owner.state.hands==["spoon",""] and owner.state.drunk==0
					and courier.position.distance_to(Vector3(PRESS)*3)<0.45):
				step = Step.PRESSING if host else Step.LOAD
		Step.LOAD:
			# Wait for the host's acknowledgement before loading another unit.
			if (press.recipe=="gun" and g.stock.scrap==next_scrap and courier.state.busy<=0
					and press.input.get("scrap",0)==4-next_scrap):
				if next_scrap>0:
					g.link.act("load_scrap")
					next_scrap -= 1
				else:
					g.link.act("work_start")
					step = Step.PRESSING
		Step.PRESSING:
			if g.stock.scrap==0 and press.remaining>0 and press.get("product")=="gun" and both_saw():
				if host:
					press.remaining = 0.15
				step = Step.EQUIPPED if host else Step.COLLECT
		Step.COLLECT:
			if press.output.get("gun",0)==1 and guest_action(PRESS,"out_gun"):
				step = Step.EQUIPPED
		Step.EQUIPPED:
			if hands==["spoon","gun"] and press.output.is_empty():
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
					and not g.guard_models[0].get_node("Dizzy").visible and both_saw()):
				if host:
					g.inventory.take(courier,1)
					g.inventory.give(courier,"wrench",1)
					g.stock.scrap = 2
					press.input.scrap = 4
				step = Step.UPGRADE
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
		var stations := {STILL:"still",PRESS:"gunpress",BOILER:"boiler",BIN:"bin"}
		for cell in stations:
			g.terrain.dig(cell,false)
			g.terrain.brace(cell)
			g.machines[cell] = {"kind":stations[cell],"remaining":0.0}
			g.workshops.normalize(g.machines[cell])
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+18000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(g):
			break
		if g.active and advance():
			print("PASS ",args[0]," saw rum, sale, knockout, alert recovery, powered gear and conveyor delivery")
			witness.finish(1)
			return
	if is_instance_valid(g):
		print("jobs ",g.machines," links ",g.drive.links," cash ",g.stock.cash," last notice ",g.ui.feed.text)
	push_error("%s failed at %s"%[args[0],Step.keys()[step]])
	quit(1)
