extends Node3D
## Underground stations. All geometry is cosmetic. The host runs the recipe
## clock, drive network and storage. Local +Z is the operator side.
## The trays extend beyond the 1.2 x 0.65 m footprint of a standard table.

const Gear = preload("res://gear.gd")
const STEEL := Color("404856")
const SILVER := Color("b6cfda")
const INK := Color("282e39")
const CREAM := Color("ffebbf")
const RED := Color("ce4930")
const GREEN := Color("358878")
const BLUE := Color("377cbe")
const BRASS := Color("ffc151")
const BURGUNDY := Color("b44261")
const COPPER := Color("d67632")
const PLANK := Color("bd713b")
const WALNUT := Color("744539")
const UP := Vector3.UP
const FRONT := Vector3.BACK
# Attachment points shared with factory_view.gd. Each power line runs in
# one of the two grooves on the pulley above the forward-facing cog.
const PULLEY_HEIGHT := 2.14
const PULLEY_RADIUS := 0.113
const TRAY_X := 0.87
const TRAY_Z := 0.047

var _mesh := Gear.new()
var kind := ""
var _phase := 0.0
var _wheel: Node3D
var _tool: Node3D
var _power: Node3D
var _puffs: Array[Node3D] = []
var _input: Node3D
var _output: Node3D
var _drive: Node3D
var _cog: Node3D
var _pulley: Node3D
var _clutch: Node3D
var _powered := false
var _drive_phase := 0.0
var _pressure := 0.0


func build(station: String) -> void:
	kind = station
	if kind not in ["spa","bin","boiler"]:
		if kind!="bench":
			_stand()
		_input = _tray(-1)
		_output = _tray(1)
	match kind:
		"bench": _bench()
		"press": _press()
		"still": _still()
		"mill": _mill()
		"musicbench": _musicbench()
		"gunpress": _gunpress()
		"spa": _spa()
		"bonepress": _bonepress()
		"chemist": _chemist()
		"bin": _bin()
		"boiler": _boiler()
		_: push_error("Unknown station: %s" % kind)
	if kind in ["bin","boiler"]:
		_transmission()
	_mesh.finish()
	configure({})
	animate(0.0, false)


func configure(job: Dictionary) -> void:
	if _input:
		_input.visible = not job.get("input",{}).is_empty()
	if _output:
		_output.visible = not job.get("output",{}).is_empty()
	var geared: bool = kind in ["bin","boiler"] or (kind!="spa" and job.get("geared",false))
	if geared and not _drive:
		_transmission()
		_mesh.finish()
	if _drive:
		_drive.visible = geared
		_powered = job.get("powered",false)
		if _clutch:
			_clutch.rotation.z = 0.56 if job.get("auto",false) else -0.56
	if kind=="boiler":
		_pressure = clampf(float(job.get("load",0))/maxf(1,job.get("supply",0)),0,1.23)


