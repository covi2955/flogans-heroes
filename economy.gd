extends RefCounted
## A recipe's available stations, prices and keys drive both UI and host checks.
const BENCH_WOOD := 3
const SCRAP_PER_BIN := 3
const BONE_CHANCE := 0.5
# Seconds before a particular source can be searched again.
const SOURCES := {
	"rations":45.0,"ammo":75.0,"scrap":50.0,"sugar":100.0,
	"nuts":45.0,"potatoes":45.0,"wheat":45.0,"fruit":45.0,"scavenge":40.0
}
const PRICES := {
	"rations":10,"ammo":20,"gun":55,"sugar":35,
	"nutjuice":8,"beer":14,"wine":20,"moonshine":26,"rum":80
}
const GOODS := {
	"press":{"key":1,"title":"Brick press kit","cash":20,"wood":2,"scrap":2},
	"still":{"key":2,"title":"Still kit","cash":26,"wood":3,"scrap":3},
	"mill":{"key":3,"title":"Toy workshop kit","cash":32,"wood":4,"scrap":4},
	"shovel":{"key":4,"title":"Shovel","cash":18,"wood":1,"scrap":2},
	"bottle":{"key":5,"title":"Bottle","cash":3},
	"component":{"key":6,"title":"Component","cash":40},
	"gunpress":{"key":5,"title":"Gun press kit","wood":0,"scrap":8},
	"spa":{"key":6,"title":"Spa kit","wood":4,"scrap":1},
	"bonepress":{"key":7,"title":"Bone press kit","wood":2,"scrap":2},
	"pick":{"key":8,"title":"Pick","cash":40,"wood":2,"scrap":4},
	"chemist":{"key":9,"title":"Chemist kit","wood":2,"scrap":2,"components":1},
	"wood":{"key":"F","title":"5 planks","cash":6}
}

var game
var forage := RandomNumberGenerator.new()

func _init(camp):
	game = camp

func cargo_title(item:String) -> String:
	if item=="scrap":
		return "Scrap metal"
	if item=="scavenge":
		return "Bone search"
	return game.inventory.NAMES.get(item,"")

func source_hint(source:String,p) -> String:
	var item:String = game.world.props[source].kind
	var left:float = game.stock.loot_at.get(source,0.0)-game.clock.elapsed
	if left>0:
		return "%s   /   Restocks in %ds" % [cargo_title(item),ceili(left)]
	if item=="scrap":
		return "F   Salvage %d scrap metal   /   For the workbench" % SCRAP_PER_BIN
	if item=="ammo" and not game.world.in_bunker(p.position):
		return "Step inside the bunker to steal ammo"
	if item=="sugar" and not game.office_restricted(p.position):
		return "Get inside the commandant’s back office"
	if game.inventory.free_slot(p)<0:
		return game.inventory.FULL
	if item=="scavenge":
		return "F   Search for a bone   /   %d%% chance" % int(100*BONE_CHANCE)
	if item in PRICES:
		return "F   Steal %s   /   Worth $%d at the general store" % [cargo_title(item).to_lower(),PRICES[item]]
	return "F   Gather %s   /   Still or bone press" % cargo_title(item).to_lower()

func take(id:int,p,source:String):
	var item:String = game.world.props[source].kind
	var stock = game.stock
	if stock.loot_at.get(source,0.0)>game.clock.elapsed or (item!="scrap" and game.inventory.free_slot(p)<0) \
			or (item=="ammo" and not game.world.in_bunker(p.position)) or (item=="sugar" and not game.office_restricted(p.position)):
		game.tell(source_hint(source,p),"error",id)
		return
	if item=="sugar":
		if game.intel.witnessed_theft(p):
			return
	elif item in ["ammo","rations","scrap"] and game.patrol.stop_theft(p):
		return
	stock.loot_at[source] = game.clock.elapsed+SOURCES[item]
	if item=="scrap":
		stock.scrap += SCRAP_PER_BIN
		game.tell("Salvaged %d scrap metal for the camp." % SCRAP_PER_BIN,"wood")
		return
	if item=="scavenge":
		if forage.randf()>=BONE_CHANCE:
			game.tell("Nothing but crumbs. Try another spot.","ping",id)
			return
		item = "bone"
	game.inventory.give(p,item)
	var advice := "   /   $%d at the west store" % PRICES[item] if item in PRICES else ""
	game.tell(cargo_title(item)+" secured"+advice,"wood",id)

