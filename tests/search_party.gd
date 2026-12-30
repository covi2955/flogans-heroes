extends SceneTree
## Exercise the live camp grid, host clock, bribes, capture and handler raids.

const SHAFT := Vector3i(-1,-1,-8)
const STEP := 1.0/30.0
var game
var pawn
var party
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	game = load("res://camp.tscn").instantiate()
	game.save_path = "user://search-%d.save" % OS.get_process_id()
	root.add_child(game)
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.set_physics_process(false)
	party = game.search
	pawn = game.me
	await physics_frame
	await physics_frame
	for guard in game.patrol.guards:
		guard.bribe = 200.0
	game.patrol.tick(STEP)
	roll_call()
	woods()
	hatch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	await create_timer(1.1).timeout
	print("%d search party checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func roll_call() -> void:
	pawn.warp(Vector3(-2,0.02,-23))
	game.clock.grace = 10.0
	game.sound_alarm()
	game._schedule(39.5)
	game.sound_alarm()
	party.tick(STEP)
	check(game.clock.phase=="ROLL CALL" and party.data.is_empty(),"no dogs before deadline")
	game._schedule(0.6)
	party.tick(STEP)
	party.update_view(STEP)
	check(game.clock.phase=="SEARCH" and party.data.dogs.size()==2,"two dogs at expired deadline")
	check(pawn.state.seen and pawn.state.capture<=0,"bark gives warning before the catch")
	var snap = game.snapshot()
	check(snap.search.dogs[0].suspect==pawn.state.name,"co-op snapshot includes search target")
	pawn.yaw = PI
	game.act(1,"draw_bone")
	pawn.state.busy = 0
	game.act(1,"right")
	check(game.stock.bones==0 and party.data.dogs[0].bribe>0,"use spends a bone and distracts the nearest dog")
	game.save_game()
	party.data = {}
	check(game.load_game() and party.data.dogs[0].bribe>0,"saving preserves search and distraction")
	pawn.warp(Vector3.ZERO)
	game._schedule(STEP)
	party.tick(STEP)
	check(game.clock.phase=="FREE" and party.data.is_empty(),"all present recalls the dogs")

func woods() -> void:
	pawn.warp(Vector3(37,0.01,23))
	game.roll_call()
	game._schedule(40.1)
	pawn.sneak = true
	party.tick(STEP)
	check(party.data.dogs[0].suspect=="","sneaking keeps distant dogs off the trail")
	pawn.sneak = false
	party.tick(STEP)
	check(party.data.dogs[0].suspect==pawn.state.name,"surface scent leads into woods")
	game.add_pow(2,"Pockets")
	var friend = game.players[2]
	friend.warp(Vector3(-51,0.01,32))
	party.tick(STEP)
	check(party.data.dogs[1].suspect=="Pockets","second hound can follow a second missing player")
	var last: Vector3 = party.data.dogs[1].trail
	friend.warp(Vector3(6,-3,-27))
	party.tick(STEP)
	check(party.data.dogs[1].trail==last,"dogs only follow the last surface fix")
	game.remove_pow(2)
	var stayed_out := true
	for i in 1050:
		party.tick(STEP)
		for dog in party.data.dogs:
			if game.inside(dog.pos):
				stayed_out = false
		if pawn.state.capture>0:
			break
	check(stayed_out,"grid routes dogs around the camp fence")
	check(game.stock.caught==1 and pawn.state.capture>0,"tracking ends in physical capture")
	game._schedule(STEP)
	party.tick(STEP)
	check(party.data.is_empty(),"a captured prisoner counts as present")
	pawn.state.capture = 0.0

func hatch() -> void:
	pawn.warp(Vector3(-42,-3,-42))
	game.terrain.dig(SHAFT,true)
	game.terrain.brace(SHAFT)
	game.terrain.install(SHAFT,3)
	game.roll_call()
	game._schedule(40.1)
	for seed_value in range(1,100):
		game.patrol.rng.seed = seed_value
		if game.patrol.rng.randf()>0.5:
			game.patrol.rng.seed = seed_value
			break
	party.tick(STEP)
	check(party.data.dogs[0].suspect=="" and party.data.dogs[1].suspect=="","underground movement leaves no scent")
	var dog: Dictionary = party.data.dogs[0]
	dog.pos = game.center(SHAFT)+Vector3.RIGHT
	dog.inspected = {}
	party._sniff(dog,party.data.handler)
	var state = game.patrol.rng.state
	for i in 20:
		party._sniff(dog,party.data.handler)
	check(game.terrain.cells[SHAFT].hidden and state==game.patrol.rng.state,"one seam check per pass")
	dog.inspected = {}
	for seed_value in range(1,200):
		game.patrol.rng.seed = seed_value
		if game.patrol.rng.randf()<0.06:
			game.patrol.rng.seed = seed_value
			break
	party._sniff(dog,party.data.handler)
	check(game.patrol.claimed(SHAFT) and not game.terrain.cells[SHAFT].hidden,"dog exposes hatch and reserves raid")
	pawn.warp(Vector3.ZERO)
	game._schedule(STEP)
	var warning := false
	for i in 360:
		party.tick(STEP)
		if party.raid_warning().contains("Collapse"):
			warning = true
	check(warning,"handler whistle warning survives recall")
	check(not game.terrain.cells.has(SHAFT) and party.data.is_empty(),"handler finishes raid and leaves")