func animate(dt: float, working: bool) -> void:
	if _drive and _powered:
		_drive_phase = fposmod(_drive_phase+dt*2.4,TAU)
		_cog.rotation.z = -_drive_phase
		_pulley.rotation.y = _drive_phase*2.0
	if kind=="bin":
		return
	if kind=="boiler":
		working = _powered
	if _power:
		_power.visible = working
	if not working:
		_phase = 0.0
	else:
		_phase = fposmod(_phase + dt * 4.2, TAU)
	match kind:
		"bench":
			# The rack hammer taps the vise, then goes back on its pegs.
			_tool.position = Vector3(-0.047,1.247,0.17) if working else Vector3(-0.35,1.012,-0.091)
			_tool.rotation.z = 0.51+1.06*pow(sin(_phase),4) if working else 0.0
		"boiler":
			_wheel.rotation.z = 1.23-2.24*_pressure + (0.045*sin(3*_phase) if working else 0.0)
			for i in _puffs.size():
				var age := fposmod(_phase/TAU+float(i)/_puffs.size(),1.0)
				_puffs[i].visible = working
				_puffs[i].position = Vector3(-0.562-0.102*age,1.526+0.57*age,0.095)
				_puffs[i].scale = Vector3.ONE*maxf(0.001,sin(age*PI))
		"press":
			_wheel.rotation.z = _phase
			_tool.position.y = 0.916 - 0.194 * pow(sin(_phase / 2.0), 4)
		"still":
			_wheel.rotation.z = 0.84 - (1.37 + sin(3.0 * _phase) * 0.24 if working else 0.0)
			_tool.visible = working
			_tool.position.y = 0.992 - 0.219 * pow(_phase / TAU, 2)
		"musicbench":
			_tool.rotation.z = 0.57 * sin(_phase)
			_wheel.rotation.z = _phase
		"mill":
			_wheel.rotation.z = -_phase
			_tool.position.x = sin(_phase) * 0.182
		"gunpress":
			_wheel.rotation.z = _phase
			_tool.position.y = 0.987 - 0.144 * pow(sin(_phase*0.5), 4)
		"bonepress":
			_wheel.rotation.z = -_phase
			_tool.position.x = 0.019 + 0.422 * _phase / TAU if working else 0.283
			_tool.rotation.z = -0.27 * _phase / TAU
		"chemist":
			_tool.position.y = 0.64 + 0.37 * (_phase/TAU)
			_tool.scale = Vector3.ONE*(0.5+0.5*sin(_phase*0.5))
			_wheel.rotation.z = sin(_phase)*0.31
		"spa":
			_tool.position.y = 0.498 + 0.018*sin(_phase)
			_tool.rotation.z = 0.12*sin(_phase)
			_wheel.rotation.z = 0.8 if not working else -0.9+0.08*sin(_phase*3)
			for i in _puffs.size():
				var age := fposmod(_phase/TAU+i*0.37,1.0)
				_puffs[i].position.y = 0.54+age*0.67
				_puffs[i].scale = Vector3.ONE*maxf(0.001,sin(age*PI))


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
	var color := {"press": GREEN, "mill": WALNUT, "chemist": Color("765394"),
		"gunpress": RED, "bonepress": COPPER, "musicbench": BURGUNDY}.get(kind, STEEL) as Color
	for x in [-0.49, 0.49]:
		for z in [-0.223, 0.223]:
			_mesh.block(self, Vector3(x, 0.19, z), Vector3(0.109, 0.38, 0.108), color)
			_mesh.block(self, Vector3(x, 0.034, z), Vector3(0.152, 0.068, 0.143), INK)
	_mesh.block(self, Vector3(0, 0.28, 0), Vector3(1.06, 0.25, 0.499), color)
	_mesh.block(self, UP * 0.418, Vector3(1.2, 0.087, 0.65), PLANK if kind=="mill" else STEEL)
	_mesh.block(self, UP * 0.458, Vector3(1.17, 0.023, 0.63), BRASS if kind=="still" else CREAM)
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
	_tool = _joint("Hammer",Vector3.ZERO)
	_mesh.block(_tool, UP*0.16, Vector3(0.047,0.335,0.046), PINE)
	_mesh.block(_tool, UP*0.31, Vector3(0.22,0.078,0.082), STEEL)
	_mesh.block(_tool, Vector3(-0.108,0.31,0), Vector3(0.041,0.085,0.089), SILVER)
	_mesh.block(_tool, UP*0.032, Vector3(0.054,0.108,0.053), RED)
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


