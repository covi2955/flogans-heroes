extends SceneTree
## Live host, original guest, late joiner, then a clean process on the host save.
## The guest acknowledges each stage before the host advances the roll-call clock.
const YARD := Vector3(1,0.02,1)
const LAST_TOWER := "tower_1_1"
enum Stage { LOW, MEDIUM, SEARCH, RECALL, LATE }
class Witness:
	extends "res://tests/peer_barrier.gd"
	var confirmed := -1

	@rpc("any_peer","reliable")
	func observed(step:int):
		if multiplayer.is_server():
			confirmed = step

var witness := Witness.new()
var game
var role: String
var stage := Stage.LOW

func _initialize():
	Engine.max_fps = 60
	run.call_deferred()

func together() -> bool:
	if role=="host":
		return witness.confirmed>=stage
	witness.observed.rpc_id(1,stage)
	return true

func towers() -> int:
	var count := 0
	for prop in game.world.props.values():
		if prop.kind=="tower":
			count += 1
	return count

func lights() -> int:
	var count := 0
	for light in game.world.find_children("*","SpotLight3D",true,false):
		if light.is_visible_in_tree() and light.light_energy>0:
			count += 1
	return count

func matches(tier:int) -> bool:
	if game.security.tier!=tier or game.security.points!=[0,game.security.MEDIUM_AT,game.security.HIGH_AT][tier]:
		return false
	var guards:Array = game.patrol.guards
	var dogs:int = guards.filter(func(g): return g.dog).size()
	return (guards.size()==4+2*tier and dogs==1+tier and game.guard_models.size()==guards.size()
		and game.guard_labels.size()==guards.size() and towers()==2+tier
		and game.night()==(tier!=0) and lights()==(0 if tier==0 else 2+tier))

func escorts() -> int:
	var handlers := {}
	for dog in game.patrol.guards:
		if not dog.dog or dog.duty!="escort":
			continue
		if dog.handler<0 or dog.handler>=game.patrol.guards.size():
			return -1
		var guard:Dictionary = game.patrol.guards[dog.handler]
		if guard.dog or guard.village or handlers.has(dog.handler):
			return -1
		handlers[dog.handler] = true
	return handlers.size()

func high_camp() -> bool:
	return (matches(2) and escorts()==0 and game.clock.phase=="FREE" and game.search.data.is_empty()
		and game.damage.get(LAST_TOWER)==1 and game.world._structures[LAST_TOWER].count==1
		and game.players[1].position.distance_to(YARD)<0.25)

func advance() -> bool:
	var host := role=="host"
	match stage:
		Stage.LOW:
			if game.players.size()==2 and matches(0) and escorts()==0 and together():
				if host:
					# Stage the marks from earlier incidents just below each
					# threshold. The alarm and missed call trigger the promotions.
					game.security.points = game.security.MEDIUM_AT-2
					game.clock.time = 1280.0
					game.sound_alarm()
					# A second witness to this same incident cannot count it twice.
					game.sound_alarm()
				stage = Stage.MEDIUM
		Stage.MEDIUM:
			if game.clock.phase=="ROLL CALL" and matches(1) and escorts()==2 and together():
				if host:
					# Both prisoners stay at their spawn, outside the roll-call circle.
					game.security.points = game.security.HIGH_AT-game.security.MISSED_CALL_MARKS
					game.clock.wait = 0.0
				stage = Stage.SEARCH
		Stage.SEARCH:
			if game.clock.phase=="SEARCH" and matches(2) and escorts()==3 and together():
				if host:
					# Keep the curfew from launching a new investigation while
					# the late player connects. Escorts should be recalled.
					for guard in game.patrol.guards:
						if not guard.dog:
							guard.bribe = 90.0
					for p in game.players.values():
						p.warp(YARD if p==game.me else Vector3.LEFT)
					game.damage[LAST_TOWER] = 1
					game.world.set_damage(LAST_TOWER,1)
					game.dirty = true
				stage = Stage.RECALL
		Stage.RECALL:
			if high_camp() and together():
				if host:
					game.host_save = true
					game.save_game()
					game.host_save = false
					print("HIGH_SAVED")
				stage = Stage.LATE
		Stage.LATE:
			return high_camp() and game.players.size()==(1 if role=="restore" else 3)
	return false

func run():
	var args := OS.get_cmdline_user_args()
	role = args[0]
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	witness.name = "TestBarrier"
	game.add_child(witness)
	game.host_save = false
	game.ui.resume.button_pressed = role=="restore"
	game.ui.port.text = args[1]
	game.ui.nickname.text = "host" if role=="restore" else role
	game.ui.address.text = "127.0.0.1"
	game.ui.code.text = "security"
	if role in ["late","restore"]:
		stage = Stage.LATE
	game.start({"host":"host","restore":"solo"}.get(role,"join"))
	if role=="host" and game.active:
		game.clock.time = 720.0  # Test the transition from daylight to night.
		print("SERVER_READY")
	var deadline := Time.get_ticks_msec()+45000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if not is_instance_valid(game):
			break
		if game.active and advance():
			print("PASS ",role," verified High security, roster, night lighting and tower damage")
			if role=="restore":
				game.queue_free()
				await create_timer(0.35).timeout
				quit()
			else:
				witness.finish(2)
			return
	if is_instance_valid(game):
		print("Security ",game.security.tier," points ",game.security.points," phase ",game.clock.phase,
			" patrol ",game.patrol.guards.size()," escorts ",escorts()," towers ",towers()," lights ",lights()," damage ",game.damage)
	push_error("%s failed at %s" % [role,Stage.keys()[stage]])
	quit(1)
