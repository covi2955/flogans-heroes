extends Node3D
## Cosmetic equipment only. Local +Z faces the operator. Both ends of the
## link use the host's transmitting flag, with the key and light driven locally.

const Gear = preload("res://gear.gd")
const INK := Color("252936")
const STEEL := Color("455061")
const NICKEL := Color("a7bac3")
const JADE := Color("39756d")
const SPRUCE := Color("26534e")
const BRASS := Color("f5b94f")
const CREAM := Color("ffedbf")
const RED := Color("d34b34")
const WALNUT := Color("754637")
const OAK := Color("bc7441")
const UP := Vector3.UP
const FRONT := Vector3.BACK
const RIGHT := Vector3.RIGHT
# A short loop of dots, dashes and rests. One unit is a tenth of a second.
const KEYING := "101110101000111010100010101000000"

var _mesh := Gear.new()
var _lamp: MeshInstance3D
var _needle: Node3D
var _key: Node3D
var _phase := 0.0


func build(kind: String) -> void:
	match kind:
		"radio": _radio()
		"antenna": _antenna()
		_:
			push_error("Unknown signals equipment: %s" % kind)
			return
	_mesh.finish()
	animate(0.0, false)


func animate(dt: float, active: bool) -> void:
	_phase = fposmod(_phase + dt * 10.0, KEYING.length()) if active else 0.0
	var down := active and KEYING[int(_phase)] == "1"
	_lamp.visible = down
	if _key:
		_key.rotation.x = 0.08 if down else -0.16
		var angle := -0.49 + 0.18 * sin(_phase * 4.0) if down else 0.92
		_needle.rotation.z = lerpf(_needle.rotation.z, angle, minf(1.0, dt * 18)) if active else angle


