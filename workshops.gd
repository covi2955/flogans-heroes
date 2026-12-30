extends RefCounted
## The host owns the input, timer and single output tray of each installed
## machine. Jobs are plain dictionaries so the existing save and ENet snapshots
## preserve even a partially finished batch when its maker leaves camp.
const STATIONS := {
	"press":{"title":"Brick press","time":12,"product":"goods","cost":"1 soil"},
	"mill":{"title":"Toy workshop","time":20,"product":"toys","cost":"1 wood"},
	"still":{"title":"Still","time":25,"product":"","cost":"1 ingredient"},
	"gunpress":{"title":"Gun press","time":18,"product":"gun","scrap":4},
	"bonepress":{"title":"Bone press","time":6,"product":"bone","cost":"1 food"},
	"chemist":{"title":"Chemist station","time":12,"product":"charge","cost":"1 alcohol + 1 bone"},
	"spa":{"title":"Spa","time":10,"product":"","cost":"Stay in the room"}
}
const BREWS := {"nuts":"nutjuice","potatoes":"moonshine","wheat":"beer","fruit":"wine","sugar":"rum"}
const FOOD := ["rations","nuts","potatoes","wheat","fruit","sugar"]
# Seconds of in-game wobble. Nut juice is a soft drink.
const DRINKS := {"bottle":26,"nutjuice":-12,"moonshine":34,"beer":12,"wine":21,"rum":45}
var game

func _init(camp):
	game = camp

func current(p) -> Dictionary:
	var cell:Vector3i = game.terrain.cell_at(p.position)
	if absf(p.position.y-cell.y*game.terrain.CELL)>0.45:
		return {}
	return game.machines.get(cell,{})

static func accepts(kind:String,item:String) -> bool:
	match kind:
		"still": return item in BREWS
		"bonepress": return item in FOOD
		"chemist": return item=="bone" or DRINKS.get(item,0)>0
	return false

func hint(p,job:Dictionary) -> String:
	var kind:String = job.kind
	if kind=="bench":
		return "Workbench   /   Choose a recipe"
	var title:String = STATIONS[kind].title
	if job.remaining>0:
		var status:String = "Soaking" if kind=="spa" else game.inventory.NAMES.get(job.get("product",""),title)
		return "%s   /   %ds remaining" % [status,ceili(job.remaining)]
	if job.get("ready","")!="":
		var button := "F   Collect" if game.inventory.free_slot(p)>=0 else "Free a hand for"
		return button+" "+game.inventory.NAMES[job.ready]
	match kind:
		"spa": return "F   Start a hot soak   /   Sober up and cool off"
		"still","bonepress":
			var options := PackedStringArray()
			for slot in 2:
				var item:String = p.state.hands[slot]
				if accepts(kind,item):
					var output:String = BREWS[item] if kind=="still" else "bone"
					options.append("%s   %s → %s" % [game.inventory.button(slot),game.inventory.NAMES[item],game.inventory.NAMES[output]])
			if not options.is_empty():
				return "     /     ".join(options)
			return "Still   /   Bring a brewing ingredient" if kind=="still" else "Bone press   /   Bring food from the mess, woods or farm"
		"chemist": return "F   Make a distraction charge   /   Hold alcohol and a bone"
		"gunpress": return "F   Make a pop gun   /   %d scrap" % STATIONS.gunpress.scrap
	return title+"   /   F   Start batch   •   "+STATIONS[kind].cost

func use(id:int,p,job:Dictionary,slot:int=-1):
	var kind:String = job.kind
	if kind=="bench":
		game.tell("Choose a recipe with its number key.","ping",id)
		return
	if job.remaining>0:
		game.tell("Already running.","error",id)
		return
	if job.get("ready","")!="":
		if slot!=-1:
			game.tell("Collect the last batch with F first.","ping",id)
		elif game.inventory.give(p,job.ready):
			game.tell("Collected "+game.inventory.NAMES[job.ready]+".","wood",id)
			job.erase("ready")
		else:
			game.tell(game.inventory.FULL,"error",id)
		return

	var spec = STATIONS[kind]
	var output:String = spec.product
	var hands:Array = p.state.hands
	match kind:
		"press":
			if p.state.dirt<1:
				game.tell("Dig up some soil for the press.","error",id)
				return
			p.state.dirt -= 1
		"mill":
			if game.stock.wood<1:
				game.tell("Need a plank for the toy.","error",id)
				return
			game.stock.wood -= 1
		"gunpress":
			if game.stock.scrap<spec.scrap:
				game.tell("A pop gun takes %d scrap." % spec.scrap,"error",id)
				return
			game.stock.scrap -= spec.scrap
		"still","bonepress":
			if slot==-1:
				for hand in 2:
					if accepts(kind,hands[hand]):
						if slot!=-1:
							game.tell("Click the hand you want to use.","ping",id)
							return
						slot = hand
			if slot not in [0,1] or not accepts(kind,hands[slot]):
				game.tell(hint(p,job),"ping",id)
				return
			var ingredient:String = game.inventory.take(p,slot)
			if kind=="still":
				output = BREWS[ingredient]
		"chemist":
			var bone := hands.find("bone")
			if bone<0 or DRINKS.get(hands[1-bone],0)<=0:
				game.tell("Hold a bone in one hand and alcohol in the other.","error",id)
				return
			game.inventory.take(p,0)
			game.inventory.take(p,1)
	job.remaining = float(spec.time)
	job.product = output
	if kind!="spa":
		game.patrol.noise(p.position,7.0)
	var label:String = game.inventory.NAMES.get(output,spec.title)
	game.tell("%s   /   %ds" % [label,spec.time],"hammer" if kind!="spa" else "ping",id)

func tick(dt:float):
	for cell in game.machines:
		var job = game.machines[cell]
		if job.remaining<=0:
			continue
		var step := minf(dt,job.remaining)
		job.remaining -= step
		if job.kind=="spa":
			for p in game.players.values():
				if p.state.capture<=0 and p.state.jail<=0 and game.terrain.cell_at(p.position)==cell and absf(p.position.y-cell.y*game.terrain.CELL)<0.45:
					p.state.drunk = maxf(0,p.state.drunk-step*5)
					if not p.state.wanted:
						p.state.heat = maxf(0,p.state.heat-step*4)
		if job.remaining>0:
			continue
		var spec = STATIONS[job.kind]
		# A running still in a pre-recipe save makes one last plain bottle.
		var output:String = job.get("product","bottle" if job.kind=="still" else spec.product)
		job.erase("product")
		if output in ["goods","toys"]:
			game.stock[output] += 2 if output=="goods" else 1
			game.tell(spec.title+" finished. Output in shared stock.","coin")
		elif output!="":
			job.ready = output
			game.tell("%s ready at the %s. F to collect." % [game.inventory.NAMES[output],spec.title.to_lower()],"coin")
