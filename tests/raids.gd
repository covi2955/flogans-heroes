extends SceneTree
## Run with an isolated XDG_DATA_HOME. Exercise host actions and actual camp sight lines.
const SHAFT := Vector3i(0,-1,-2)
const HALL := SHAFT + Vector3i.BACK
const EDGE := SHAFT + HALL
const DEEP := SHAFT + Vector3i.DOWN
const SIDE := SHAFT + Vector3i.LEFT
var game
var pawn
var otto
var fritz
var dog
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok, message):
	checks += 1
	if not ok:
		push_error(message)
		failures += 1

func act(key):
	pawn.state.busy = 0.0
	game.act(1,key)

func inspect():
	game.patrol.sight_clock = 0
	game.patrol.tick(0.02)

func run():
	game = load("res://camp.tscn").instantiate()
	game.save_path = "user://raids-%d.save" % OS.get_process_id()
	root.add_child(game)
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.set_physics_process(false)
	pawn = game.me
	otto = game.patrol.guards[0]
	fritz = game.patrol.guards[1]
	dog = game.patrol.guards[2]
	await physics_frame
	await physics_frame
	test_theft()
	test_connections()
	test_doors()
	test_discovery()
	test_legacy_save()
	await test_cleared_tower()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	await create_timer(1.3).timeout
	print("%d raid checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func deploy_dog(point:Vector3):
	# Fritz is responding elsewhere. Only his escort can witness this action.
	fritz.pos = Vector3(-18,0,-1)
	fritz.bribe = 0
	game.patrol.investigate(fritz,point,true)
	dog.bribe = 0
	dog.duty = "escort"
	dog.handler = 1
	dog.pos = point
	dog.sniff = 0

func test_theft():
	pawn.warp(Vector3(8.32,0.03,-0.94))
	pawn.yaw = 0.0
	pawn.tilt = -0.38
	dog.bribe = 120.0
	for guard in [otto,fritz]:
		guard.pos = Vector3(8,0,6)
		guard.yaw = 0
	check(not game.patrol.stop_theft(pawn),"office wall blocks both witnesses")
	for guard in [otto,fritz]:
		guard.pos = Vector3(2,0,-0.94)
		guard.yaw = -PI/2
	check(game.focus(pawn)=="bench_1","bench selected")
	act("use")
	check(game.stock.caught==0 and pawn.state.jail==0 and otto.chase=="startle","theft triggers a reaction first")
	for i in 75:
		game.patrol.tick(0.05)
	check(game.stock.caught==1 and pawn.state.capture>0,"two witnesses arrest only once on contact")
	check(game.stock.wood==0 and game.damage.is_empty(),"stopped theft grants no wood or damage")
	game._tick_pow(pawn,2.0)
	pawn.state.jail = 0
	pawn.warp(Vector3(8.32,0.03,-0.94))
	game._prop(1,pawn,"stash")
	check(pawn.state.wanted and game.stock.stash and game.stock.wood==0,"daily stash also watched")
	for i in 46:
		game.patrol.tick(0.05)
	game._tick_pow(pawn,2.0)
	check(pawn.state.jail==game.klink_seconds,"repeat theft also earns a full sentence")
	pawn.state.jail = 0
	pawn.warp(Vector3(8.32,0.03,-0.94))
	otto.pos = Vector3(2,0,-0.94)
	fritz.bribe = 120.0
	otto.yaw = PI/2
	act("use")
	check(game.stock.wood==1 and game.stock.caught==2,"facing away and bribe protect thief")
	otto.yaw = 0.0
	otto.bribe = 120.0
	# Start a fresh suspicion reading after the two confirmed alarms above.
	game.clock.alarm = 0.0
	deploy_dog(Vector3(8,0,1))
	var suspicion = game.clock.alarm
	act("use")
	check(game.stock.wood==2 and game.clock.alarm>suspicion and game.stock.caught==2,"dog barks but cannot arrest")
	act("use")
	check(pawn.state.duty>0,"unseen last support triggers duty")
	pawn.state.duty = 0
	pawn.state.jail = 0.0
	game.clock.alarm = 0.0
	game.clock.phase = "FREE"
	dog.bribe = 120.0

func test_connections():
	var tunnels = game.tunnels
	var cells = {}
	for cell in [SHAFT,HALL,DEEP,SIDE,HALL+Vector3i.LEFT]:
		cells[cell] = {"open":cell==SHAFT or cell==DEEP,"hidden":false}
	tunnels.set_door(EDGE,true)
	check(tunnels.reachable(SHAFT,cells).size()==5,"loop bypasses a single closed door")
	tunnels.set_door(SIDE+HALL+Vector3i.LEFT,true)
	check(tunnels.reachable(SHAFT,cells).size()==3,"sealing both routes blocks the loop")
	cells[DEEP].hidden = true
	check(tunnels.reachable(SHAFT,cells).size()==2,"covered internal hatch stops a raid")
	cells[DEEP].hidden = false
	cells[DEEP].open = false
	check(tunnels.reachable(DEEP,cells).size()==1,"stacked cells with no ladder are separate")
	cells[DEEP].open = true
	check(tunnels.reachable(DEEP,cells).size()==3,"open ladder traversed upward")
	tunnels.sync({})
	cells.clear()
	for i in 2000:
		cells[SHAFT+Vector3i.DOWN*i] = {"open":true,"hidden":false}
	check(tunnels.reachable(SHAFT,cells).size()==2000,"large shafts are traversed iteratively")

func test_doors():
	for cell in [SHAFT,HALL,SIDE,DEEP]:
		game.terrain.dig(cell,cell==SHAFT or cell==DEEP)
		game.terrain.brace(cell)
	game.machines[HALL] = {"kind":"still","remaining":10.0}
	game.machines[SIDE] = {"kind":"press","remaining":9.0}
	pawn.warp(Vector3(HALL)*3)
	pawn.yaw = 0.0
	pawn.tilt = 0.0
	game.stock.wood = 1
	act("bulkhead")
	check(game.tunnels.doors.is_empty() and game.stock.wood==1,"reject insufficient funds")
	game.stock.wood = 3
	pawn.warp(Vector3(EDGE)*1.5+Vector3.BACK*0.25)
	act("bulkhead")
	check(game.tunnels.doors.is_empty() and game.stock.wood==3,"do not build through a pawn")
	pawn.warp(Vector3(HALL)*3)
	act("bulkhead")
	check(game.tunnels.doors.get(EDGE,false) and game.stock.wood==1,"build camouflaged bulkhead")
	pawn.warp(Vector3(EDGE)*1.5+Vector3.BACK*0.6)
	check(game.shaft(pawn)==Vector3i.ZERO,"cannot use a ladder through the door")
	pawn.warp(Vector3(SHAFT)*3)
	pawn.yaw = PI
	act("bulkhead")
	check(not game.tunnels.doors[EDGE] and game.stock.wood==1,"open for free from opposite side")
	pawn.tilt = 0
	act("cover")
	check(game.terrain.cells[SHAFT].hidden,"conceal surface entrance from below")

func test_discovery():
	otto.pos = Vector3(0,0,-12)
	otto.yaw = PI
	otto.pause = 20.0
	otto.bribe = 0
	inspect()
	check(otto.phase=="","ordinary patrol ignores covered shaft")
	game.clock.phase = "SEARCH"
	inspect()
	check(otto.phase=="","search ignores covered shaft")
	game.clock.phase = "FREE"
	act("climb")
	for i in 45:
		game.set_move(1,Vector2.UP,PI,0.0,false,false)
		pawn.walk(1.0/60)
	act("use")
	act("use")
	check(not game.terrain.cells[SHAFT].hidden,"peek then open from below")
	otto.bribe = 60.0
	deploy_dog(game.center(SHAFT))
	inspect()
	check(otto.phase=="" and dog.phase=="" and dog.sniff>0,"bribed guard ignores shaft and dog only barks")
	dog.bribe = 60
	otto.bribe = 0
	otto.yaw = 0
	inspect()
	check(otto.phase=="","patrol must face the shaft")
	otto.yaw = PI
	fritz.bribe = 0
	fritz.pos = otto.pos
	fritz.yaw = PI
	fritz.pause = 20
	inspect()
	check(otto.phase=="approach" and fritz.phase=="","one patrol claims the exposed entrance")
	act("cover")
	check(not game.terrain.cells[SHAFT].hidden,"too late to conceal after discovery")
	var descended = false
	for i in 160:
		game.patrol.tick(0.05)
		descended = descended or (otto.phase=="descend" and otto.pos.y< -1)
		if otto.phase=="whistle":
			break
	check(descended and otto.phase=="whistle" and otto.pos.y==-3,"guard reaches ladder and whistles underground")
	check(game.terrain.cells.size()==4,"network intact during warning")
	pawn.warp(Vector3(HALL)*3)
	pawn.yaw = 0
	act("bulkhead")
	game.save_game()
	game.tunnels.sync({})
	otto.phase = ""
	check(game.load_game() and otto.phase=="whistle" and game.tunnels.doors.get(EDGE,false),"restore a raid and door mid-whistle")
	game.add_pow(2,"Accomplice")
	game.players[2].warp(Vector3(DEEP)*3)
	for i in 110:
		game.patrol.tick(0.05)
	check(otto.phase=="" and otto.pos.y==0,"guard climbs out")
	check(game.terrain.cells.size()==1 and game.terrain.cells.has(HALL),"last-second bulkhead isolates workshop")
	check(game.machines.size()==1 and game.machines[HALL].remaining==10.0,"reachable jobs destroyed and isolated job retained")
	check(game.tunnels.doors.is_empty(),"destroyed side no longer has a door")
	check(game.players[2].state.capture>0 and pawn.state.capture==0 and pawn.state.jail==0,"only exposed prisoner punished")
	game.terrain.dig(SHAFT,true)
	game.tunnels.set_door(EDGE,true)
	game.cave_in(SHAFT)
	check(game.terrain.cells.has(SHAFT) and game.tunnels.doors.has(EDGE),"natural cave-ins cannot destroy a ladder")
	game.terrain.dig(SIDE,false)
	game.tunnels.set_door(SHAFT+SIDE,true)
	game.cave_in(SIDE)
	check(not game.tunnels.doors.has(SHAFT+SIDE) and game.tunnels.doors.has(EDGE) and game.machines.has(HALL),"natural collapse clears only adjoining doors")

func test_legacy_save():
	game.save_game()
	var file = FileAccess.open(game.save_path,FileAccess.READ)
	var save = file.get_var(false)
	file.close()
	save.map.erase("doors")
	for guard in save.guards:
		for key in ["phase","progress","shaft"]:
			guard.erase(key)
	file = FileAccess.open(game.save_path,FileAccess.WRITE)
	file.store_var(save)
	file.close()
	check(game.load_game() and otto.phase=="" and game.tunnels.doors.is_empty(),"0.1.0 saves load")

func test_cleared_tower():
	var target = Vector3i(7,-1,-5)
	var tower = "tower_1_-1"
	game.patrol.build_grid()
	check(not game.can_open(target),"watchtower occupies the shaft site")
	for guard in game.patrol.guards:
		guard.bribe = 60
	pawn.warp(Vector3(19,0,-15))
	for i in game.world.props[tower].max:
		game._prop(1,pawn,tower)
	await physics_frame
	await physics_frame
	inspect()
	var point = Vector2i(21,-15)
	check(game.can_open(target) and not game.patrol.grid.is_point_solid(point),"patrol can enter a shaft under a demolished tower")
