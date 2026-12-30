extends SceneTree
## Unit tests for wiring and delivery independent of the scene and recipe list.
const Drive = preload("res://drive.gd")
const A := Vector3i(0,-2,0)
const B := A+Vector3i.RIGHT
const C := B+Vector3i.RIGHT
const D := C+Vector3i.RIGHT
const E := D+Vector3i.RIGHT
const T := Drive.TRAVEL_TIME
var game: Dictionary
var drive
var checks := 0
var failures := 0

# Only the recipe lookups and inventory accessors are substituted.
class Stock:
	func can_load(job: Dictionary, item: String) -> bool:
		var total := 0
		for count in job.input.values():
			total += count
		return total<job.capacity and item!="forbidden"

	func input_target(job: Dictionary, item: String) -> int:
		return job.recipe.get(item,0)

	func push(box: Dictionary, item: String):
		box[item] = box.get(item,0)+1

	func pop(box: Dictionary, item: String):
		box[item] -= 1
		if box[item]==0:
			box.erase(item)


func _initialize():
	wiring()
	power()
	transport()
	contention()
	splitters()
	loop()
	print("%d drive checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)


func check(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func reset():
	game = {"machines":{},"tunnels":{"doors":{}},"terrain":{"cells":{}},
		"intel":{"data":{"radio":Vector3i.ZERO}},"workshops":Stock.new()}
	drive = Drive.new(game)


func install(cell: Vector3i, kind: String, geared:=false) -> Dictionary:
	var job := {"kind":kind,"input":{},"output":{},"geared":geared,"auto":geared,"recipe":{},"capacity":20}
	game.machines[cell] = job
	game.terrain.cells[cell] = {}
	return job


func connect_line(a: Vector3i, b: Vector3i, kind:="belt"):
	var problem: String = drive.toggle(a,b,kind)
	check(problem.is_empty(),"Connect %s to %s (%s) %s" % [a,b,kind,problem])


func wiring():
	reset()
	install(A,"bin")
	install(D,"still")
	check(drive.toggle(A,A,"belt")!="","self link")
	check(drive.toggle(A,B,"belt")!="","no receiving machine")
	check(drive.toggle(A,D,"cable")!="","unknown link type")
	check(drive.toggle(A,D,"conveyor")!="","cannot route through solid rock")
	game.terrain.cells[B] = {}
	game.terrain.cells[C] = {}
	check(drive.toggle(A,D,"belt")!="","unmodified machine has no pulley")
	check(drive.toggle(D,A,"conveyor")!="","outgoing conveyors need a gear")
	game.intel.data.radio = B
	check(drive.toggle(A,D,"conveyor")!="","radio blocks passage")
	game.intel.data.radio = Vector3i.ZERO
	game.tunnels.doors[B+C] = true
	check(drive.toggle(A,D,"conveyor")!="","closed door blocks passage")
	game.tunnels.doors[B+C] = false
	connect_line(A,D,"conveyor")
	check(drive.crossing(B) and drive.crossing(C) and not drive.crossing(D),"occupied span")
	check(drive.toggle(D,A,"conveyor")!="","no duplicate reverse run")
	game.tunnels.doors[B+C] = true
	connect_line(A,D,"conveyor")
	check(drive.links.is_empty(),"can disconnect through a closed door")
	install(B,"boiler")
	game.tunnels.doors[B+C] = false
	check(drive.toggle(A,D,"conveyor")!="","intervening station")
	check(drive.toggle(A,B,"conveyor")!="","boiler cannot receive goods")
	install(A+Vector3i.LEFT,"spa")
	check(drive.toggle(A,A+Vector3i.LEFT,"conveyor")!="","spa cannot receive goods")
	install(B+Vector3i.FORWARD,"bin")
	install(A+Vector3i.DOWN,"bin")
	check(drive.toggle(A,B+Vector3i.FORWARD,"belt")!="","no diagonals")
	check(drive.toggle(A,A+Vector3i.DOWN,"belt")!="","no vertical shortcuts")
	for i in Drive.MAX_SPAN:
		game.terrain.cells[A+Vector3i.BACK*i] = {}
	install(A+Vector3i.BACK*(Drive.MAX_SPAN+1),"bin")
	check(drive.toggle(A,A+Vector3i.BACK*(Drive.MAX_SPAN+1),"belt")!="","span limit")
	install(A+Vector3i.BACK*Drive.MAX_SPAN,"bin")
	connect_line(A,A+Vector3i.BACK*Drive.MAX_SPAN)


func power():
	reset()
	var boiler := install(A,"boiler")
	var first := install(B,"press",true)
	var second := install(C,"still",true)
	var third := install(D,"bench",true)
	var bin := install(E,"bin")
	var isolated := install(A+Vector3i.BACK,"boiler")
	connect_line(B,C)
	check(not first.powered and first.supply==0 and not first.overloaded,"no power")
	connect_line(A,B)
	connect_line(C,D)
	check(third.powered and third.load==6 and third.supply==6,"maximum capacity")
	connect_line(D,E,"conveyor")
	check(boiler.overloaded and first.overloaded and second.overloaded and third.overloaded,"one extra unit trips the whole line")
	check(boiler.load==7 and not bin.powered and isolated.powered,"no power through conveyor or between islands")
	check(drive.links.all(func(link): return not link.powered),"all belts stopped")
	third.auto = false
	drive.tick(0.1)
	check(boiler.load==5 and first.powered and third.powered,"manual mode sheds load")
	third.auto = true
	connect_line(A,A+Vector3i.BACK)
	check(first.powered and boiler.supply==12 and boiler.load==7,"two boilers share load")
	connect_line(A+Vector3i.BACK,A)
	check(first.overloaded and isolated.load==0,"reverse click detaches drive belt")
	game.tunnels.doors[B+C] = true
	drive.tick(0.1)
	check(first.powered and first.load==2 and not second.powered and second.load==5,"door splits the graph")
	game.tunnels.doors[B+C] = false
	drive.tick(0.1)
	check(first.overloaded and second.supply==6,"reopened door restores overload")
	drive.discard({C:true})
	check(first.load==2 and first.powered and third.supply==0 and drive.links.size()==2,"destroyed station disconnects only affected lines")


func transport():
	reset()
	var source := install(A,"bin")
	var bench := install(D,"bench")
	install(A+Vector3i.LEFT,"boiler")
	game.terrain.cells[B] = {}
	game.terrain.cells[C] = {}
	bench.recipe = {"wood":2,"scrap":1}
	bench.capacity = 6
	source.input = {"forbidden":1,"nuts":3,"wood":10,"scrap":3}
	connect_line(A,D,"conveyor")
	drive.tick(10*T)
	check(bench.input.is_empty(),"no free unpowered transport")
	connect_line(A,A+Vector3i.LEFT)
	drive.tick(0.5*T)
	check(drive.links[0].item=="wood" and drive.links[0].phase==0.5 and source.input.wood==10,"reserve only a selected ingredient")
	var saved: Array = bytes_to_var(var_to_bytes(drive.links))
	drive = Drive.new(game)
	drive.links = saved
	game.tunnels.doors[B+C] = true
	drive.tick(5*T)
	check(bench.input.is_empty() and drive.links[0].phase==0.5 and drive.links[0].blocked,"closed door freezes transfer after reload")
	game.tunnels.doors[B+C] = false
	drive.tick(0.5*T)
	check(bench.input=={"wood":1} and source.input.wood==9,"one transfer on resume")
	drive.tick(20*T)
	check(bench.input=={"wood":4,"scrap":2},"two complete recipes without input jam")
	check(source.input=={"forbidden":1,"nuts":3,"wood":6,"scrap":1},"full receiver leaves source untouched")
	bench.input.clear()
	drive.tick(0.5*T)
	drive.discard({B:true})
	drive.tick(T)
	check(not drive.crossing(C) and drive.links.size()==1 and source.input.wood==6 and bench.input.is_empty(),"collapse mid-span retains goods")


func contention():
	reset()
	install(A,"boiler")
	var first := install(B,"still",true)
	var shared := install(C,"bin")
	var last := install(D,"mill",true)
	first.output = {"beer":1}
	last.output = {"toys":1}
	shared.capacity = 1
	connect_line(A,B)
	connect_line(B,C)
	connect_line(C,D)
	connect_line(B,C,"conveyor")
	connect_line(D,C,"conveyor")
	drive.tick(0.5*T)
	shared.input = {"bone":1}
	drive.tick(T)
	check(shared.input=={"bone":1} and first.output=={"beer":1} and last.output=={"toys":1},"a player fills the tray mid-run")
	shared.input.clear()
	drive.tick(T)
	check(shared.input.size()==1 and first.output.size()+last.output.size()==1,"two outputs contest one opening")
	reset()
	install(A,"boiler")
	var middle := install(B,"bin")
	middle.input = {"beer":1}
	var right := install(C,"bin")
	var left := install(B+Vector3i.BACK,"bin")
	connect_line(A,B)
	connect_line(B,C,"conveyor")
	connect_line(B,B+Vector3i.BACK,"conveyor")
	drive.tick(0.5*T)
	check(drive.links.filter(func(link): return link.item=="beer").size()==1,"one visible package from one item")
	middle.input.clear()
	drive.tick(T)
	check(left.input.is_empty() and right.input.is_empty(),"a player removes cargo before arrival")
	for i in 4:
		middle.input = {"beer":1}
		drive.tick(T)
	check(right.input=={"beer":2} and left.input=={"beer":2},"round-robin split")


func splitters():
	reset()
	install(A,"boiler")
	install(B,"bin")
	install(C,"bin")
	connect_line(A,B)
	connect_line(B,C)
	var receivers := []
	for source in [B,C]:
		for direction in [Vector3i.BACK,Vector3i.FORWARD]:
			var target: Vector3i = source+direction
			receivers.append(install(target,"bin"))
			connect_line(source,target,"conveyor")
	for i in 4:
		game.machines[B].input = {"beer":1}
		game.machines[C].input = {"beer":1}
		drive.tick(T)
	for station in receivers:
		check(station.input=={"beer":2},"simultaneous splitters share each source fairly")


func loop():
	reset()
	var ring := [A,B,B+Vector3i.BACK,A+Vector3i.BACK]
	for at in ring:
		install(at,"bin")
	install(A+Vector3i.LEFT,"boiler")
	connect_line(A+Vector3i.LEFT,A)
	for i in ring.size():
		connect_line(ring[i],ring[(i+1)%4])
		connect_line(ring[i],ring[(i+1)%4],"conveyor")
	game.machines[A].input = {"beer":1}
	drive.tick(T)
	check(game.machines[B].input=={"beer":1},"one hop per interval even through a loop")
	drive.tick(T*39)
	check(game.machines[A].input=={"beer":1},"cycle returns one item")
	for at in ring:
		var job: Dictionary = game.machines[at]
		check(job.supply==6 and job.load==4,"cycle counts boiler and load once")
		if at!=A:
			check(job.input.is_empty(),"cycle does not create cargo")