func _musicbench() -> void:
	# A sample guitar hangs beside a winding reel and a ticking metronome.
	_mesh.block(self,Vector3(0,0.938,-0.177),Vector3(1.104,0.937,0.079),WALNUT)
	_mesh.block(self,Vector3(0,0.938,-0.132),Vector3(1.048,0.881,0.021),BURGUNDY)
	for x in [-0.537,0.537]:
		_mesh.block(self,Vector3(x,0.941,-0.153),Vector3(0.078,0.942,0.112),PLANK)
	_mesh.block(self,Vector3(0,1.414,-0.149),Vector3(1.202,0.068,0.129),PLANK)
	var guitar := _joint("Guitar",Vector3(-0.292,0.737,0.018))
	guitar.rotation = Vector3(0,PI,-PI/2)
	_mesh.perform(guitar,"guitar")
	for x in [-0.342,-0.242]:
		_drum(self,Vector3(x,1.331,-0.042),0.035,0.196,BRASS,FRONT)
	# Spool of wire with a crank and contrasting rim.
	_wheel = _joint("Winder",Vector3(0.304,1.17,-0.032))
	_drum(_wheel,Vector3.ZERO,0.25,0.164,COPPER,FRONT)
	for z in [-0.077,0.077]:
		_drum(_wheel,FRONT*z,0.31,0.022,INK,FRONT)
	for i in 6:
		_drum(_wheel,Vector3(0,0.097,0.09).rotated(FRONT,i*TAU/6),0.046,0.017,PLANK,FRONT)
	_drum(_wheel,FRONT*0.102,0.084,0.044,BRASS,FRONT)
	_mesh.block(_wheel,Vector3(0.062,0,0.119),Vector3(0.152,0.034,0.026),BRASS)
	_drum(_wheel,Vector3(0.12,0,0.172),0.054,0.099,CREAM,FRONT)
	var base := Vector3(0.293,0.47,0.147)
	_mesh.loft(self,base,[Vector4(0,0.366,0.211,0),Vector4(0.073,0.366,0.211,0),
		Vector4(0.467,0.102,0.211,0)],WALNUT,4)
	_mesh.block(self,base+UP*0.03,Vector3(0.379,0.044,0.216),BRASS)
	_mesh.block(self,base+Vector3(0,0.285,0.11),Vector3(0.081,0.332,0.012),CREAM)
	for i in 9:
		_mesh.block(self,base+Vector3(0,0.143+i*0.035,0.12),Vector3(0.068,0.011,0.009),INK)
	_tool = _joint("Metronome",base+Vector3(0,0.095,0.127))
	_mesh.block(_tool,UP*0.205,Vector3(0.022,0.41,0.017),BRASS)
	_mesh.block(_tool,UP*0.282,Vector3(0.076,0.067,0.042),RED)
	_drum(_tool,Vector3.ZERO,0.064,0.034,INK,FRONT)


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


func _flywheel(at: Vector3, diameter: float, tint: Color) -> Node3D:
	var wheel := _joint("Flywheel", at)
	_drum(wheel, Vector3.ZERO, diameter, 0.059, tint, FRONT)
	_drum(wheel, FRONT*0.031, diameter*0.82, 0.013, INK, FRONT)
	for i in 3:
		_mesh.block(wheel, FRONT*0.04, Vector3(diameter*0.93,0.034,0.019), tint, Vector3(0,0,i*PI/3))
	_drum(wheel, FRONT*0.059, diameter*0.24, 0.06, CREAM, FRONT)
	_drum(wheel, Vector3(diameter*0.41,0,0.074), 0.041, 0.08, WALNUT, FRONT)
	return wheel


func _gunpress() -> void:
	# A miniature cork popper slides under a big striped stamping die.
	_mesh.block(self, UP*0.519, Vector3(1.06,0.1,0.47), INK)
	for side in [-1,1]:
		var x: float = side*0.434
		_mesh.block(self, Vector3(x,0.922,-0.098), Vector3(0.169,0.72,0.217), RED)
		for y in [0.606,1.132]:
			_mesh.block(self, Vector3(x,y,-0.092), Vector3(0.219,0.087,0.267), STEEL)
		_drum(self, Vector3(x,0.924,0.044), 0.08, 0.651, SILVER)
	_mesh.block(self, UP*1.281, Vector3(1.167,0.225,0.342), RED)
	_wheel = _flywheel(Vector3(-0.367,1.272,0.213),0.342,BRASS)
	for x in [0,0.108,0.216,0.324,0.432]:
		_mesh.block(self, Vector3(x,1.279,0.178), Vector3(0.062,0.128,0.019), INK, Vector3(0,0,-0.33))
	var sample := _joint("Cork popper", Vector3(-0.124,0.65,0.045))
	sample.rotation.y = -PI/2
	sample.scale = Vector3.ONE*0.68
	_mesh.equipment(sample,"gun")
	_tool = _joint("Die", UP*0.987)
	_mesh.block(_tool, Vector3.ZERO, Vector3(0.617,0.094,0.317), STEEL)
	_mesh.block(_tool, UP*0.087, Vector3(0.547,0.097,0.309), BRASS)
	_drum(_tool, UP*0.267, 0.193, 0.312, SILVER)
	for x in [-0.18,0,0.18]:
		_mesh.block(_tool, Vector3(x,0.084,0.155), Vector3(0.074,0.098,0.014), INK, Vector3(0,0,-0.45))


