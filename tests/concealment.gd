extends SceneTree
## Host rules for cover upgrades, guarded peeks and resumable capture.
const SHAFT := Vector3i(0,-1,-2)
var game
var pawn
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(condition,description):
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func act(action):
	pawn.state.busy = 0.0
	game.act(1,action)

func climb(axis,steps):
	for i in steps:
		game.set_move(1,axis,-PI/2,0,false,false)
		pawn.walk(1.0/60)

func inspect():
	game.patrol.sight_clock = 0
	game.patrol.tick(0.02)

func run():
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.save_path = "user://conceal-%d.save" % OS.get_process_id()
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.set_physics_process(false)
	pawn = game.me
	for guard in game.patrol.guards:
		guard.bribe = 250.0
	game.terrain.dig(SHAFT,true)
	game.terrain.brace(SHAFT)
	await physics_frame
	await physics_frame
	cover_actions()
	detection()
	custody()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	await create_timer(1.2).timeout
	print("%d cover and custody checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func cover_actions():
	var cell = game.terrain.cells[SHAFT]
	pawn.warp(Vector3(SHAFT)*3)
	game.stock.wood = 2
	act("cycle_cover")
	act("use")
	check(not cell.hidden and game.stock.wood==2,"no free tier two hatch")
	game.stock.wood = 5
	act("use")
	check(cell.hidden and cell.disguise==2 and game.stock.wood==2,"F fits selected hatch and closes it")
	act("cover")
	check(cell.hidden and cell.disguise==3 and game.stock.wood==0,"upgrade charges only the difference")
	act("use")
	check(cell.hidden and not pawn.state.peeking,"cannot skip the ladder from below")
	act("climb")
	climb(Vector2.UP,55)
	act("use")
	check(pawn.state.peeking and cell.hidden,"first F peeks through closed cover")
	climb(Vector2.DOWN,10)
	check(not pawn.state.peeking and cell.hidden,"S withdraws safely")
	climb(Vector2.UP,24)
	act("use")
	act("use")
	check(not pawn.state.peeking and not cell.hidden and cell.disguise==3,"second F opens and keeps finish")
	climb(Vector2.UP,35)
	game.add_pow(2,"Lookout")
	var helper = game.players[2]
	helper.warp(game.center(SHAFT)+Vector3.FORWARD*1.2)
	helper.tilt = -1.35
	game.act(2,"use")
	check(not cell.hidden,"teammate cannot close hatch through a body")
	climb(Vector2.DOWN,80)
	helper.state.busy = 0
	game.act(2,"use")
	check(cell.hidden and game.stock.wood==0,"free closure from above")
	game.remove_pow(2)

func detection():
	var patrol = game.patrol
	for tier in [1,2,3]:
		var seam = patrol.discovery_chance(tier,1)
		var peek = patrol.discovery_chance(tier,2)
		var direct = patrol.discovery_chance(tier,3)
		check(0<seam and seam<peek and peek<0.2 and direct>0.5 and direct<=1.0,"direct gaze is the real hazard")
		if tier>1:
			for risk in [1,2,3]:
				check(patrol.discovery_chance(tier,risk)<patrol.discovery_chance(tier-1,risk),"every tier lowers risk")
	var guard = patrol.guards[0]
	guard.pause = 60
	guard.pos = game.center(SHAFT) + Vector3.BACK*1.5
	guard.yaw = 0
	guard.bribe = 0
	# Choose a seed that misses a seam but would find a direct peek.
	for seed_value in range(1,100):
		patrol.rng.seed = seed_value
		var roll = patrol.rng.randf()
		if roll>0.15 and roll<0.45:
			patrol.rng.seed = seed_value
			break
	inspect()
	var after = patrol.rng.state
	for i in 25:
		inspect()
	check(guard.phase=="" and patrol.rng.state==after,"one recognition roll for a continuous inspection")
	guard.pos = game.center(SHAFT)+Vector3.BACK*4
	guard.yaw = PI
	act("climb")
	climb(Vector2.UP,65)
	act("use")
	inspect()
	check(pawn.state.peeking and guard.phase=="","peek stays hidden behind a guard")
	guard.yaw = 0.0
	for seed_value in range(1,100):
		patrol.rng.seed = seed_value
		if patrol.rng.randf()<0.5:
			patrol.rng.seed = seed_value
			break
	inspect()
	check(guard.phase=="approach" and not game.terrain.cells[SHAFT].hidden,"direct gaze exposes a camouflaged hatch and starts a raid")
	climb(Vector2.ZERO,1)
	check(not pawn.state.peeking,"exposure exits peek")

func custody():
	pawn.warp(Vector3(3,0,0))
	game.klink_seconds = 67
	game.punish(pawn,"Test capture")
	game._tick_pow(pawn,0.4)
	check(pawn.state.fade>0 and pawn.state.fade<1 and pawn.state.jail==0,"fade starts before transfer")
	game.save_game()
	game.klink_seconds = 12
	game.remove_pow(1)
	check(game.load_game(),"capture reload")
	game.add_pow(1,game.link.nickname)
	pawn = game.players[1]
	game.me = pawn
	game._tick_pow(pawn,0.45)
	check(pawn.state.fade==1 and pawn.position==game.world.jail and pawn.state.jail==67,"saved setting and blackout transfer")
	game._tick_pow(pawn,1)
	game.balls.tick(0.02)
	check(pawn.state.fade==0 and pawn.state.ball.held and pawn.state.hands==["ball",""],"release controls with just the ball")
	var booze = game.stock.booze
	act("draw_bottle")
	act("left")
	check(game.stock.booze==booze and pawn.state.dirt==0,"normal interactions blocked in custody")
	game._tick_pow(pawn,67)
	game.balls.tick(0.02)
	check(pawn.state.jail==0 and not pawn.state.has("ball"),"release clears ball")
