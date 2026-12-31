extends Node3D
## The host stores each fixture by the voxel beneath its pot. The operator
## stays in the tunnel. Only that player's local camera moves above ground.
const Model = preload("res://flowerscope_model.gd")
const Lens = preload("res://flowerscope_lens.gdshader")
const WATER_SECONDS := 4.0
const TILT := 0.88
var game
var _models := {}
var _mask: ColorRect

func _init(owner):
	game = owner

func installed(cell:Vector3i) -> bool:
	return game.clock.get("scopes",{}).has(cell)

func _room(p) -> Vector3i:
	if absf(p.position.y+game.terrain.CELL)>.45:
		return Vector3i.ZERO
	return game.terrain.cell_at(p.position)

func _place(id:int,p,slot:int):
	var cell := _room(p)
	var data:Dictionary = game.terrain.cells.get(cell,{})
	if cell.y!=-1 or data.is_empty() or data.open:
		game.tell("Stand one room below the surface under an intact ceiling.","error",id)
		return
	if installed(cell) or game.machines.has(cell) or cell==game.intel.data.radio or game.drive.crossing(cell):
		game.tell("The periscope needs an empty room.","error",id)
		return
	if cell==game.intel.data.antenna or not game.can_open(cell):
		game.tell("No room for a flowerpot directly above you.","error",id)
		return
	if not game.clock.has("scopes"):
		game.clock.scopes = {}
	game.inventory.take(p,slot)
	game.clock.scopes[cell] = {"mount":p.yaw, "yaw":p.yaw, "pitch":0.0}
	game.tell("Daisy planted! F to look through it.","hammer",id)

func _target(p) -> Vector3i:
	# Below, give the whole room access to the eyepiece. On the surface,
	# require a clear aim at a blossom within arm's reach.
	if p.position.y<-.45:
		var cell := _room(p)
		return cell if installed(cell) else Vector3i.ZERO
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	var best := .84
	var target := Vector3i.ZERO
	for cell in game.clock.get("scopes",{}):
		var flower:Vector3 = game.center(cell)+Vector3.UP*Model.EYE
		var reach := eye.distance_to(flower)
		if reach>2.65:
			continue
		var alignment := eye.direction_to(flower).dot(aim)
		if alignment>best and game.clear_line(eye,flower):
			best = alignment
			target = cell
	return target

func _viewed(p) -> Vector3i:
	var trick:Dictionary = p.state.get("trick",{})
	return trick.cell if trick.get("kind")=="scope" else Vector3i.ZERO

func _viewer(cell:Vector3i):
	for player in game.players.values():
		if _viewed(player)==cell:
			return player
	return null

func _age(site:Dictionary) -> float:
	return game.clock.elapsed-site.get("pour", -WATER_SECONDS)

func _water(id:int,p,cell:Vector3i):
	var site:Dictionary = game.clock.scopes[cell]
	if _age(site)<WATER_SECONDS:
		game.tell("The soil is still wet.","ping",id)
		return
	var toward:Vector3 = p.position-game.center(cell)
	site.pour_yaw = atan2(toward.x,toward.z)
	site.pour = game.clock.elapsed
	game.tell("A little drink for the daisy.","drink",id)
	var viewer = _viewer(cell)
	if viewer:
		game.tell("Somebody watered the lens!","drink",game.players.find_key(viewer))

func action(id:int,p,key:String) -> bool:
	if _viewed(p)!=Vector3i.ZERO:
		if key=="use":
			leave(p)
		return true
	if key in ["left","right"]:
		var slot := 0 if key=="left" else 1
		if p.state.hands[slot]!="periscope":
			return false
		_place(id,p,slot)
		return true
	if key!="use":
		return false
	var cell := _target(p)
	if cell==Vector3i.ZERO:
		return false
	if p.position.y>=-.45:
		_water(id,p,cell)
	elif _viewer(cell):
		game.tell("Someone is using this periscope.","error",id)
	elif p.sneak:
		if game.inventory.give(p,"periscope"):
			game.clock.scopes.erase(cell)
			game.tell("Periscope packed.","wood",id)
		else:
			game.tell(game.inventory.FULL,"error",id)
	else:
		game.begin_trick(p,{"kind":"scope","cell":cell})
	return true

func hint(p) -> String:
	var viewed := _viewed(p)
	if viewed!=Vector3i.ZERO and installed(viewed):
		var wet := _age(game.clock.scopes[viewed]) < WATER_SECONDS
		return ("Fogged lens!" if wet else "Flowerpot periscope")+"\nMouse   Look around    •    F   Step away"
	var cell := _target(p)
	if cell==Vector3i.ZERO:
		return ""
	if p.position.y>=-.45:
		return "Freshly watered daisy" if _age(game.clock.scopes[cell])<WATER_SECONDS else "F   Water the daisy"
	if _viewer(cell):
		return "Periscope in use"
	return "F   Look through periscope    •    Ctrl + F   Pack up"

func leave(p):
	if _viewed(p)!=Vector3i.ZERO:
		p.state.erase("trick")

func discard(removed:Dictionary):
	for cell in removed:
		if installed(cell):
			var viewer = _viewer(cell)
			if viewer:
				leave(viewer)
			game.clock.scopes.erase(cell)

func restore():
	# No operator or watering effects survive loading a save.
	for cell in game.clock.get("scopes",{}).keys():
		if game.terrain.cells.get(cell,{}).get("open",true):
			game.clock.scopes.erase(cell)
		else:
			var site:Dictionary = game.clock.scopes[cell]
			site.erase("pour")
			site.erase("pour_yaw")

func tick(_dt:float):
	if not game.clock.has("scopes"):
		return
	for p in game.players.values():
		var cell := _viewed(p)
		if cell==Vector3i.ZERO:
			continue
		if not installed(cell) or _room(p)!=cell:
			leave(p)
			continue
		var site:Dictionary = game.clock.scopes[cell]
		site.yaw = p.yaw
		site.pitch = clampf(p.tilt,-TILT,TILT)

func _make_mask():
	_mask = ColorRect.new()
	game.ui.hud.add_child(_mask)
	game.ui.hud.move_child(_mask,0)
	_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mask.material = ShaderMaterial.new()
	_mask.material.shader = Lens

func render(dt:float):
	var viewed := _viewed(game.me)
	for cell in _models.keys():
		if not installed(cell):
			_models[cell].queue_free()
			_models.erase(cell)
	for cell in game.clock.get("scopes",{}):
		var site:Dictionary = game.clock.scopes[cell]
		if not _models.has(cell):
			var model := Model.new()
			add_child(model)
			model.position = game.center(cell)
			model.build(site.mount)
			_models[cell] = model
		_models[cell].animate(dt,site,_age(site),cell==viewed)
	if not installed(viewed):
		if _mask:
			_mask.hide()
		return
	if not _mask:
		_make_mask()
	_mask.show()
	var age := _age(game.clock.scopes[viewed])
	var fog := smoothstep(.04,.34,age)*(1.0-smoothstep(1.1,WATER_SECONDS,age))
	_mask.material.set_shader_parameter("elapsed",minf(age,WATER_SECONDS))
	_mask.material.set_shader_parameter("fog",fog)
	game.hands.hide()
	game.lantern.light_energy = 0
	game.cam.position = game.center(viewed)+Vector3.UP*Model.EYE
	game.cam.rotation = Vector3(clampf(game.tilt,-TILT,TILT),game.yaw,0)
	game.cam.fov = 54
