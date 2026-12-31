extends RefCounted
## Job dictionaries belong to the world. Operators and controls belong to this
## session and are never restored from a save.
const Catalog = preload("res://economy.gd")
const STATIONS := {
	"bench":{"title":"Workbench","time":5},
	"press":{"title":"Brick press","time":12},
	"mill":{"title":"Toy workshop","time":20},
	"still":{"title":"Still","time":25},
	"gunpress":{"title":"Gun press","time":18,"scrap":4},
	"bonepress":{"title":"Bone press","time":6},
	"musicbench":{"title":"Instrument workshop","time":12},
	"chemist":{"title":"Chemist station","time":12},
	"spa":{"title":"Spa","time":10},
	"bin":{"title":"Storage bin"},
	"boiler":{"title":"Steam boiler"}
}
const BREWS := {"nuts":"nutjuice","potatoes":"moonshine","wheat":"beer","fruit":"wine","sugar":"rum"}
const FOOD := ["rations","nuts","potatoes","wheat","fruit","sugar"]
const DRINKS := {"bottle":26,"nutjuice":-12,"moonshine":34,"beer":12,"wine":21,"rum":45}
const BULK := {"wood":"Wood","scrap":"Scrap","dirt":"Soil","goods":"Brick","toys":"Toy"}
const BIN_SIZE := 48
const INPUT_SIZE := 24
const OUTPUT_SIZE := 12
const GEAR_COST := 2
var game
var recipes := {}
var workers := {}

func _init(camp):
	game = camp
	# Recipe identifiers distinguish several possible inputs for the same product.
	for item in Catalog.GOODS:
		var spec:Dictionary = Catalog.GOODS[item]
		if not spec.has("scrap"):
			continue
		var cost := {"scrap":spec.scrap}
		if spec.wood>0:
			cost.wood = spec.wood
		if spec.has("components"):
			cost.component = spec.components
		_add("bench",item,cost,item)
	_add("bench","greatcoat",{"uniform":1,"scrap":2},"greatcoat")
	_add("bench","mustache",{"wood":1},"mustache")
	_add("bench","periscope",{"wood":1,"scrap":2},"periscope")
	_add("bench","dummy",{"wood":2,"scrap":1},"dummy")
	_add("press","goods",{"dirt":1},"goods",2)
	_add("mill","toys",{"wood":1},"toys")
	_add("gunpress","gun",{"scrap":STATIONS.gunpress.scrap},"gun")
	for instrument in Catalog.INSTRUMENTS:
		_add("musicbench",instrument,Catalog.INSTRUMENTS[instrument].cost,instrument)
	for ingredient in BREWS:
		_add("still",ingredient,{ingredient:1},BREWS[ingredient])
	for food in FOOD:
		_add("bonepress",food,{food:1},"bone")
	# The old charge is the throwable clock. Keep its item and recipe IDs
	# so stocked bins, geared stations and paid batches still work on load.
	_add("chemist","demolition",{"charge":1,"scrap":2},"demolition")
	for drink in DRINKS:
		if DRINKS[drink]>0:
			_add("chemist",drink,{drink:1,"bone":1},"charge")

func _add(kind:String,key:String,cost:Dictionary,product:String,amount:=1):
	if not recipes.has(kind):
		recipes[kind] = {}
	recipes[kind][key] = {"cost":cost,"product":product,"amount":amount}

func title(item:String) -> String:
	return BULK.get(item,game.inventory.NAMES.get(item,item.capitalize()))

static func count(box:Dictionary) -> int:
	var total := 0
	for value in box.values():
		total += value
	return total

static func push(box:Dictionary,item:String,amount:=1):
	box[item] = box.get(item,0)+amount

static func pop(box:Dictionary,item:String,amount:=1) -> bool:
	if amount<1 or box.get(item,0)<amount:
		return false
	box[item] -= amount
	if box[item]==0:
		box.erase(item)
	return true