func _bonepress() -> void:
	# Kitchen grinder with food in the hopper and a horizontal bone on the belt.
	_mesh.block(self, Vector3(-0.28,0.716,0), Vector3(0.517,0.493,0.452), COPPER)
	_mesh.loft(self, Vector3(-0.28,0.956,0), [Vector4(0,0.239,0.237,0),
		Vector4(0.262,0.581,0.493,0),Vector4(0.324,0.581,0.493,0)], GREEN, 4)
	_mesh.block(self, Vector3(-0.28,1.268,0), Vector3(0.611,0.034,0.522), STEEL)
	for i in 3:
		var food := _joint("Fruit%d"%i,Vector3(-0.434+i*0.151,1.25,0.01 if i!=1 else -0.056))
		food.rotation.z = 0.43*i-0.55
		_mesh.equipment(food, "fruit" if i != 1 else "potatoes")
	_wheel = _flywheel(Vector3(-0.284,0.743,0.246),0.39,BRASS)
	_mesh.block(self, Vector3(-0.012,0.663,0), Vector3(0.039,0.278,0.376), INK)
	_mesh.block(self, Vector3(0.286,0.509,0), Vector3(0.592,0.074,0.331), STEEL)
	for i in 5:
		var at := Vector3(0.068+i*0.113,0.555,0)
		_drum(self, at, 0.107, 0.368, SILVER, FRONT)
		_drum(self, at+FRONT*0.187, 0.058, 0.017, INK, FRONT)
	_tool = _joint("Bone",Vector3(0,0.667,0))
	_tool.rotation.y = PI/6
	var bone := Node3D.new()
	_tool.add_child(bone)
	bone.rotation.z = PI/2
	_mesh.equipment(bone,"bone")


func _chemist() -> void:
	# A large fluted flask, a pivoting sample and a rack of color-coded vials.
	var base := Vector3(-0.239,0.471,0)
	_drum(self, base+UP*0.049,0.538,0.101,STEEL)
	_drum(self, base+UP*0.115,0.392,0.034,BRASS)
	_mesh.loft(self,base,[Vector4(0.131,0.447,0.447,0),Vector4(0.172,0.511,0.511,0),
		Vector4(0.348,0.344,0.344,0)],Color("32ae86"),12)
	_mesh.loft(self,base,[Vector4(0.348,0.344,0.344,0),Vector4(0.581,0.144,0.144,0),
		Vector4(0.75,0.144,0.144,0)],Color("a3ebea"),12)
	_drum(self,base+UP*0.744,0.181,0.042,SILVER)
	_drum(self,base+UP*0.793,0.119,0.063,PLANK)
	_tool = _joint("Bubbles",base)
	for i in 3:
		_mesh.bulb(_tool,Vector3((i-1)*0.056,0.092*(1-i%2),0.229-i*0.012),
			Vector3.ONE*(0.049+i*0.014),Color("e4ffb2"))
	var stand := Vector3(0.456,0.931,-0.182)
	_drum(self,stand,0.047,0.93,STEEL)
	_mesh.block(self,stand+Vector3(-0.122,0.281,0),Vector3(0.288,0.049,0.055),STEEL)
	_wheel = _joint("Sample", Vector3(0.222,1.212,-0.182))
	_drum(_wheel,Vector3.ZERO,0.089,0.199,BRASS,FRONT)
	_drum(_wheel,Vector3(0,-0.109,0.093),0.075,0.291,SILVER)
	_mesh.bulb(_wheel,Vector3(0,-0.243,0.093),Vector3.ONE*0.199,Color("b060d7"))
	for z in [0.047,0.215]:
		_mesh.block(self,Vector3(0.301,0.577,z),Vector3(0.533,0.122,0.028),WALNUT)
	for i in 4:
		var vial := Vector3(0.109+i*0.128,0.663,0.131)
		_drum(self,vial,0.088,0.236,[RED,BRASS,GREEN,BLUE][i])
		_drum(self,vial+UP*0.126,0.095,0.029,CREAM)


