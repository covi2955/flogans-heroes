extends Node3D
## Underground stations. All geometry is cosmetic. The host runs the recipe
## clock, while local motion only needs to know whether there is an active job.
## Local +Z is the operator side. Each device sits inside a 1.2 x 0.65 m box.

const Gear = preload("res://gear.gd")
const STEEL := Color("404856")
const SILVER := Color("b6cfda")
const INK := Color("282e39")
const CREAM := Color("ffebbf")
const RED := Color("ce4930")
const GREEN := Color("358878")
const BLUE := Color("377cbe")
const BRASS := Color("ffc151")
const COPPER := Color("d67632")
const PLANK := Color("bd713b")
const WALNUT := Color("744539")
const UP := Vector3.UP
const FRONT := Vector3.BACK

var _mesh := Gear.new()
var _kind := ""
var _phase := 0.0
var _wheel: Node3D
var _tool: Node3D
var _power: Node3D


func build(kind: String) -> void:
	_kind = kind
	if kind != "bench":
		_stand()
	match kind:
		"bench": _bench()
		"press": _press()
		"still": _still()
		"mill": _mill()
		_: push_error("Unknown station: %s" % kind)
	_mesh.finish()
	animate(0.0, false)


func animate(dt: float, working: bool) -> void:
	# Manual crafting has no powered parts.
	if _kind == "bench":
		return
	_power.visible = working
	if not working:
		_phase = 0.0
	else:
		_phase = fposmod(_phase + dt * 4.2, TAU)
	match _kind:
		"press":
			_wheel.rotation.z = _phase
			_tool.position.y = 0.916 - 0.194 * pow(sin(_phase / 2.0), 4)
		"still":
			_wheel.rotation.z = 0.84 - (1.37 + sin(3.0 * _phase) * 0.24 if working else 0.0)
			_tool.visible = working
			_tool.position.y = 0.992 - 0.219 * pow(_phase / TAU, 2)
		"mill":
			_wheel.rotation.z = -_phase
			_tool.position.x = sin(_phase) * 0.182


func _joint(label: String, pos: Vector3) -> Node3D:
	var part := Node3D.new()
	part.name = label
	add_child(part)
	part.position = pos
	return part


func _drum(n: Node3D, pos: Vector3, diameter: float, height: float, col: Color, facing := UP) -> void:
	var half := height * 0.5
	var rings := [Vector4(-half, diameter, diameter, 0), Vector4(half, diameter, diameter, 0)]
	_mesh.loft(n, pos, rings, col, 12, Quaternion(UP, facing).get_euler())


func _pipe(start: Vector3, end: Vector3, width: float, color: Color) -> void:
	_drum(self, (start + end) / 2, width, start.distance_to(end), color, start.direction_to(end))
	_mesh.bulb(self, end, Vector3.ONE * width * 1.08, color)


func _stand() -> void:
	var color := { "press": GREEN, "still": STEEL, "mill": WALNUT }.get(_kind, STEEL) as Color
	for x in [-0.49, 0.49]:
		for z in [-0.223, 0.223]:
			_mesh.block(self, Vector3(x, 0.19, z), Vector3(0.109, 0.38, 0.108), color)
			_mesh.block(self, Vector3(x, 0.034, z), Vector3(0.152, 0.068, 0.143), INK)
	_mesh.block(self, Vector3(0, 0.28, 0), Vector3(1.06, 0.25, 0.499), color)
	_mesh.block(self, UP * 0.418, Vector3(1.2, 0.087, 0.65), PLANK if _kind=="mill" else STEEL)
	_mesh.block(self, UP * 0.458, Vector3(1.17, 0.023, 0.63), BRASS if _kind=="still" else CREAM)
	for i in 7:
		_mesh.block(self, Vector3(-0.16 + 0.054 * i, 0.27, 0.25), Vector3(0.026, 0.134, 0.024), INK, Vector3(0, 0, -0.26))
	_drum(self, Vector3(0.353, 0.274, 0.26), 0.131, 0.082, INK, FRONT)
	_drum(self, Vector3(0.353, 0.274, 0.297), 0.09, 0.012, RED, FRONT)
	_power = _joint("Working", Vector3(0.353, 0.274, 0.311))
	_drum(_power, Vector3.ZERO, 0.09, 0.011, Color("7eff8c"), FRONT)


