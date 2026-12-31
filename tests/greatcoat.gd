extends SceneTree
## The host resolves consent, clearance, physical movement and guard greetings.
const DT := 1.0/60.0
var g
var driver
var rider
var guard
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,topic:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(topic)

func pair(at:=Vector3.ZERO):
	driver.warp(at)
	rider.warp(at+Vector3.BACK*1.6)
	driver.yaw = 0
	rider.yaw = 0
	driver.state.busy = 0
	rider.state.busy = 0
	driver.state.hands = ["spoon","greatcoat"]
	g.act(1,"right")
	g.act(2,"use")
	check(driver.state.get("trick",{}).get("role")=="bottom" and rider.state.get("trick",{}).get("role")=="top","two willing players form an officer")

func consent():
	driver.warp(Vector3.ZERO)
	driver.state.hands = ["spoon","greatcoat"]
	rider.warp(Vector3.BACK*3)
	g.act(1,"right")
	check(g.coat.hint(driver).contains("Waiting") and not rider.state.has("trick"),"invitation alone does not drag anyone in")
	check(g.coat.hint(rider)=="","distant join rejected")
	rider.warp(Vector3.BACK*1.6)
	rider.yaw = PI
	check(g.coat.hint(rider)=="","joiner must face inviter")
	rider.yaw = 0
	rider.state.uniform = true
	check(g.coat.hint(rider)=="" and not g.coat.action(2,rider,"use"),"one disguise at a time")
	rider.state.erase("uniform")
	check(g.coat.hint(rider).contains("F"),"join prompt in reach")
	g.clock.elapsed += 13.0
	g.coat.tick(DT)
	check(not driver.state.has("trick"),"stale invitations expire")
	pair()
	g.act(1,"drop_right")
	g.act(2,"left")
	check(driver.state.hands[1]=="greatcoat" and rider.state.excavation.is_empty(),"paired hands are occupied")
	g._process(DT)
	check(g.coat._models.size()==1 and not rider.model.visible and not g.hands.visible,"one combined model")
	var wire = bytes_to_var(var_to_bytes(g.snapshot()))
	check(wire.players[1][4].trick.partner==2 and wire.players[2][4].trick.partner==1,"reciprocal pairing survives a snapshot")
	g.act(2,"use")
	g._process(DT)
	check(not rider.state.has("trick") and not driver.state.has("trick") and rider.model.visible and g.hands.visible,"top can dismount and normal hands return")

func walk(steps:int,duck_bottom:bool,duck_top:bool):
	for i in steps:
		g.set_move(1,Vector2.UP,0,0,false,duck_bottom)
		g.set_move(2,Vector2.LEFT,0,0,false,duck_top)
		g._tick_pow(driver,DT)
		g._tick_pow(rider,DT)
		g.coat.tick(DT)

func door():
	pair(Vector3(-12,0.02,-3.0))
	walk(45,false,false)
	check(driver.position.z< -3.3 and driver.position.z> -4.5 and driver.state.trick.bump,"driver steers but hat hits mess hall lintel")
	walk(10,true,false)
	check(driver.position.z> -4.5,"one duck cannot enter")
	walk(65,true,true)
	check(driver.position.z< -5 and rider.position==driver.position,"simultaneous duck clears doorway with passenger")
	g.act(1,"use")
	check(not rider.state.has("trick"),"bottom can dismount")

func challenge():
	pair()
	guard.pos = Vector3(0,0,-3)
	guard.yaw = PI
	guard.bribe = 0
	rider.state.hands = ["pick","file"]
	g.patrol._observe(guard,rider)
	g.patrol._observe(guard,driver)
	check(not rider.state.wanted and not driver.state.trick.challenge.is_empty(),"guard asks for a salute instead of spotting items")
	g.coat.tick(DT)
	check(not driver.state.trick.passed.has(guard.label),"holding nothing is not a salute")
	rider.yaw = PI
	g.act(2,"left")
	g.coat.tick(DT)
	check(not driver.state.trick.passed.has(guard.label),"saluting the wrong direction fails")
	rider.yaw = 0
	g.coat.tick(DT)
	check(driver.state.trick.passed.has(guard.label) and driver.state.trick.challenge.is_empty(),"top answers the challenge")
	g.patrol._observe(guard,driver)
	check(driver.state.trick.challenge.is_empty(),"same guard remembers greeting")
	g.clock.elapsed += 14.0
	g.patrol._observe(guard,driver)
	g.clock.elapsed += 3.1
	g.coat.tick(DT)
	check(not driver.state.has("trick") and not rider.state.has("trick"),"ignored challenge ends disguise")
	check(driver.state.wanted and rider.state.wanted and guard.chase=="startle","both impostors wanted after exposure")

func custody():
	pair()
	g.punish(rider,"test")
	check(not driver.state.has("trick") and not rider.state.has("trick") and driver.state.hands[1]=="greatcoat","capture releases partner")
	rider.state.capture = 0.0
	pair()
	g.save_game()
	g.remove_pow(2)
	check(not driver.state.has("trick"),"disconnect frees partner")
	g.remove_pow(1)
	check(g.load_game(),"save while paired loads")
	g.add_pow(1,g.link.nickname)
	g.add_pow(2,"Bert")
	driver = g.players[1]
	g.me = driver
	rider = g.players[2]
	guard = g.patrol.guards[0]
	check(not driver.state.has("trick") and not rider.state.has("trick") and driver.state.hands[1]=="greatcoat","resume unpaired with coat")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.save_path = "user://greatcoat-%d.save"%OS.get_process_id()
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.add_pow(2,"Bert")
	await physics_frame
	await physics_frame
	driver = g.me
	rider = g.players[2]
	consent()
	door()
	custody()
	challenge()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print(checks," greatcoat checks, ",failures," failures")
	await create_timer(0.25).timeout
	g.queue_free()
	await create_timer(0.25).timeout
	quit(1 if failures else 0)