func _spa() -> void:
	const WATER := Color("41cacc")
	const FOAM := Color("ceffff")
	const OAK := Color("d18c47")
	const CANARY := Color("ffca23")
	var tub := Vector3(-0.276,0,0.208)
	# A stave tub with two iron bands and a warm water surface below its rim.
	_mesh.loft(self,tub,[Vector4(0,1.28,0.971,0),Vector4(0.551,1.429,1.134,0)],OAK,12)
	for y in [0.098,0.403,0.535]:
		_mesh.loft(self,tub+UP*y,[Vector4(-0.034,1.336+y*0.27,1.023+y*0.3,0),
			Vector4(0.034,1.352+y*0.27,1.041+y*0.3,0)],STEEL if y<0.5 else PLANK,12)
	_mesh.loft(self,tub,[Vector4(0.56,1.362,1.065,0),Vector4(0.573,1.362,1.065,0)],WATER,12)
	for z in [0.122,0.184,0.233]:
		_mesh.block(self,tub+Vector3(-0.304+z*0.41,0.575,z),Vector3(0.329-z,0.004,0.021),FOAM)
	for i in 11:
		var angle := i*TAU/11
		var bubble := tub+Vector3(sin(angle)*0.589,0.575,cos(angle)*0.454)
		_mesh.bulb(self,bubble,Vector3.ONE*(0.05+0.028*(i%3)),FOAM)
	_tool = _joint("Bath duck",tub+Vector3(0.153,0.498,0.128))
	_tool.rotation.y = -0.56
	_mesh.bulb(_tool,UP*0.117,Vector3(0.189,0.132,0.223),CANARY)
	_mesh.bulb(_tool,Vector3(0,0.203,0.051),Vector3.ONE*0.146,CANARY)
	_mesh.bulb(_tool,Vector3(0,0.189,0.126),Vector3(0.094,0.034,0.091),RED)
	for side in [-1,1]:
		_mesh.bulb(_tool,Vector3(side*0.038,0.221,0.109),Vector3.ONE*0.022,INK)
	# A copper hot-water boiler with a wobbling dial and a return pipe.
	var boiler := Vector3(0.789,0,0.052)
	_drum(self,boiler+UP*0.16,0.49,0.32,STEEL)
	_drum(self,boiler+UP*0.596,0.474,0.552,COPPER)
	for y in [0.329,0.85]:
		_drum(self,boiler+UP*y,0.502,0.048,BRASS)
	_mesh.bulb(self,boiler+UP*0.874,Vector3(0.465,0.281,0.465),COPPER)
	_drum(self,boiler+UP*1.099,0.136,0.215,STEEL)
	_drum(self,boiler+UP*1.221,0.194,0.045,INK)
	var gauge := boiler+Vector3(0,0.658,0.232)
	_drum(self,gauge,0.236,0.081,STEEL,FRONT)
	_drum(self,gauge+FRONT*0.044,0.182,0.015,CREAM,FRONT)
	_wheel = _joint("Thermometer",gauge+FRONT*0.057)
	_mesh.block(_wheel,UP*0.034,Vector3(0.015,0.089,0.015),RED)
	_mesh.block(self,boiler+Vector3(0,0.16,0.238),Vector3(0.246,0.169,0.035),INK)
	_power = _joint("Hot",boiler+Vector3(0,0.16,0.257))
	_mesh.block(_power,Vector3.ZERO,Vector3(0.193,0.103,0.019),Color("ff862a"))
	var elbow := Vector3(0.17,0.783,0.052)
	_pipe(boiler+UP*0.783,elbow,0.061,BRASS)
	_pipe(elbow,elbow-UP*0.135,0.061,BRASS)
	for i in 3:
		var puff := Node3D.new()
		_power.add_child(puff)
		puff.position = tub+Vector3(-0.414+i*0.36,0.612,-0.091*(i%2))-_power.position
		_mesh.bulb(puff,Vector3.ZERO,Vector3(0.139,0.109,0.139),FOAM)
		_mesh.bulb(puff,Vector3(0.059,0.042,0),Vector3.ONE*0.091,FOAM)
		_puffs.append(puff)