func normalize(job:Dictionary):
	if job.has("input"):
		return
	job.input = {}
	job.output = {}
	job.geared = job.kind in ["bin","boiler"]
	job.auto = false
	job.running = false
	job.worker = ""
	var options:Dictionary = recipes.get(job.kind,{})
	job.recipe = options.keys()[0] if options.size()==1 else ""
	# Earlier saves had one output on the tray or a paid, timed job. Do not
	# spend those materials again. Resume the paid batch with manual work.
	if job.get("ready","")!="":
		push(job.output,job.ready)
	job.erase("ready")
	if job.remaining>0 and job.kind in recipes:
		if job.get("product","")=="":
			job.product = {"still":"bottle","press":"goods","mill":"toys"}.get(job.kind,"")
		job.amount = 2 if job.kind=="press" else 1
		for key in options:
			if options[key].product==job.product:
				job.recipe = key
				break

func restore():
	workers.clear()
	for job in game.machines.values():
		normalize(job)
		job.worker = ""
		job.running = false

func current(p) -> Dictionary:
	var cell:Vector3i = game.terrain.cell_at(p.position)
	if absf(p.position.y-cell.y*game.terrain.CELL)>0.45:
		return {}
	var job:Dictionary = game.machines.get(cell,{})
	if not job.is_empty():
		normalize(job)
	return job

func selected(job:Dictionary) -> Dictionary:
	return recipes.get(job.kind,{}).get(job.get("recipe",""),{})

func accepts(kind:String,item:String) -> bool:
	if kind=="bin":
		return item in BULK or item in game.inventory.NAMES
	for option in recipes.get(kind,{}).values():
		if item in option.cost:
			return true
	return false

func can_load(job:Dictionary,item:String) -> bool:
	return accepts(job.kind,item) and count(job.input)<(BIN_SIZE if job.kind=="bin" else INPUT_SIZE)

func input_target(job:Dictionary,item:String) -> int:
	return selected(job).get("cost",{}).get(item,0)

func hint(_p,job:Dictionary) -> String:
	if job.kind=="spa":
		return "Soaking   /   %ds remaining" % ceili(job.remaining) if job.remaining>0 else "F   Start a hot soak   /   Sober up and cool off"
	var label:String = "F   "+STATIONS[job.kind].title
	if job.get("overloaded",false):
		return label+"   /   OVERLOAD   %d of %d power" % [job.load,job.supply]
	if job.kind=="bin":
		return label+"   /   %d of %d stored"%[count(job.input),BIN_SIZE]
	if job.kind=="boiler" or job.auto:
		label += "   /   %d of %d power" % [job.get("load",0),job.get("supply",0)]
	if job.remaining>0:
		label += "   /   %s   %ds" % [title(job.product) if job.running else "Paused",ceili(job.remaining)]
	elif not job.output.is_empty():
		label += "   /   %d ready"%count(job.output)
	return label

func _put(id:int,p,job:Dictionary,slot:int):
	var item:String = p.state.hands[slot]
	if not accepts(job.kind,item):
		game.tell("That hand has no matching ingredient.","error",id)
	elif not can_load(job,item):
		game.tell("No room in the input box.","error",id)
	else:
		push(job.input,game.inventory.take(p,slot))

func _load(id:int,p,job:Dictionary,item:String):
	if item not in BULK or not can_load(job,item):
		game.tell("No space for that material.","error",id)
		return
	var source:Dictionary = p.state if item=="dirt" else game.stock
	if source[item]<1:
		game.tell("No "+title(item).to_lower()+" available.","error",id)
		return
	source[item] -= 1
	push(job.input,item)

func _take(id:int,p,box:Dictionary,item:String):
	if box.get(item,0)<1:
		return
	if item=="dirt":
		if p.state.dirt>=8:
			game.tell("Your soil pockets are full.","error",id)
			return
		p.state.dirt += 1
	elif item in BULK:
		game.stock[item] += 1
	elif not game.inventory.give(p,item):
		game.tell(game.inventory.FULL if game.inventory.free_slot(p)<0 else "Only one packet per courier.","error",id)
		return
	pop(box,item)