func _bench() -> void:
	# The back legs continue above the worktop to hold the tool rack.
	const PINE := Color("e99e53")
	for x in [-0.49, 0.49]:
		_mesh.block(self, Vector3(x,0.403,0.183), Vector3(0.109,0.806,0.108), WALNUT)
		_mesh.block(self, Vector3(x,0.725,-0.251), Vector3(0.109,1.45,0.108), WALNUT)
		_mesh.block(self, Vector3(x,0.19,-0.032), Vector3(0.096,0.09,0.46), PLANK)
		_drum(self, Vector3(x,0.726,0.265), 0.042, 0.022, STEEL, FRONT)
	_mesh.block(self, Vector3(0,0.725,0.219), Vector3(1.103,0.15,0.089), PLANK)
	_mesh.block(self, Vector3(0,0.263,-0.034), Vector3(0.917,0.063,0.459), PLANK)
	for i in 3:
		_mesh.block(self, Vector3(-0.095,0.326+i*0.059,-0.042),
			Vector3(0.611-i*0.062,0.059,0.135), PINE if i != 1 else WALNUT, Vector3(0,0.16-i*0.14,0))
		_mesh.block(self, Vector3(0,0.855,0.178-i*0.181), Vector3(1.2,0.108,0.176),
			PINE if i != 1 else PLANK)
		_mesh.block(self, Vector3(0,1.082+i*0.137,-0.17), Vector3(1.135,0.129,0.056), PLANK)
	_bench_vise()
	# A hanging hammer, with pegs either side of its handle.
	for x in [-0.407, -0.294]:
		_drum(self, Vector3(x,1.268,-0.09), 0.031, 0.12, BRASS, FRONT)
	_mesh.block(self, Vector3(-0.35,1.172,-0.091), Vector3(0.047,0.335,0.046), PINE)
	_mesh.block(self, Vector3(-0.35,1.322,-0.091), Vector3(0.22,0.078,0.082), STEEL)
	_mesh.block(self, Vector3(-0.458,1.322,-0.091), Vector3(0.041,0.085,0.089), SILVER)
	_mesh.block(self, Vector3(-0.35,1.044,-0.091), Vector3(0.054,0.108,0.053), RED)
	# Pinned shovel plan with a D-grip, spade and ruler marks.
	var plan := Vector3(0.221,1.215,-0.13)
	_mesh.block(self, plan, Vector3(0.558,0.341,0.011), BLUE)
	for x in [-0.235, 0.235]:
		_drum(self, plan + Vector3(x,0.13,0.01), 0.029, 0.019, BRASS, FRONT)
	_mesh.block(self, plan + Vector3(-0.043,0.01,0.008), Vector3(0.258,0.014,0.005), CREAM)
	_mesh.block(self, plan + Vector3(-0.177,0.01,0.008), Vector3(0.058,0.105,0.005), CREAM)
	_mesh.block(self, plan + Vector3(-0.177,0.01,0.012), Vector3(0.032,0.08,0.005), BLUE)
	_mesh.loft(self, plan + Vector3(0.076,0.01,0.008), [Vector4(0,0.133,0.005,0),
		Vector4(0.091,0.133,0.005,0), Vector4(0.134,0.05,0.005,0)], CREAM, 4, Vector3(0,0,-PI/2))
	_mesh.block(self, plan + Vector3(0,-0.108,0.008), Vector3(0.431,0.008,0.005), CREAM)
	for i in 7:
		_mesh.block(self, plan + Vector3(0.071*i-0.213,-0.108,0.008), Vector3(0.007,0.033,0.005), CREAM)


