extends RefCounted
## Mounted uniforms use their rack's existing reach, damage and restock data.
const DRY_TIME := 90.0
const RANGE := 5.5
const WITH_MUSTACHE := 3.0

static func steal(game,id:int,p) -> bool:
	var rack:String = game.focus(p)
	if not rack.begins_with("rack_"):
		return false
	if game.damage.get(rack,0)>=game.world.props[rack].max:
		game.tell("The laundry rack is wrecked.","error",id)
	elif game.stock.loot_at.get(rack,0)>game.clock.elapsed:
		game.tell("The next wash is still in the tub.","error",id)
	elif game.inventory.free_slot(p)<0:
		game.tell(game.inventory.FULL,"error",id)
	elif not game.patrol.stop_theft(p,"Stealing a uniform"):
		game.inventory.give(p,"uniform")
		game.stock.loot_at[rack] = game.clock.elapsed+DRY_TIME
		game.tell("Uniform pinched! Click its hand to wear it.","wood",id)
	return true

static func wear(game,id:int,p,slot:int):
	var item:String = p.state.hands[slot]
	if p.state.get(item,false):
		game.tell("You’re already wearing one.","error",id)
	elif item=="mustache" and not p.state.get("uniform",false):
		game.tell("Put on a guard uniform first.","error",id)
	else:
		game.inventory.take(p,slot)
		p.state[item] = true
		p.state.busy = 0.25
		game.tell("P   Remove disguise   •   Dogs still know your scent.","wood",id)

static func remove(game,id:int,p):
	if not p.state.get("uniform",false):
		return
	var item := "mustache" if p.state.get("mustache",false) else "uniform"
	if game.inventory.give(p,item):
		p.state.erase(item)
		p.state.busy = 0.25
	else:
		game.tell(game.inventory.FULL,"error",id)

# Apply only to routine sightings. A witness to an actual theft, a guard in
# pursuit or a dog doesn't have to decide if the clothes look convincing.
static func blends(patrol,g,p) -> bool:
	var s = p.state
	if not s.get("uniform",false) or s.wanted or g.dog:
		return false
	var reach := WITH_MUSTACHE if s.get("mustache",false) else RANGE
	if g.pos.distance_to(p.position)>reach:
		return true
	if patrol.level(g)==patrol.Level.CASUAL:
		patrol.investigate(g,p.position)
	return false

static func rack_hint(game,rack:String) -> String:
	if not rack.begins_with("rack_") or game.damage.get(rack,0)>=game.world.props[rack].max:
		return ""
	var remaining:float = game.stock.loot_at.get(rack,0)-game.clock.elapsed
	return "Clean uniform in %ds"%ceili(remaining) if remaining>0 else "L   Steal guard uniform   •   F   Steal a plank"