func blocked(job:Dictionary) -> String:
	if job.auto and not job.get("powered",false):
		return "Line overloaded" if job.get("overloaded",false) else "Connect a boiler"
	if job.remaining>0:
		return ""
	var option := selected(job)
	if option.is_empty():
		return "Select a recipe"
	if option.product=="pick" and not game.stock.pick_ready:
		return "Make a shovel first"
	if count(job.output)+option.amount>OUTPUT_SIZE:
		return "Empty the output box"
	for item in option.cost:
		if job.input.get(item,0)<option.cost[item]:
			return "Load "+title(item).to_lower()
	return ""

func _begin(job:Dictionary):
	var spec := selected(job)
	for item in spec.cost:
		pop(job.input,item,spec.cost[item])
	job.remaining = float(STATIONS[job.kind].time)
	job.product = spec.product
	job.amount = spec.amount

func stop(id:int):
	if not workers.has(id):
		return
	var job:Dictionary = game.machines.get(workers[id],{})
	workers.erase(id)
	if not job.is_empty():
		job.worker = ""
		job.running = false

func _work(id:int,p,job:Dictionary,cell:Vector3i):
	if job.auto or workers.has(id):
		return
	if job.worker!="":
		game.tell(job.worker+" is already working.","ping",id)
		return
	var issue := blocked(job)
	if issue!="":
		game.tell(issue,"error",id)
		return
	workers[id] = cell
	job.worker = p.state.name
	job.running = true
	if job.remaining<=0:
		_begin(job)
	game.patrol.noise(p.position,7.0)

func _mode(job:Dictionary,cell:Vector3i):
	if not job.geared:
		return
	for id in workers.keys():
		if workers[id]==cell:
			stop(id)
	job.auto = not job.auto
	job.running = false
	game.drive.refresh()

func _upgrade(id:int,p,job:Dictionary,cell:Vector3i):
	if "wrench" not in p.state.hands or job.kind not in recipes or job.geared:
		return
	if game.stock.scrap<GEAR_COST:
		game.tell("An automation gear needs %d scrap."%GEAR_COST,"error",id)
		return
	game.stock.scrap -= GEAR_COST
	job.geared = true
	_mode(job,cell)
	game.tell("Gear installed. Use the wrench to link a boiler.","hammer",id)

func wrench(id:int,p):
	var s = p.state
	var job := current(p)
	if "wrench" not in s.hands or job.is_empty() or job.kind=="spa":
		game.tell("Stand at a machine, boiler or bin.","error",id)
		return
	var cell:Vector3i = game.terrain.cell_at(p.position)
	var kind:String = s.get("wire_kind","belt")
	if not s.has("wiring"):
		if not game.drive.has_gear(job):
			_upgrade(id,p,job,cell)
		elif kind=="conveyor" and job.kind=="boiler":
			game.tell("A boiler produces power. Use a drive belt.","error",id)
		else:
			s.wiring = cell
			game.tell("Source chosen. Use the wrench at the other end.","ping",id)
		return
	var source:Vector3i = s.wiring
	if source==cell or not game.machines.has(source):
		s.erase("wiring")
		game.tell("Connection cancelled.","ping",id)
		return
	var size:int = game.drive.links.size()
	var issue:String = game.drive.toggle(source,cell,kind)
	if issue!="":
		game.tell(issue,"error",id)
		return
	s.erase("wiring")
	var send:Dictionary = game.machines[source]
	if send.overloaded or job.overloaded:
		var line:Dictionary = send if send.overloaded else job
		game.tell("Overload! Need %d more power. Add a boiler or switch to manual." % (line.load-line.supply),"error",id)
	elif game.drive.links.size()<size:
		game.tell("Line removed.","hammer",id)
	elif not send.powered:
		game.tell("Line connected. Run a drive belt from a boiler to power it.","hammer",id)
	else:
		game.tell("Line connected.","hammer",id)