# Blue down-arrow for ingredients, green up-arrow for finished goods.
func _tray(side: int) -> Node3D:
	var at := Vector3(side*TRAY_X,0,TRAY_Z)
	var tint := BLUE if side<0 else GREEN
	_mesh.block(self,at+UP*0.105,Vector3(0.405,0.21,0.418),STEEL)
	_mesh.block(self,at+UP*0.209,Vector3(0.509,0.098,0.502),INK)
	for signum in [-1,1]:
		var end: Vector3 = at+FRONT*signum*0.218
		_mesh.block(self,end+UP*0.37,Vector3(0.488,0.302,0.047),PLANK)
		_mesh.block(self,end+UP*0.497,Vector3(0.526,0.078,0.085),tint)
		end = at+Vector3.RIGHT*signum*0.22
		_mesh.block(self,end+UP*0.37,Vector3(0.047,0.302,0.411),PLANK)
		_mesh.block(self,end+UP*0.497,Vector3(0.084,0.078,0.354),tint)
	var badge := at+Vector3(0,0.37,0.249)
	_mesh.block(self,badge,Vector3(0.224,0.214,0.026),tint)
	_mesh.block(self,badge+FRONT*0.019,Vector3(0.035,0.141,0.014),CREAM)
	for dx in [-1,1]:
		_mesh.block(self,badge+Vector3(0.029*dx,side*0.032,0.019),
			Vector3(0.033,0.094,0.015),CREAM,Vector3(0,0,side*dx*0.82))
	var contents := _joint("Ingredients" if side<0 else "Output",at+UP*0.5)
	_mesh.parcel(contents,Vector3.ZERO)
	return contents


func _bin() -> void:
	# Open slatted crate with steel corner straps and crossed timber bracing.
	const PINE := Color("e7a45b")
	_mesh.block(self,UP*0.155,Vector3(1.59,0.175,0.681),WALNUT)
	for i in 4:
		var y := 0.297+0.154*i
		var stain := PLANK if i%2 else PLANK.lightened(0.11)
		for side in [-1,1]:
			_mesh.block(self,Vector3(0,y,side*0.32),Vector3(1.604,0.147,0.058),stain)
			_mesh.block(self,Vector3(side*0.765,y,0),Vector3(0.066,0.147,0.62),stain)
	for side in [-1,1]:
		for z in [-0.31,0.313]:
			_mesh.block(self,Vector3(0.731*side,0.442,z),Vector3(0.115,0.882,0.116),STEEL)
			for y in [0.153,0.84]:
				_mesh.block(self,Vector3(0.731*side,y,z),Vector3(0.198,0.139,0.144),INK)
		for y in [0.149,0.84]:
			_mesh.block(self,Vector3(0,y,side*0.324),Vector3(1.578,0.108,0.11),PINE)
			_mesh.block(self,Vector3(side*0.772,y,0),Vector3(0.093,0.108,0.608),PINE)
			_drum(self,Vector3(0.733*side,y,0.392),0.056,0.026,BRASS,FRONT)
		_mesh.block(self,Vector3(0,0.499,0.366),Vector3(1.373,0.082,0.032),PINE,FRONT*side*0.425)
	_mesh.block(self,Vector3(0,0.497,0.395),Vector3(0.364,0.212,0.03),WALNUT)
	_mesh.block(self,Vector3(0,0.497,0.413),Vector3(0.301,0.146,0.014),CREAM)
	for i in 2:
		_mesh.block(self,Vector3(0,0.526-0.052*i,0.422),Vector3(0.207-0.072*i,0.019,0.006),INK)
	_input = _joint("Stored packages",UP*0.829)
	for i in 4:
		_mesh.parcel(_input,Vector3(0.328*(i-1.5),0.037*(i%3),0.081 if i%2==0 else -0.062))