func shop_hint(p) -> String:
	var options := PackedStringArray()
	for slot in 2:
		var item:String = p.state.hands[slot]
		if item in PRICES:
			options.append("%s   Sell %s   +$%d" % [game.inventory.button(slot),cargo_title(item).to_lower(),PRICES[item]])
	if not options.is_empty():
		return "    /    ".join(options)
	return "F   Buy five planks   /   $%d" % GOODS.wood.cash

func sell(id:int,p,slot:int):
	var item:String = p.state.hands[slot]
	if item not in PRICES or game.focus(p)!="shop":
		game.tell("Sell stolen goods at the west store.","ping",id)
		return
	var price:int = PRICES[item]
	game.inventory.take(p,slot)
	game.stock.cash += price
	game.stock.sales += price
	game.tell("%s sold %s   /   +$%d" % [p.state.name,cargo_title(item).to_lower(),price],"coin")

func at_bench(p) -> bool:
	return game.workshops.current(p).get("kind","")=="bench"

func station(p,focus:String) -> String:
	if focus=="shop":
		return "shop"
	return "bench" if at_bench(p) else ""

static func offered(item:String,shop:bool) -> bool:
	return GOODS.has(item) and GOODS[item].has("cash" if shop else "scrap")

static func shortcut(source:String,number:int) -> String:
	if source!="":
		for item in GOODS:
			if offered(item,source=="shop") and str(GOODS[item].key)==str(number):
				return source+"_"+item
	return ""

static func material_cost(spec:Dictionary) -> String:
	var parts := PackedStringArray()
	if spec.wood:
		parts.append("%d wood"%spec.wood)
	parts.append("%d scrap"%spec.scrap)
	if spec.has("components"):
		parts.append("%d component"%spec.components)
	return " + ".join(parts)

func blocked(p,item:String) -> String:
	var parts:int = GOODS[item].get("components",0)
	if p.state.hands.count("component")<parts:
		return "Need a component"
	if item!="wood" and parts==0 and game.inventory.free_slot(p)<0:
		return "Hands full"
	if item=="pick" and not game.stock.pick_ready:
		return "Shovel first"
	return ""

func affordable(item:String,shop:bool) -> bool:
	var cost = GOODS[item]
	return game.stock.cash>=cost.cash if shop else game.stock.wood>=cost.wood and game.stock.scrap>=cost.scrap

func order(id:int,p,source:String,item:String):
	# A queued order cannot change from crafting to a purchase en route.
	if source=="" or source!=station(p,game.focus(p)):
		return
	var shop := source=="shop"
	if not offered(item,shop):
		return
	var cost = GOODS[item]
	var problem := blocked(p,item)
	if problem!="":
		game.tell("%s   /   %s" % [cost.title,problem],"error",id)
		return
	if not affordable(item,shop):
		game.tell("Need $%d." % cost.cash if shop else "Need "+material_cost(cost)+".","error",id)
		return
	var stock = game.stock
	if shop:
		stock.cash -= cost.cash
	else:
		stock.wood -= cost.wood
		stock.scrap -= cost.scrap
		for i in cost.get("components",0):
			game.inventory.take(p,p.state.hands.find("component"))
	var sound := "coin" if shop else "hammer"
	if item=="wood":
		stock.wood += 5
		game.tell(cost.title+" added to shared stock.",sound)
		return
	var slot:int = game.inventory.free_slot(p)
	game.inventory.give(p,item,slot)
	if item=="shovel":
		stock.pick_ready = true
	var hint:String = "Use "+game.inventory.button(slot)
	if item in game.RECIPES:
		hint += " in a braced room under camp"
	if item=="component":
		hint = "Bring 2 for a radio or 1 for a chemist kit"
	game.tell(cost.title+" ready. "+hint+".",sound,id)

func assemble(id:int,p,kind:String,slot:int=-1):
	var cell:Vector3i = game.terrain.cell_at(p.position)
	if not game.inside(game.center(cell)) or not game.room_free(p,cell):
		game.tell("Use an empty, braced room under camp without a ladder.","error",id)
		return
	if kind=="bench":
		if game.stock.wood<BENCH_WOOD:
			game.tell("Workbenches need %d wood." % BENCH_WOOD,"error",id)
			return
		game.stock.wood -= BENCH_WOOD
		game.tell("Workbench ready. Use the number keys to craft.","hammer")
	else:
		if slot not in [0,1] or p.state.hands[slot]!=kind:
			game.tell("Make a %s at a workbench or buy one in town." % cargo_title(kind).to_lower(),"error",id)
			return
		game.inventory.take(p,slot)
		game.tell("Spa ready. F starts a hot soak." if kind=="spa" else game.RECIPES[kind].title+" assembled. F starts a batch.","hammer")
	game.machines[cell] = {"kind":kind,"remaining":0.0}