func command(id:int,p,key:String):
	var s = p.state
	if key=="wire_kind" or key=="wire_cancel":
		s.erase("wiring")
		if key=="wire_kind" and "wrench" in s.hands:
			s.wire_kind = "conveyor" if s.get("wire_kind","belt")=="belt" else "belt"
		return
	var job := current(p)
	if job.is_empty() or job.kind=="spa":
		return
	var cell:Vector3i = game.terrain.cell_at(p.position)
	if key in ["put_left","put_right"]:
		_put(id,p,job,0 if key=="put_left" else 1)
	elif key.begins_with("load_"):
		_load(id,p,job,key.trim_prefix("load_"))
	elif key.begins_with("in_"):
		_take(id,p,job.input,key.trim_prefix("in_"))
	elif key.begins_with("out_"):
		_take(id,p,job.output,key.trim_prefix("out_"))
	elif job.kind in recipes:
		if key.begins_with("recipe_"):
			var recipe := key.trim_prefix("recipe_")
			if job.remaining>0:
				game.tell("Finish the current batch before changing recipes.","error",id)
			elif recipe in recipes[job.kind]:
				job.recipe = recipe
		elif key=="work_start":
			_work(id,p,job,cell)
		elif key=="upgrade":
			_upgrade(id,p,job,cell)
		elif key=="mode":
			_mode(job,cell)

static func handles(key:String) -> bool:
	return key in ["work_start","mode","upgrade","wire_kind","wire_cancel","put_left","put_right"] or key.begins_with("recipe_") or key.begins_with("in_") or key.begins_with("out_") or key.begins_with("load_")

func use(id:int,p,job:Dictionary,slot:int=-1):
	if job.kind=="spa":
		if job.remaining<=0:
			job.remaining = float(STATIONS.spa.time)
			job.running = true
			game.tell("Hot soak started.","ping",id)
	elif slot>=0:
		_put(id,p,job,slot)

func _spa(cell:Vector3i,job:Dictionary,dt:float):
	var step := minf(dt,job.remaining)
	job.remaining -= step
	job.running = job.remaining>0
	for p in game.players.values():
		if p.state.capture<=0 and p.state.jail<=0 and game.terrain.cell_at(p.position)==cell and absf(p.position.y-cell.y*game.terrain.CELL)<0.45:
			p.state.drunk = maxf(0,p.state.drunk-step*5)
			if not p.state.wanted:
				p.state.heat = maxf(0,p.state.heat-step*4)

func _finish(job:Dictionary):
	push(job.output,job.product,job.amount)
	if job.product=="shovel":
		game.stock.pick_ready = true
	job.running = false
	job.remaining = 0.0
	if not job.auto:
		game.tell("%s ready in the output box." % title(job.product),"coin")
	job.erase("product")
	job.erase("amount")

func tick(dt:float):
	for id in workers.keys():
		var p = game.players.get(id)
		if p==null or p.state.capture>0 or p.state.jail>0 or p.ladder.active() or p.state.task!="" or p.axis.length_squared()>0.01 or game.terrain.cell_at(p.position)!=workers[id] or current(p).is_empty():
			stop(id)
	for cell in game.machines:
		var job:Dictionary = game.machines[cell]
		normalize(job)
		if job.kind=="spa":
			if job.remaining>0:
				_spa(cell,job,dt)
			continue
		if job.kind not in recipes:
			continue
		if not job.auto and job.worker=="":
			continue
		job.running = blocked(job)==""
		if not job.running:
			continue
		if job.remaining<=0:
			_begin(job)
			game.patrol.noise(Vector3(cell)*game.terrain.CELL,7.0)
		job.remaining -= dt
		if job.remaining<=0.00001:
			_finish(job)
			if job.worker!="":
				stop(workers.find_key(cell))