func _bench_vise() -> void:
	var base := Vector3(-0.367,0.91,0.104)
	_drum(self, base + UP*0.022, 0.258, 0.047, STEEL)
	_mesh.block(self, base + UP*0.086, Vector3(0.126,0.094,0.223), RED)
	for z in [-0.078, 0.079]:
		_mesh.block(self, base + Vector3(0,0.148,z), Vector3(0.18,0.116,0.065), RED)
		_mesh.block(self, base + Vector3(0,0.205,z), Vector3(0.205,0.04,0.076), SILVER)
	_drum(self, base + Vector3(0,0.094,0.15), 0.074, 0.102, STEEL, FRONT)
	var axis := Vector3(0.77,0.64,0).normalized()
	var crank := base + Vector3(0,0.094,0.179)
	_drum(self, crank, 0.023, 0.222, SILVER, axis)
	for side in [-1, 1]:
		_mesh.bulb(self, crank + axis*side*0.112, Vector3.ONE*0.045, BRASS)


func _press() -> void:
	# Green screw press, piston, and a fresh brick on the platen.
	for x in [-0.474, 0.474]:
		_drum(self, Vector3(x, 0.82, 0), 0.108, 0.73, SILVER)
		for y in [0.556, 1.14]:
			_drum(self, Vector3(x, y, 0), 0.191, 0.19, GREEN)
		_drum(self, Vector3(x, 1.318, 0), 0.111, 0.075, BRASS)
	_mesh.block(self, UP * 1.198, Vector3(1.171, 0.18, 0.36), GREEN)
	_mesh.block(self, UP * 0.513, Vector3(0.68, 0.09, 0.461), STEEL)
	_mesh.block(self, UP * 0.617, Vector3(0.491, 0.122, 0.28), Color("cf603d"))
	_tool = _joint("Platen", UP * 0.916)
	_mesh.block(_tool, Vector3.ZERO, Vector3(0.626, 0.089, 0.38), STEEL)
	_mesh.block(_tool, UP * 0.056, Vector3(0.58, 0.057, 0.32), BRASS)
	_drum(_tool, UP * 0.263, 0.163, 0.443, SILVER)
	_wheel = _joint("Flywheel", Vector3(0, 1.192, 0.208))
	_drum(_wheel, Vector3.ZERO, 0.376, 0.063, RED, FRONT)
	_drum(_wheel, FRONT * 0.036, 0.308, 0.017, INK, FRONT)
	for i in 3:
		_mesh.block(_wheel, FRONT * 0.04, Vector3(0.325, 0.038, 0.032), RED, Vector3(0, 0, i * PI / 3))
	_drum(_wheel, FRONT * 0.055, 0.095, 0.057, BRASS, FRONT)
	_drum(_wheel, Vector3(0.142, 0, 0.074), 0.043, 0.071, CREAM, FRONT)


func _still() -> void:
	# Copper kettle, top gauge, cooling coil and catch bottle.
	var boiler := Vector3(-0.243, 0.473, 0)
	_mesh.loft(self, boiler, [Vector4(0, 0.43, 0.43, 0), Vector4(0.11, 0.6, 0.6, 0),
		Vector4(0.35, 0.6, 0.6, 0), Vector4(0.46, 0.51, 0.51, 0), Vector4(0.56, 0.2, 0.2, 0),
		Vector4(0.64, 0.161, 0.161, 0)], COPPER, 12)
	_drum(self, boiler + UP * 0.33, 0.628, 0.059, BRASS)
	_drum(self, boiler + UP * 0.074, 0.57, 0.07, STEEL)
	_drum(self, boiler + UP * 0.61, 0.214, 0.042, BRASS)
	_drum(self, boiler + UP * 0.71, 0.095, 0.19, COPPER)
	var gauge := boiler + Vector3(0, 0.777, 0.083)
	_drum(self, gauge, 0.235, 0.079, STEEL, FRONT)
	_drum(self, gauge + FRONT * 0.045, 0.188, 0.016, CREAM, FRONT)
	_wheel = _joint("Gauge", gauge + FRONT * 0.056)
	_mesh.block(_wheel, UP * 0.034, Vector3(0.017, 0.089, 0.014), RED)
	_drum(_wheel, Vector3.ZERO, 0.045, 0.025, INK, FRONT)
	var start := boiler + UP * 0.62
	var turn := Vector3(0.076, 1.338, 0)
	_pipe(start, turn, 0.047, BRASS)
	start = turn
	for i in range(0, 34):
		var angle := i * TAU / 12
		var end := Vector3(0.336 + sin(angle) * 0.15, 1.338 - i * 0.0081, cos(angle) * 0.15)
		_pipe(start, end, 0.046, COPPER)
		start = end
	var nozzle := Vector3(0.336, 1.048, 0)
	_pipe(start, nozzle, 0.044, BRASS)
	_drum(self, nozzle - UP * 0.025, 0.054, 0.061, BRASS)
	_tool = _joint("Drip", Vector3(0.336, 0.992, 0))
	_mesh.bulb(_tool, Vector3.ZERO, Vector3(0.046, 0.069, 0.046), Color("90e9ff"))
	_mesh.loft(self, Vector3(0.336, 0.47, 0), [Vector4(0, 0.18, 0.18, 0), Vector4(0.18, 0.18, 0.18, 0),
		Vector4(0.22, 0.087, 0.087, 0), Vector4(0.31, 0.087, 0.087, 0)], GREEN, 12)
	_drum(self, Vector3(0.336, 0.567, 0), 0.186, 0.097, CREAM)