func _boiler() -> void:
	# Riveted upright copper boiler with a flared chimney, firebox and steam line.
	const BASE := Vector3(0,0,0.119)
	_mesh.loft(self,BASE,[Vector4(0,1.015,0.907,0), Vector4(0.085,1.015,0.907,0),
		Vector4(0.16,0.883,0.774,0),Vector4(0.446,0.883,0.774,0)],STEEL,12)
	_mesh.loft(self,BASE,[Vector4(0.46,0.817,0.806,0),Vector4(1.242,0.817,0.806,0),
		Vector4(1.364,0.699,0.678,0),Vector4(1.439,0.354,0.354,0)],COPPER,12)
	for y in [0.457,0.632,1.216]:
		_drum(self,BASE+UP*y,0.873,0.083,INK if y<0.5 else STEEL)
		for i in range(-2,3):
			var stud := Vector3(0,y,0.435).rotated(UP,i*TAU/12)
			_mesh.bulb(self,BASE+stud,Vector3.ONE*0.049,BRASS)
	_drum(self,BASE+UP*1.444,0.368,0.095,BRASS)
	var firebox := BASE+Vector3(0,0.252,0.379)
	_mesh.block(self,firebox,Vector3(0.538,0.317,0.121),INK)
	_power = _joint("Embers",firebox+FRONT*0.064)
	_mesh.block(_power,Vector3.ZERO,Vector3(0.464,0.248,0.012),Color("ff5022"))
	_mesh.block(_power,Vector3(0,-0.043,0.008),Vector3(0.452,0.159,0.009),BRASS)
	for i in range(-2,3):
		_mesh.block(self,firebox+Vector3(0.087*i,0,0.084),Vector3(0.032,0.298,0.034),STEEL)
	# Load gauge with a red sector beyond the supply limit.
	var dial := BASE+Vector3(0,0.926,0.418)
	_drum(self,dial,0.468,0.142,INK,FRONT)
	_drum(self,dial+FRONT*0.075,0.433,0.042,BRASS,FRONT)
	_drum(self,dial+FRONT*0.099,0.369,0.019,CREAM,FRONT)
	for i in range(-4,5):
		var angle := i*0.34
		_mesh.block(self,dial+Vector3(0,0.147,0.111).rotated(FRONT,angle),
			Vector3(0.019,0.036,0.008),RED if i<=-3 else INK,FRONT*angle)
	_wheel = _joint("Steam pressure",dial+FRONT*0.122)
	_mesh.block(_wheel,UP*0.055,Vector3(0.026,0.162,0.017),RED)
	_drum(_wheel,Vector3.ZERO,0.058,0.043,INK,FRONT)
	var chimney := Vector3(-0.562,0,0.095)
	_pipe(BASE+UP*0.312,chimney+UP*0.312,0.188,INK)
	_mesh.loft(self,chimney,[Vector4(0.31,0.188,0.188,0), Vector4(1.292,0.188,0.188,0),
		Vector4(1.473,0.284,0.284,0)],STEEL,12)
	_drum(self,chimney+UP*1.47,0.312,0.086,BRASS)
	_drum(self,chimney+UP*1.514,0.254,0.017,INK)
	for i in 3:
		var puff := _joint("Steam%d"%i,chimney+UP*1.52)
		_mesh.bulb(puff,Vector3.ZERO,Vector3.ONE*(0.142+i*0.019),Color("d4e8ec"))
		_puffs.append(puff)
	var tap := Vector3(0.559,0.715,0.192)
	_pipe(BASE+UP*0.315,tap-UP*0.4,0.09,BRASS)
	_pipe(tap-UP*0.4,tap+UP*0.372,0.09,BRASS)
	_pipe(tap+UP*0.372,BASE+UP*1.087,0.09,BRASS)
	_drum(self,tap,0.146,0.17,STEEL)
	_drum(self,tap+FRONT*0.079,0.064,0.151,INK,FRONT)
	_mesh.block(self,tap+FRONT*0.153,Vector3(0.239,0.061,0.046),RED,FRONT*0.33)
	_drum(self,tap+FRONT*0.18,0.064,0.034,BRASS,FRONT)


