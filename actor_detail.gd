extends "res://gear.gd"
## Generate both distances from one costume pattern. Keep the existing moving
## joints, materials and independent grip models when swapping geometry.

const Gear = preload("res://gear.gd")
const ENTER_DISTANCE := 22.0
const EXIT_DISTANCE := 19.0
const ALWAYS_DETAILED := [&"Whistle", &"White", &"Cheeks", &"Prop"]

# Ordinary guards and dogs have uniform costumes. Share immutable meshes only,
# never the animated nodes, material overrides or equipped props.
static var _outfits := {}
var _actor: Node3D
var _kind: String
var _low := Gear.new()
var _pieces: Array[MeshInstance3D] = []
var _detailed: Array[Mesh] = []
var _distant: Array[Mesh] = []
var _far := false

func _init(actor: Node3D, kind: String) -> void:
	super(false)
	_actor = actor
	_kind = kind

func loft(joint: Node3D, center: Vector3, rings: Array, color: Color, sides := 8, tilt := Vector3.ZERO) -> void:
	if _outfits.has(_kind):
		return
	super.loft(joint, center, rings, color, sides, tilt)
	if joint.name in ALWAYS_DETAILED:
		return
	if joint.name in [&"Cap", &"Eye0", &"Eye1", &"Mouth"]:
		# Batch the resting face and cap with the head. A startle switches
		# back to the animated eyes and mouth at any distance.
		if _kind == "guard" and joint.name == &"Mouth":
			if center == Vector3.ZERO:
				_low.block(joint.get_parent(), joint.position, Vector3(0.14,0.02,0.04), color)
			return
		center = joint.transform * center
		tilt = (joint.basis * Basis.from_euler(tilt)).get_euler()
		joint = joint.get_parent()
	if joint.name == &"Palm" and center != Vector3.ZERO:
		return
	if rings.size() == 6:
		rings = [rings[0], rings[2], rings[3], rings[5]]
	_low.loft(joint, center, rings, color, mini(sides, 6), tilt)

func finish() -> void:
	var outfit: Dictionary = _outfits.get(_kind,{})
	if outfit.is_empty():
		for joint: Node3D in _parts:
			var full: Mesh = _parts[joint].commit()
			var low: Mesh = _low._parts[joint].commit() if _low._parts.has(joint) else null
			outfit[_actor.get_path_to(joint)] = [full, low]
		if _kind in ["guard", "dog"]:
			_outfits[_kind] = outfit
	_parts.clear()
	_low = null
	for path: NodePath in outfit:
		var joint: Node3D = _actor.get_node(path)
		var piece := MeshInstance3D.new()
		piece.name = "Facets"
		piece.mesh = outfit[path][0]
		piece.material_override = Gear._paint
		joint.add_child(piece)
		if joint.name not in ALWAYS_DETAILED:
			_pieces.append(piece)
			_detailed.append(piece.mesh)
			_distant.append(outfit[path][1])

func update(reacting: bool) -> void:
	var camera := _actor.get_viewport().get_camera_3d()
	if not camera:
		return
	# Hysteresis keeps a walking guard from repeatedly switching at the boundary.
	var limit := EXIT_DISTANCE if _far else ENTER_DISTANCE
	var far := not reacting and camera.global_position.distance_squared_to(_actor.global_position) > limit * limit
	if far == _far:
		return
	_far = far
	var meshes := _distant if far else _detailed
	for i in _pieces.size():
		_pieces[i].visible = meshes[i] != null
		if meshes[i]:
			_pieces[i].mesh = meshes[i]
