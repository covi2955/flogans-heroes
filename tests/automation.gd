extends SceneTree
## End-to-end test of a real camp. Craft two boilers and a wrench by hand,
## run a bin → still → chemist → bin line, save it and then raid the factory.
const BENCH := Vector3i(-3,-2,1)
const MAIN := Vector3i(-3,-2,0)
const FEED := Vector3i(-2,-2,0)
const BACKUP := FEED+Vector3i.FORWARD
const STILL := Vector3i(-1,-2,0)
const LAB := Vector3i(0,-2,0)
const HALL := Vector3i(1,-2,0)
const STORE := Vector3i(2,-2,0)
const T := preload("res://drive.gd").TRAVEL_TIME
var g
var p
var checks := 0
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func visit(cell:Vector3i):
	p.warp(Vector3(cell)*g.terrain.CELL)
	p.yaw = -PI/2
	p.tilt = 0


func use(action:String):
	p.state.busy = 0
	g.act(1,action)


func build(item:String,cell:Vector3i):
	visit(BENCH)
	use("recipe_"+item)
	var recipe:Dictionary = g.economy.GOODS[item]
	for i in recipe.wood:
		use("load_wood")
	for i in recipe.scrap:
		use("load_scrap")
	if recipe.has("components"):
		use("work_start")
		check(not g.workshops.workers.has(1) and g.machines[BENCH].input.scrap==recipe.scrap,"components required before work")
		for i in recipe.components:
			g.inventory.give(p,"component")
			use("put_left")
	use("work_start")
	g.workshops.tick(g.RECIPES.bench.time)
	use("work_stop")
	use("out_"+item)
	check(p.state.hands==[item,""] and g.machines[BENCH].input.is_empty(),"made "+item+" at the manual bench")
	if item=="wrench":
		return
	visit(cell)
	use("left")
	check(g.workshops.current(p).get("kind","")==item and p.state.hands==["",""],"assembled "+item)


func construct():
	for cell in [BENCH,MAIN,BACKUP,FEED,STILL,LAB,HALL,STORE]:
		g.terrain.dig(cell,false)
		g.terrain.brace(cell)
	p.state.hands = ["",""]
	g.stock.wood = 100
	g.stock.scrap = 50
	visit(BENCH)
	use("bench")
	use("upgrade")
	check(not g.machines[BENCH].geared and g.stock.scrap==50,"upgrade requires a wrench")
	build("boiler",MAIN)
	build("boiler",BACKUP)
	build("still",STILL)
	build("chemist",LAB)
	build("wrench",BENCH)
	for cell in [FEED,STORE]:
		visit(cell)
		var wood:int = g.stock.wood
		use("bin")
		check(g.stock.wood==wood-g.economy.BIN_WOOD and g.machines[cell].kind=="bin","wooden bin installed")
	visit(FEED)
	var bin:Dictionary = g.machines[FEED]
	use("left")
	use("put_left")
	check(not p.state.has("wiring") and bin.input=={"wrench":1},"stowing the wrench cancels a pending connection")
	use("in_wrench")
	var wood:int = g.stock.wood
	for i in g.workshops.BIN_SIZE+1:
		use("load_wood")
	check(bin.input=={"wood":g.workshops.BIN_SIZE} and g.stock.wood==wood-g.workshops.BIN_SIZE,"full bin rejects excess planks")
	for i in g.workshops.BIN_SIZE:
		use("in_wood")
	check(bin.input.is_empty() and g.stock.wood==wood,"unloading returns all planks to camp")
	for item in ["fruit","sugar","sugar"]:
		g.inventory.give(p,item)
		use("right")
	check(bin.input=={"fruit":1,"sugar":2},"hand items can be stored together")
	visit(STILL)
	use("recipe_sugar")
	g.stock.scrap = 1
	use("left")
	check(not g.machines[STILL].geared and g.stock.scrap==1,"one scrap is not enough")
	g.stock.scrap = 4
	for cell in [STILL,LAB]:
		visit(cell)
		use("left")
		use("upgrade")
		check(g.machines[cell].auto and g.machines[cell].geared and not g.machines[cell].powered,"wrench installs an unpowered gear")
	check(g.stock.scrap==0 and p.state.hands==["wrench",""],"two scrap per gear and the wrench is reusable")
	use("recipe_rum")
	g.inventory.give(p,"bone")
	use("put_right")


func wire(a:Vector3i,b:Vector3i,kind:="belt"):
	visit(a)
	if p.state.get("wire_kind","belt")!=kind:
		use("wire_kind")
	var count:int = g.drive.links.size()
	use("left")
	check(p.state.get("wiring")==a,"wrench starts at "+str(a))
	visit(b)
	use("left")
	check(not p.state.has("wiring") and g.drive.links.size()==count+1 and g.drive.links.back().kind==kind,"fitted "+kind+" to "+str(b))


