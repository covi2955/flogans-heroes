extends RefCounted
## The host owns each hold. Only the start and release are player commands.
const TOOLS := ["spoon","shovel","pick"]
const STATS := {"spoon":{"seconds":4.0}, "shovel":{"seconds":1.4}, "pick":{"seconds":0.55}}
var game

func _init(camp):
	game = camp

func _problem(p,here:Vector3i,target:Vector3i,above:bool) -> String:
	var terrain = game.terrain
	var intel = game.intel.data
	var upward := not above and target.y>here.y
	var open_top := above or target.y==0
	if (open_top and here==intel.antenna) or ((upward or above) and here==intel.radio) or (not above and target.y<here.y and target==intel.radio):
		return "Radio equipment blocks this shaft."
	if open_top and not game.can_open(here):
		return "Obstruction above. Try the middle of a clear floor."
	if not terrain.can_dig(here) or (not open_top and not terrain.can_dig(target)) or (not above and not terrain.cells.has(here)):
		return "No firm footing here."
	if (upward and terrain.cells[here].open) or (not upward and terrain.cells.has(target) and (target.y==here.y and not above or terrain.cells[target].open)):
		return "Already dug. Look at a wall, floor or ceiling."
	if p.state.dirt>=8:
		return "Pockets full. G to scatter soil outside or feed a press."
	return ""

func start(id:int,p,slot:int):
	var here:Vector3i = game.terrain.cell_at(p.position)
	var target:Vector3i = game.dig_target(p)
	var above:bool = p.position.y > -0.65
	var error := _problem(p,here,target,above)
	if error!="":
		game.tell(error,"error",id)
		return
	p.state.excavation = {"slot":slot,"tool":p.state.hands[slot],"here":here,"target":target,"above":above,"elapsed":0.0}

func tick(p,dt:float):
	var s = p.state
	var dig = s.excavation
	if dig.is_empty():
		return
	if s.hands[dig.slot]!=dig.tool or s.capture>0 or s.jail>0 or p.ladder.active() or (p.position.y > -0.65)!=dig.above or game.terrain.cell_at(p.position)!=dig.here or game.dig_target(p)!=dig.target:
		s.excavation = {}
		return
	var stats = STATS[dig.tool]
	dig.elapsed += dt
	if dig.elapsed+0.00001<stats.seconds:
		return
	s.excavation = {}
	# A teammate can open the same voxel or install equipment mid-hold.
	var id:int = game.players.find_key(p)
	var error := _problem(p,dig.here,dig.target,dig.above)
	if error!="":
		game.tell(error,"error",id)
		return
	if dig.target.y>dig.here.y:
		if dig.target.y<0:
			game.terrain.dig(dig.target,false)
		game.terrain.dig(dig.here,true)
	else:
		game.terrain.dig(dig.target,dig.above or dig.target.y<dig.here.y)
	s.dirt += 1
	game.stock.dug += 1
	game.dirty = true
	if dig.above or dig.target.y != dig.here.y:
		game.tell("Ladder ready   /   Safe from cave-ins","dig",id)
	else:
		game.tell("Fresh excavation   /   T to shore with one plank","dig",id)
