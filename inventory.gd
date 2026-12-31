extends RefCounted
## Hands are the only inventory of individual items. Their order is part of the
## wire format. Empty strings mean an empty hand, never an implicit tool.
const Gear = preload("res://gear.gd")
const NAMES := {
	"uniform":"Guard uniform", "mustache":"Fake mustache", "greatcoat":"General’s coat",
	"periscope":"Flower scope", "dummy":"Roll-call dummy",
	"wrench":"Wrench", "boiler":"Boiler kit",
	"musicbench":"Music bench kit", "harmonica":"Harmonica", "guitar":"Guitar",
	"violin":"Violin", "accordion":"Accordion", "snare":"Snare drum",
	"spoon":"Spoon", "shovel":"Shovel", "pick":"Pick", "bone":"Bone", "bottle":"Bottle",
	"file":"Office packet", "dossier":"Large packet", "rations":"Ration pack", "ammo":"Ammo box",
	"press":"Brick press kit", "still":"Still kit", "mill":"Toy workshop kit",
	"gunpress":"Gun press kit", "bonepress":"Bone press kit", "chemist":"Chemist kit", "spa":"Spa kit",
	"gun":"Pop gun", "charge":"Alarm clock", "demolition":"Demo bomb", "component":"Component", "sugar":"Raw sugar",
	"nuts":"Forest nuts", "potatoes":"Potatoes", "wheat":"Wheat", "fruit":"Fruit",
	"nutjuice":"Nut juice", "moonshine":"Moonshine", "beer":"Prison beer", "wine":"Prison wine", "rum":"Rum"
}
const RISK := {
	"uniform":45, "mustache":0, "greatcoat":55, "periscope":15, "dummy":45,
	"wrench":30, "boiler":80,
	"musicbench":50, "harmonica":0, "guitar":0, "violin":0, "accordion":0, "snare":0,
	"spoon":0, "shovel":35, "pick":75, "bone":0, "bottle":15,
	"file":15, "dossier":40, "rations":5, "ammo":50, "press":45, "still":60, "mill":85,
	"gunpress":90, "bonepress":55, "chemist":70, "spa":80, "gun":95, "charge":85, "demolition":95,
	"component":30, "sugar":20, "nuts":0, "potatoes":0, "wheat":0, "fruit":0,
	"nutjuice":0, "moonshine":20, "beer":10, "wine":15, "rum":25
}
const PACKETS := ["file","dossier"]
const FULL := "Both hands full. Q drops left, E drops right."
const REACH := 2.85
var game
var drops := {}
var _next := 1
var _models := {}

func _init(camp):
	game = camp

static func risk(item:String) -> int:
	return RISK.get(item,0)

static func button(slot:int) -> String:
	return "LMB" if slot==0 else "RMB"

static func packet(p) -> String:
	for item in p.state.hands:
		if item in PACKETS:
			return item
	return ""

static func free_slot(p) -> int:
	return p.state.hands.find("")

static func give(p,item:String,slot:int=-1) -> bool:
	if slot==-1:
		slot = free_slot(p)
	if slot not in [0,1] or p.state.hands[slot]!="" or not NAMES.has(item):
		return false
	if item in PACKETS and packet(p)!="":
		return false
	p.state.hands[slot] = item
	return true

static func take(p,slot:int) -> String:
	var item:String = p.state.hands[slot]
	p.state.hands[slot] = ""
	if item=="wrench":
		p.state.erase("wiring")
	if p.state.excavation.get("slot",-1)==slot:
		p.state.excavation = {}
	if p.state.get("play_slot",-1)==slot:
		p.state.play_slot = -1
	return item

func draw(id:int,p,item:String):
	var key := "bones" if item=="bone" else "booze"
	if game.stock[key]<=0:
		game.tell("Find a bone in the mess hall." if item=="bone" else "Buy a drink or run a still.","error",id)
	elif not give(p,item):
		game.tell(FULL,"error",id)
	else:
		game.stock[key] -= 1

func restore(p,record:Dictionary):
	var s = p.state
	s.merge(record.s,true)
	s.fence = {}
	s.excavation = {}
	s.play_slot = -1
	# Legacy camps could hold a packet AND cargo on top of a shared tool.
	# Keep the two valuables on the courier and set overflow at their feet.
	if not record.s.has("hands"):
		s.hands = ["",""]
		if s.jail<=0 and s.capture<=0:
			for item in [s.get("packet",""),s.get("cargo",""),s.get("tool",game.stock.start_tool)]:
				if item in NAMES and not give(p,item):
					_place(item,record.pos,0.0)
	for field in ["hand","tool","packet","cargo","dig"]:
		s.erase(field)