func _mill() -> void:
	# A wooden locomotive shuttles beneath a big clockwork gear.
	_mesh.block(self, Vector3(0, 0.889, -0.245), Vector3(1.134, 0.846, 0.102), PLANK)
	for x in [-0.514, 0.514]:
		_mesh.block(self, Vector3(x, 0.927, -0.213), Vector3(0.101, 0.911, 0.127), WALNUT)
	_mesh.block(self, Vector3(0, 1.351, -0.213), Vector3(1.2, 0.092, 0.177), WALNUT)
	for i in 3:
		_mesh.block(self, Vector3(-0.365 + 0.099 * i, 1.081, -0.169), Vector3(0.041, 0.299, 0.061), CREAM)
		_mesh.block(self, Vector3(-0.365 + 0.099 * i, 0.955, -0.151), Vector3(0.063, 0.16, 0.083), RED)
	_wheel = _joint("Clockwork", Vector3(0.194, 1.091, -0.097))
	_drum(_wheel, Vector3.ZERO, 0.368, 0.064, BRASS, FRONT)
	for i in 6:
		_mesh.block(_wheel, Vector3.ZERO, Vector3(0.441, 0.053, 0.062), BRASS, Vector3(0, 0, i * PI / 6))
	_drum(_wheel, FRONT * 0.043, 0.251, 0.042, RED, FRONT)
	_drum(_wheel, FRONT * 0.071, 0.121, 0.059, INK, FRONT)
	_drum(_wheel, Vector3(0.083, 0, 0.102), 0.041, 0.087, CREAM, FRONT)
	for z in [-0.031, 0.227]:
		_mesh.block(self, Vector3(0, 0.489, z), Vector3(1.167, 0.041, 0.038), STEEL)
	_tool = _joint("Train", Vector3(0, 0.573, 0.101))
	_mesh.block(_tool, UP * 0.051, Vector3(0.621, 0.12, 0.234), RED)
	_mesh.block(_tool, Vector3(-0.175, 0.185, 0), Vector3(0.19, 0.17, 0.219), BLUE)
	_mesh.block(_tool, Vector3(-0.175, 0.291, 0), Vector3(0.248, 0.059, 0.274), RED)
	_mesh.block(_tool, Vector3(-0.175, 0.191, 0.11), Vector3(0.113, 0.096, 0.014), CREAM)
	_drum(_tool, Vector3(0.095, 0.14, 0), 0.186, 0.34, GREEN, Vector3.RIGHT)
	_drum(_tool, Vector3(0.194, 0.25, 0), 0.075, 0.153, INK)
	_drum(_tool, Vector3(0.194, 0.332, 0), 0.111, 0.044, INK)
	for x in [-0.204, 0, 0.204]:
		for side in [-1, 1]:
			_drum(_tool, Vector3(x, 0, side * 0.131), 0.139, 0.048, INK, FRONT)
			_drum(_tool, Vector3(x, 0, side * 0.158), 0.086, 0.021, BRASS, FRONT)