func power():
	wire(MAIN,FEED)
	wire(FEED,STILL)
	wire(STILL,LAB)
	wire(FEED,STILL,"conveyor")
	wire(STILL,LAB,"conveyor")
	var feed:Dictionary = g.machines[FEED]
	check(feed.powered and feed.load==6 and feed.supply==6,"two machines and two conveyors exactly fit one boiler")
	g.simulate(0.25)
	g.drive.tick(T/2-0.25)
	var run:Dictionary = g.drive.links[3]
	check(run.item=="sugar" and is_equal_approx(run.phase,0.5),"host simulation picks the selected ingredient")
	wire(LAB,STORE,"conveyor")
	check(feed.overloaded and not g.machines[LAB].powered and feed.load==7,"one more conveyor stops the network")
	g.drive.tick(2*T)
	g.workshops.tick(10)
	check(run.phase==0.5 and feed.input.sugar==2 and g.machines[STILL].input.is_empty(),"overload freezes deliveries")
	visit(HALL)
	use("bin")
	check(not g.machines.has(HALL),"a bin cannot obstruct a conveyor")
	visit(LAB)
	use("mode")
	check(feed.powered and feed.load==5 and not g.machines[LAB].auto,"manual mode can restore power")
	use("mode")
	wire(BACKUP,FEED)
	check(feed.powered and feed.load==7 and feed.supply==12,"second boiler carries the load")
	g.drive.tick(T/2)
	g.workshops.tick(2)
	g.drive.tick(T/2)
	check(feed.input.sugar==1 and g.machines[STILL].input.is_empty() and g.machines[STILL].product=="rum","automatic still consumes exactly one sugar")


func save_and_resume():
	visit(FEED)
	use("bulkhead")
	var remaining:float = g.machines[STILL].remaining
	check(g.tunnels.doors.get(FEED+STILL,false) and not g.machines[STILL].powered,"bulkhead isolates the factory")
	g.drive.tick(4*T)
	g.workshops.tick(30)
	check(g.machines[STILL].remaining==remaining and g.drive.links[3].phase==0.5,"closed bulkhead pauses work and transfer")
	g.save_game()
	g.machines.clear()
	g.drive.links.clear()
	g.tunnels.sync({})
	check(g.load_game(),"load factory")
	var still:Dictionary = g.machines[STILL]
	check(g.drive.links.size()==7 and g.drive.links[3].blocked and not still.powered,"restore wiring behind closed bulkhead")
	check(still.recipe=="sugar" and still.auto and still.remaining==remaining and still.input.is_empty(),"paid batch restored")
	use("bulkhead")
	check(still.powered and still.supply==12,"open door restores power")
	g.drive.tick(T/2)
	check(still.input=={"sugar":1} and g.machines[FEED].input=={"fruit":1},"one mid-transfer package resumes")
	g.workshops.tick(remaining)
	check(still.output=={"rum":1} and still.input=={"sugar":1},"finishing a restored batch does not consume another sugar")
	visit(STILL)
	use("mode")
	g.drive.tick(T)
	var lab:Dictionary = g.machines[LAB]
	check(still.output.is_empty() and lab.input=={"bone":1,"rum":1},"station feeds another station")
	g.workshops.tick(g.RECIPES.chemist.time)
	check(lab.input.is_empty() and lab.output=={"charge":1},"automatic multi-ingredient processing")
	g.drive.tick(T/2)
	g.cave_in(HALL)
	check(g.drive.links.size()==6 and lab.output=={"charge":1} and g.machines[STORE].input.is_empty(),"collapse severs a conveyor without losing its package")
	g.terrain.dig(HALL,false)
	g.terrain.brace(HALL)
	wire(LAB,STORE,"conveyor")
	g.drive.tick(T)
	check(lab.output.is_empty() and g.machines[STORE].input=={"charge":1},"rebuilt conveyor feeds storage")
	use("in_charge")
	check(p.state.hands==["wrench","charge"] and g.machines[STORE].input.is_empty(),"collect alarm clock")
	visit(LAB)
	use("recipe_demolition")
	use("put_right")
	g.stock.scrap = 2
	use("load_scrap")
	use("load_scrap")
	g.workshops.tick(g.RECIPES.chemist.time)
	g.drive.tick(T)
	check(lab.input.is_empty() and lab.output.is_empty() and g.machines[STORE].input=={"demolition":1},"automatic lab converts clock and sends the demo bomb to storage")
	visit(STORE)
	use("in_demolition")
	check(p.state.hands==["wrench","demolition"] and g.machines[STORE].input.is_empty(),"retrieve distinct demo bomb from storage")


func raid():
	visit(STILL)
	use("left")
	use("work_start")
	g.workshops.tick(1)
	check(p.state.has("wiring") and g.workshops.workers.has(1),"working with a connection pending")
	g.punish(p,"Caught at a still")
	check(not p.state.has("wiring") and not g.workshops.workers.has(1) and not g.machines[STILL].running,"capture immediately stops manual work and wiring")
	g.add_pow(2,"Helper")
	var helper = g.players[2]
	helper.warp(Vector3(FEED)*g.terrain.CELL)
	helper.yaw = -PI/2
	helper.tilt = 0
	g.act(2,"bulkhead")
	helper.warp(Vector3(STILL)*g.terrain.CELL)
	g.act(2,"work_start")
	check(g.workshops.workers.has(2),"teammate resumes the paid manual batch")
	g.demolish(STILL)
	check(helper.state.capture>0 and g.workshops.workers.is_empty(),"raid captures worker and clears assignment")
	check(not g.machines.has(STILL) and not g.machines.has(LAB) and not g.machines.has(STORE),"raid destroys exposed factory")
	check(g.drive.links.size()==2 and g.machines[FEED].supply==12 and g.machines[FEED].load==0,"only protected belts remain")
	check(g.machines[FEED].input=={"fruit":1} and not g.tunnels.doors.has(FEED+STILL),"protected stock survives the raid")


func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://automation-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	g.set_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 500
	await physics_frame
	await physics_frame
	construct()
	power()
	save_and_resume()
	raid()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d automation checks, %d failures"%[checks,failures])
	await create_timer(1.1).timeout
	g.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