func _joint(label: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	add_child(joint)
	joint.position = at
	return joint


func _cylinder(at: Vector3, diameter: float, length: float, paint: Color, axis := FRONT) -> void:
	var half := length / 2
	_mesh.loft(self, at, [Vector4(-half, diameter, diameter, 0), Vector4(half, diameter, diameter, 0)],
		paint, 12, Quaternion(UP, axis).get_euler())


func _wire(start: Vector3, end: Vector3, diameter := 0.015) -> void:
	_cylinder((start + end) / 2, diameter, start.distance_to(end), INK, start.direction_to(end))


func _lit_face(at: Vector3, diameter: float, color: Color) -> MeshInstance3D:
	# The scale and pilot lamp remain readable even when the lantern turns away.
	var face := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.radial_segments = 20
	disc.rings = 0
	disc.height = 0.008
	disc.bottom_radius = diameter / 2
	disc.top_radius = diameter / 2
	face.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	face.material_override = mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	face.position = at
	face.rotation.x = PI / 2
	return face


func _indicator(at: Vector3) -> void:
	_cylinder(at, 0.076, 0.042, BRASS)
	_cylinder(at + FRONT * 0.022, 0.055, 0.015, RED.darkened(0.48))
	_lamp = _lit_face(at + FRONT * 0.032, 0.052, Color("ff7148"))


func _radio() -> void:
	# Folding trestle, transmitter case and suitcase handle.
	for x in [-0.5, 0.5]:
		for z in [-0.24, 0.24]:
			_mesh.block(self, Vector3(x, 0.34, z), Vector3(0.095, 0.68, 0.09), WALNUT)
			_mesh.block(self, Vector3(x, 0.041, z), Vector3(0.105, 0.082, 0.10), STEEL)
		_mesh.block(self, Vector3(x, 0.29, 0), Vector3(0.08, 0.093, 0.48), OAK)
	_mesh.block(self, UP * 0.619, Vector3(1.1, 0.135, 0.55), WALNUT)
	_mesh.block(self, UP * 0.7, Vector3(1.24, 0.082, 0.76), OAK)
	_mesh.block(self, Vector3(0, 1.022, -0.112), Vector3(1.054, 0.56, 0.414), SPRUCE)
	_mesh.block(self, Vector3(0, 1.022, 0.093), Vector3(1.012, 0.513, 0.034), JADE)
	for s in [-1, 1]:
		for t in [-1, 1]:
			_mesh.block(self, Vector3(s * 0.494, 1.022 + 0.24 * t, -0.11), Vector3(0.081, 0.082, 0.449), STEEL)
			_cylinder(Vector3(s * 0.494, 1.022 + 0.24 * t, 0.115), 0.026, 0.01, BRASS)
		_mesh.block(self, Vector3(s * 0.174, 1.353, -0.115), Vector3(0.037, 0.109, 0.046), BRASS)
	_mesh.block(self, Vector3(0, 1.412, -0.115), Vector3(0.39, 0.053, 0.065), WALNUT)
	_dial(Vector3(-0.227, 1.088, 0.124))
	# Slatted speaker and three tuning knobs.
	var speaker := Vector3(0.221, 1.085, 0.121)
	_cylinder(speaker, 0.335, 0.031, STEEL)
	_cylinder(speaker + FRONT * 0.016, 0.299, 0.014, INK)
	for i in range(-3, 4):
		_mesh.block(self, speaker + Vector3(0, 0.04 * i, 0.026), Vector3(0.302 - i*i*0.011, 0.018, 0.015), NICKEL)
	for i in 3:
		var knob := Vector3(-0.375 + i * 0.149, 0.843, 0.128)
		_cylinder(knob, 0.117, 0.037, BRASS)
		_cylinder(knob + FRONT * 0.032, 0.098, 0.057, INK)
		_mesh.block(self, knob + FRONT * 0.062, Vector3(0.015, 0.072, 0.006), CREAM, Vector3(0, 0, 0.57 - 0.57 * i))
	_indicator(Vector3(0.388, 0.858, 0.126))
	_keyer()
	# A blank message pad and a pencil on the left.
	var pad := Vector3(-0.294, 0.751, 0.284)
	_mesh.block(self, pad, Vector3(0.29, 0.018, 0.168), CREAM, Vector3(0, -0.11, 0))
	for i in 3:
		_mesh.block(self, pad + Vector3(-0.025, 0.01, 0.036 * i - 0.043), Vector3(0.17, 0.003, 0.006), NICKEL, Vector3(0, -0.11, 0))
	_cylinder(Vector3(-0.104, 0.753, 0.269), 0.019, 0.171, BRASS, Vector3(0.22, 0, 1).normalized())


func _dial(at: Vector3) -> void:
	_cylinder(at, 0.343, 0.042, INK)
	_cylinder(at + FRONT * 0.024, 0.31, 0.019, BRASS)
	_lit_face(at + FRONT * 0.034, 0.276, Color("ffdf87"))
	for i in range(-5, 6):
		var angle := i * 0.29
		var tick := at + (UP * 0.111).rotated(FRONT, angle) + FRONT * 0.041
		_mesh.block(self, tick, Vector3(0.012, 0.038 if i % 2 else 0.021, 0.006), INK, Vector3(0, 0, angle))
	_needle = _joint("Meter", at + FRONT * 0.049)
	_mesh.block(_needle, UP * 0.05, Vector3(0.015, 0.127, 0.008), RED)
	_cylinder(at + FRONT * 0.056, 0.047, 0.015, INK)


func _keyer() -> void:
	_mesh.block(self, Vector3(0.179, 0.761, 0.258), Vector3(0.167, 0.04, 0.223), INK)
	_mesh.block(self, Vector3(0.179, 0.81, 0.19), Vector3(0.091, 0.063, 0.057), BRASS)
	_cylinder(Vector3(0.179, 0.796, 0.314), 0.042, 0.033, BRASS, UP)
	_key = _joint("Telegraph", Vector3(0.179, 0.838, 0.19))
	_mesh.block(_key, FRONT * 0.073, Vector3(0.046, 0.022, 0.151), NICKEL)
	_mesh.bulb(_key, Vector3(0, 0.018, 0.139), Vector3(0.094, 0.042, 0.094), INK)


func _antenna() -> void:
	# Wooden mast and an inverted V dipole. The ceramic ends stop short
	# of the guy lines so the upper silhouette remains legible at a distance.
	_cylinder(UP * 1.131, 0.069, 2.262, WALNUT, UP)
	_cylinder(UP * 2.192, 0.104, 0.119, STEEL, UP)
	_mesh.block(self, UP * 2.228, Vector3(0.425, 0.047, 0.046), OAK)
	for s in [-1, 1]:
		var tip := Vector3(s * 0.173, 2.27, 0)
		var end := Vector3(s * 0.521, 1.415, 0)
		var stake := Vector3(s * 0.715, 0.074, 0)
		_cylinder(tip, 0.064, 0.081, CREAM, UP)
		_wire(tip, end, 0.021)
		_cylinder(end, 0.061, 0.148, CREAM, tip.direction_to(end))
		_wire(end, stake, 0.013)
		_mesh.block(self, stake, Vector3(0.057, 0.179, 0.053), WALNUT, Vector3(0, 0, -0.28 * s))
		_cylinder(UP * (1.81 + 0.102 * s), 0.085, 0.071, BRASS, UP)
	# Feed line, battery box and clasp.
	_wire(Vector3(0.173, 2.262, 0.013), Vector3(0.057, 0.419, 0.102))
	_mesh.block(self, Vector3(0, 0.207, 0.166), Vector3(0.487, 0.414, 0.306), SPRUCE)
	_mesh.block(self, Vector3(0, 0.392, 0.166), Vector3(0.517, 0.092, 0.336), JADE)
	for s in [-1, 1]:
		_mesh.block(self, Vector3(s * 0.173, 0.331, 0.34), Vector3(0.058, 0.121, 0.024), STEEL)
		_mesh.block(self, Vector3(s * 0.173, 0.33, 0.356), Vector3(0.04, 0.036, 0.012), BRASS)
	_indicator(Vector3(0, 0.235, 0.325))