func _transmission() -> void:
	_drive = _joint("Transmission",Vector3.ZERO)
	# Rigid steel post behind the work surface supports both rotating shafts.
	const HUB := Vector3(0,1.82,0)
	_mesh.block(_drive,Vector3(0,0.958,-0.294),Vector3(0.121,1.764,0.105),STEEL)
	_mesh.block(_drive,HUB+FRONT*-0.105,Vector3(0.189,0.212,0.471),STEEL)
	_drum(_drive,HUB+UP*0.194,0.102,0.242,SILVER)
	_pulley = Node3D.new()
	_pulley.name = "Pulley"
	_drive.add_child(_pulley)
	_pulley.position = UP*PULLEY_HEIGHT
	_drum(_pulley,Vector3.ZERO,PULLEY_RADIUS*2.0,0.191,INK)
	for y in [-0.039,0.039,0.117]:
		_drum(_pulley,UP*y,0.268,0.023,COPPER)
	_drum(_pulley,UP*0.136,0.088,0.023,BRASS)
	_cog = Node3D.new()
	_cog.name = "Brass cog"
	_drive.add_child(_cog)
	_cog.position = HUB+FRONT*0.175
	_drum(_cog,Vector3.ZERO,0.443,0.116,BRASS,FRONT)
	for i in 10:
		var angle := i*TAU/10
		_mesh.block(_cog,(UP*0.241).rotated(FRONT,angle),Vector3(0.081,0.086,0.114),BRASS,FRONT*angle)
	_drum(_cog,FRONT*0.059,0.344,0.015,COPPER,FRONT)
	_drum(_cog,FRONT*0.069,0.293,0.013,INK,FRONT)
	for i in 3:
		_mesh.block(_cog,FRONT*0.076,Vector3(0.309,0.036,0.021),BRASS,FRONT*i*PI/3)
	_drum(_cog,FRONT*0.095,0.129,0.047,COPPER,FRONT)
	_drum(_cog,FRONT*0.126,0.081,0.031,SILVER,FRONT)
	_drum(_cog,Vector3(0,0.194,0.063),0.035,0.021,RED,FRONT)
	if kind not in ["bin","boiler"]:
		# The mode lever tips toward the running gear on automatic benches.
		var panel := HUB+Vector3(0.386,-0.117,-0.083)
		_mesh.block(_drive,panel+Vector3.LEFT*0.188,Vector3(0.478,0.118,0.136),STEEL)
		_mesh.block(_drive,panel,Vector3(0.231,0.184,0.15),INK)
		_clutch = Node3D.new()
		_clutch.name = "Clutch"
		_drive.add_child(_clutch)
		_clutch.position = panel+FRONT*0.092
		_drum(_clutch,Vector3.ZERO,0.099,0.041,BRASS,FRONT)
		_drum(_clutch,UP*0.102,0.033,0.192,SILVER)
		_mesh.bulb(_clutch,UP*0.203,Vector3.ONE*0.111,RED)
