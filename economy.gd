extends RefCounted
## Prices, recipes and hand requirements are shared by the prompts and host rules.
## A sale or assembled kit always consumes the particular courier’s held item.
const BENCH_WOOD := 3
const SCRAP_PER_BIN := 3
const SOURCES := {
	"rations":{"name":"Ration pack","price":10,"refill":45.0},
	"ammo":{"name":"Ammo box","price":20,"refill":75.0},
	"scrap":{"name":"Scrap metal","price":0,"refill":50.0}
}
const GOODS := {
	"press":{"key":1,"title":"Brick press kit","cash":20,"wood":2,"scrap":2},
	"still":{"key":2,"title":"Potato still kit","cash":26,"wood":3,"scrap":3},
	"mill":{"key":3,"title":"Toy workshop kit","cash":32,"wood":4,"scrap":4},
	"shovel":{"key":4,"title":"Shovel","cash":18,"wood":1,"scrap":2},
	"pick":{"key":8,"title":"Pick","cash":40,"wood":2,"scrap":4},
	"bottle":{"key":5,"title":"Bottle","cash":3},
	"wood":{"key":"F","title":"5 planks","cash":6}
}

var game

func _init(camp):
	game = camp

func cargo_title(item:String) -> String:
	if item in SOURCES:
		return SOURCES[item].name
	return GOODS[item].title if item in GOODS else ""

func source_hint(item:String,p) -> String:
	var left:float = game.stock.loot_at[item]-game.clock.elapsed
	if left>0:
		return "%s   /   Restocks in %ds" % [cargo_title(item),ceili(left)]
	if item=="scrap":
		return "F   Salvage %d scrap metal   /   For the workbench" % SCRAP_PER_BIN
	if item=="ammo" and not game.world.in_bunker(p.position):
		return "Step inside the bunker to steal ammo"
	if game.inventory.free_slot(p)<0:
		return game.inventory.FULL
	return "F   Steal %s   /   Worth $%d at the general store" % [cargo_title(item).to_lower(),SOURCES[item].price]

func take(id:int,p,item:String):
	var stock = game.stock
	if stock.loot_at[item]>game.clock.elapsed or (item=="ammo" and not game.world.in_bunker(p.position)) or (item!="scrap" and game.inventory.free_slot(p)<0):
		game.tell(source_hint(item,p),"error",id)
		return
	if game.patrol.stop_theft(p):
		return
	stock.loot_at[item] = game.clock.elapsed+SOURCES[item].refill
	if item=="scrap":
		stock.scrap += SCRAP_PER_BIN
		game.tell("Salvaged %d scrap metal for the camp." % SCRAP_PER_BIN,"wood")
	else:
		game.inventory.give(p,item)
		game.tell(cargo_title(item)+" secured. Sell it at the west store in the village.","wood",id)

func shop_hint(p) -> String:
	var options := PackedStringArray()
	for slot in 2:
		var item:String = p.state.hands[slot]
		if item in SOURCES:
			options.append("%s   Sell %s   +$%d" % [game.inventory.button(slot),cargo_title(item).to_lower(),SOURCES[item].price])
	if not options.is_empty():
		return "    /    ".join(options)
	return "F   Buy five planks   /   $%d" % GOODS.wood.cash

func sell(id:int,p,slot:int):
	var item:String = p.state.hands[slot]
	if item not in SOURCES or game.focus(p)!="shop":
		game.tell("Sell stolen goods at the west store.","ping",id)
		return
	var price:int = SOURCES[item].price
	game.inventory.take(p,slot)
	game.stock.cash += price
	game.stock.sales += price
	game.tell("%s sold a %s   /   +$%d" % [p.state.name,cargo_title(item).to_lower(),price],"coin")

func at_bench(p) -> bool:
	var here:Vector3i = game.terrain.cell_at(p.position)
	return absf(p.position.y-here.y*3)<0.45 and game.machines.get(here,{}).get("kind","")=="bench"

func station(p,focus:String) -> String:
	if focus=="shop":
		return "shop"
	return "bench" if at_bench(p) else ""

func blocked(p,item:String) -> String:
	if item!="wood" and game.inventory.free_slot(p)<0:
		return "Hands full"
	if item=="pick" and not game.stock.pick_ready:
		return "Shovel first"
	return ""

func affordable(item:String,shop:bool) -> bool:
	var cost = GOODS[item]
	return game.stock.cash>=cost.cash if shop else game.stock.wood>=cost.wood and game.stock.scrap>=cost.scrap

func order(id:int,p,source:String,item:String):
	# Validate the station again after the network round trip. Moving past a
	# counter must never switch a request from crafting to spending money.
	if source=="" or source!=station(p,game.focus(p)) or not GOODS.has(item):
		return
	var shop := source=="shop"
	var cost = GOODS[item]
	if not shop and not cost.has("scrap"):
		return
	var problem := blocked(p,item)
	if problem!="":
		game.tell("%s   /   %s" % [cost.title,problem],"error",id)
		return
	if not affordable(item,shop):
		game.tell("Need $%d." % cost.cash if shop else "Need %d wood and %d scrap." % [cost.wood,cost.scrap],"error",id)
		return
	var stock = game.stock
	if shop:
		stock.cash -= cost.cash
	else:
		stock.wood -= cost.wood
		stock.scrap -= cost.scrap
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
		game.tell(game.RECIPES[kind].title+" assembled. F starts a batch.","hammer")
	game.machines[cell] = {"kind":kind,"remaining":0.0}