func _place(item:String,pos:Vector3,yaw:float) -> int:
	drops[_next] = {"item":item,"pos":pos,"yaw":yaw}
	_next += 1
	game.dirty = true
	return _next-1

func drop_model(key:int):
	return _models.get(key)

func sync(data:Dictionary):
	drops = data
	_next = 1
	for key in drops:
		_next = maxi(_next,key+1)

func discard(removed:Dictionary):
	for key in drops.keys():
		var pos:Vector3 = drops[key].pos
		if pos.y < -0.5 and removed.has(game.terrain.cell_at(pos)):
			drops.erase(key)

func _ray(a:Vector3,b:Vector3) -> Dictionary:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func _landing(p,slot:int) -> Vector3:
	var eye:Vector3 = p.position + Vector3.UP*(1.1 if p.sneak else 1.45)
	var offset := Vector3(-0.36 if slot==0 else 0.36,0,-1.07).rotated(Vector3.UP,p.yaw)
	for scale in [1.0,0.62,0.25,0.0]:
		var origin:Vector3 = eye+offset*scale
		if scale>0 and not game.clear_line(eye,origin):
			continue
		var floor_hit := _ray(origin,origin+Vector3.DOWN*2.15)
		if floor_hit.is_empty() or floor_hit.normal.y<0.65:
			continue
		var point:Vector3 = floor_hit.position
		if game.clear_line(eye,point+Vector3.UP*0.09):
			return point
	return Vector3.INF

func drop(id:int,p,slot:int):
	var item:String = p.state.hands[slot]
	if item=="":
		return
	var at := _landing(p,slot)
	if not at.is_finite():
		game.tell("Move over solid ground to drop this.","error",id)
		return
	if p.state.get("transmission",{}).get("slot",-1)==slot:
		game.intel.cancel(p)
	_place(take(p,slot),at,p.yaw)
	game.tell("Dropped "+NAMES[item].to_lower()+". Look down to pick it up.","wood",id)

func target(p) -> int:
	if drops.is_empty() or p.ladder.active():
		return 0
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	var best := 0.937
	var key := 0
	for k in drops:
		var point:Vector3 = drops[k].pos+Vector3.UP*0.09
		var delta := point-eye
		if delta.length_squared()>REACH*REACH:
			continue
		var score := aim.dot(delta.normalized())-delta.length()*0.004
		if score>best and game.clear_line(eye,point):
			best = score
			key = k
	return key

func pickup(id:int,p,key:int,slot:int=-1):
	if key==0 or not drops.has(key) or key!=target(p):
		game.tell("Aim at a loose item within reach.","ping",id)
		return
	var item:String = drops[key].item
	if not give(p,item,slot):
		game.tell(FULL if free_slot(p)<0 else "Only one packet per courier.","error",id)
		return
	drops.erase(key)
	game.dirty = true
	game.tell("Picked up "+NAMES[item].to_lower()+".","wood",id)

func update_view():
	for key in _models.keys():
		if not drops.has(key):
			_models[key].queue_free()
			_models.erase(key)
	for key in drops:
		if _models.has(key):
			continue
		var entry = drops[key]
		var model := Node3D.new()
		game.add_child(model)
		model.position = entry.pos
		model.rotation.y = entry.yaw
		var gear = Gear.new()
		var holder := Node3D.new()
		model.add_child(holder)
		gear.equipment(holder,entry.item)
		gear.finish()
		if entry.item=="gun":
			holder.rotation.z = PI*0.5
		elif entry.item in ["guitar","violin"]:
			holder.rotation.x = PI*0.5
		elif entry.item in ["wrench","pick","shovel","spoon","bone","file","dossier","wheat"]:
			holder.rotation.x = -PI*0.5
		# Align even asymmetric held meshes with the floor after laying them down.
		var bounds := AABB()
		for part in holder.get_children():
			if part is MeshInstance3D:
				var piece:AABB = (holder.transform*part.transform)*part.get_aabb()
				bounds = bounds.merge(piece) if bounds.has_volume() else piece
		holder.position = Vector3(-bounds.get_center().x,0.015-bounds.position.y,-bounds.get_center().z)
		_models[key] = model
