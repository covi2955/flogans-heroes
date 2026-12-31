extends RefCounted
## The wreckage is built once, in the intact site's local coordinates. Both
## cover and art hang off the same switchable parent. All solid debris goes
## into the world's existing per-shape instance batches.
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SOOT := Color("342e32")
const ASH := Color("645851")
const CONCRETE := Color("969583")
const IRON := Color("36404a")
const RUST := Color("974630")
const TIN := Color("7b9193")
const OLIVE := Color("667249")
const SAND := Color("ad8b59")
const RED := Color("bd4830")
const BURNT := Color("67392d")
var w
var n: Node3D
var rng := RandomNumberGenerator.new()


func _init(world: Node3D, ruins: Node3D) -> void:
	w = world
	n = ruins
	rng.seed = n.name.hash()


# An uneven edge of soot extends beyond the scorched concrete. The two
# opposing rubble piles leave an escape route through the original doorway.
func building(id: String, size: Vector2) -> void:
	w._box(n, UP * 0.019, Vector3(size.x, 0.038, size.y), ASH)
	_blast_scars(size)
	for side: int in [-1, 1]:
		var heap := Vector3(size.x * side * 0.30, 0, size.y * 0.044)
		var width := size.x * 0.28
		w._solid(n, heap + UP * 0.65, Vector3(width, 1.30, size.y * 0.49))
		w._shape(n, "pole", heap, Vector3(width * 1.63, 0.099, size.y * 0.86),
			SOOT, Basis(UP, 0.19 * side))
		_rubble(heap, width, size.y * 0.48)
		for i in 14:
			var at := heap + Vector3(rng.randf_range(-0.62, 0.74) * width * side, 0, (i - 6) * size.y / 11)
			var scale := rng.randf_range(0.12, 0.42)
			w._shape(n, "rock", at, Vector3(scale * 1.4, scale, scale), ASH if i % 3 else SOOT)
	match id:
		"hangar": _hangar()
		"bunker": _bunker()
		"depot": _depot()


# The scorching and small splinters are walkable. Keep the larger
# clearance of the hangar taxiway but scatter debris across it too.
func _blast_scars(size: Vector2) -> void:
	var center := Vector3(-size.x * 0.06, 0, size.y * 0.23)
	w._shape(n, "pole", center, Vector3(size.x * 0.59, 0.134, size.y * 0.48), SOOT)
	for i in 18:
		var yaw := Basis(UP, (i + rng.randf() * 0.73) * TAU / 18.0)
		var ray := yaw * Z
		var reach := (0.32 + rng.randf() * 0.3) * size.y
		var end := center + ray * reach
		w._box(n, center + ray * reach * 0.5, Vector3(rng.randf_range(0.23, 0.62),
			0.100 + i * 0.001, reach), SOOT, yaw)
		var tilt := yaw * Basis(UP, rng.randf_range(-0.58, 0.58)) * Basis(X, rng.randf_range(-0.24, 0.24))
		if i % 3 == 0:
			w._box(n, end - ray * 0.49, Vector3(0.28, 0.15, 1.55), BURNT, tilt)
		else:
			var at := end + ray * rng.randf_range(-1.42, 0.16)
			w._box(n, at, Vector3(0.39, 0.31, 0.54), ASH if i % 2 else IRON, tilt)
			w._shape(n, "rock", at + ray * 0.47, Vector3(0.23, 0.32, 0.36), IRON, tilt)


func _rubble(center: Vector3, width: float, depth: float) -> void:
	var colors := [SOOT, ASH, IRON, CONCRETE, BURNT, ASH]
	var columns := ceili(width)
	var rows := ceili(depth)
	for i in columns:
		for j in rows:
			var x := (i + rng.randf_range(0.22, 0.78)) / columns - 0.5
			var z := (j + rng.randf_range(0.22, 0.78)) / rows - 0.5
			var h := (1.65 - x * x * 2.1 - z * z * 2.8) * rng.randf_range(0.74, 1.25)
			var at := center + Vector3(x * width, h * 0.4, z * depth)
			var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4),
				rng.randf_range(-1, 1), rng.randf_range(-0.55, 0.55)))
			w._shape(n, "rock", at, Vector3(1.87, h, 1.52), colors[rng.randi() % colors.size()], tilt)
			if (i + j) % 2 == 0:
				w._box(n, at + UP * h * 0.38, Vector3(1.4, 0.37, 0.95), ASH, tilt)


# Build up a broken wall from a height profile. Cracked caps and bent
# lengths of reinforcing steel break up the seams between standing sections.
func _wall(start: Vector3, step: Vector3, heights: Array, tint: Color) -> void:
	var span := step.abs()
	var size := span + (X + Z - span.normalized()) * 0.55
	for i in heights.size():
		var h: float = heights[i]
		var foot := start + step * (i + 0.5)
		w._solid(n, foot + UP * h * 0.5, size + UP * h)
		w._box(n, foot + UP * h * 0.5, size + UP * h, tint.darkened(rng.randf_range(0.02, 0.25)))
		var top := foot + UP * h
		w._box(n, top, size * 1.09 + UP * 0.23, SOOT,
			Basis(UP.cross(step).normalized(), rng.randf_range(-0.19, 0.19)))
		if i % 2:
			var bend := top + UP * rng.randf_range(0.33, 0.7)
			w._line(n, top, bend, 0.066, IRON)
			w._line(n, bend, bend - step * 0.26 + UP * 0.24, 0.066, RUST)


# Fracture lines wind across the tilted top and down the broken face.
func _slab(pos: Vector3, size: Vector3, tilt: Basis) -> void:
	var slab: StaticBody3D = w._solid(n, pos, size)
	slab.basis = tilt
	w._box(n, pos, size, CONCRETE.darkened(0.17), tilt)
	w._box(n, pos - tilt * UP * size.y * 0.41,
		Vector3(size.x + 0.08, 0.18, size.z + 0.06), SOOT, tilt)
	var edge := size * 0.5
	for side: int in [-1, 1]:
		var point := Vector3(side * edge.x * 0.58, edge.y, edge.z)
		var prev := pos + tilt * point
		w._line(n, prev, prev + tilt * Vector3(0.17, -size.y, 0), 0.083, SOOT)
		for i in 4:
			point += Vector3(side * (0.28 if i % 2 else -0.52), 0, -0.64)
			var next := pos + tilt * point
			w._line(n, prev, next, 0.086, SOOT)
			if i == 1:
				w._line(n, next, next + tilt * Vector3(side * 0.77, 0, -0.43), 0.058, ASH)
			prev = next
		var chip := pos + tilt * Vector3(side * edge.x, edge.y, edge.z - 0.49)
		w._box(n, chip, Vector3(0.45, 0.24, 0.69), ASH, tilt * Basis(Z, side * -0.61))


func _depot() -> void:
	_wall(Vector3(-6, 0, -3.82), X, [3.5, 3.48, 2.7, 1.6, 1.15], CONCRETE)
	_wall(Vector3(6, 0, -3.82), -X, [2.4, 1.8, 1.9, 1.46, 0.66], CONCRETE)
	_wall(Vector3(-5.75, 0, -3.5), Z, [3.45, 3.6, 3.29, 2.51, 1.09], CONCRETE)
	_wall(Vector3(5.75, 0, -3.5), Z, [2.29, 2.3, 1.3, 0.7], CONCRETE)
	# Half the loading bay roof hangs from a corner. The opposite slab
	# has pancaked into its stack of crates, carrying the sandbags down.
	var slab := Vector3(-4.15, 3.15, -1.2)
	var lean := Basis(Z, -0.32) * Basis(X, 0.11)
	_slab(slab, Vector3(4.53, 0.49, 5.87), lean)
	for i in 4:
		var edge := slab + lean * Vector3(2.1, 0.03, -2.18 + 1.35 * i)
		w._line(n, edge, edge + Vector3(0.8, -0.49 - i * 0.13, 0.17), 0.084, RUST)
		w._shape(n, "rock", slab + lean * Vector3(i - 1.53, 0.36, 1.99),
			Vector3(1.21, 0.38, 0.77), SAND, lean)
	_slab(Vector3(3.68, 1.54, 0.48), Vector3(3.67, 0.49, 3.3),
		Basis(Z, 0.55) * Basis(X, 0.19))
	w._crate(n, Vector3(3.66, 0, 2.6), OLIVE)
	w._crate(n, Vector3(-4.88, 0, 2.11), OLIVE)
	for i in 5:
		var pos := Vector3(4.65 + 0.12 * i, 0.16 + i * 0.22, 2.89 - i * 0.28)
		w._box(n, pos, Vector3(1.21, 0.14, 0.61), SAND if i % 2 else BURNT, Basis(Z, i * -0.31))
	var post := Vector3(2.12, 0, 3.95)
	var tilt := Basis(Z, -0.33)
	w._box(n, post + tilt * UP * 1.38, Vector3(0.28, 2.76, 0.28), IRON, tilt)
	for i in 7:
		w._box(n, post + tilt * UP * (0.21 + 0.35 * i) + Z * 0.15,
			Vector3(0.31, 0.16, 0.06), w.GOLD, Basis(Z, 0.28))
	var sign_face: Node3D = w._group(n, Vector3(-3.74, 0.83, 3.06))
	sign_face.rotation = Vector3(-0.28, 0, -0.31)
	w._plaque(sign_face, Vector3.ZERO, "MILITARY DEPOT", 0.39, BURNT)
	_fire(Vector3(-3, 1.05, 1.56))
	_fire(Vector3(5.2, 1.3, -1.45))


func _bunker() -> void:
	var green := Color("52675d")
	_wall(Vector3(-4.7, 0, -3.85), X * 0.9, [2.63, 2.55, 1.82, 1.63], green)
	_wall(Vector3(4.7, 0, -3.85), -X * 0.9, [1.6, 1.04, 1.41, 0.76], green)
	_wall(Vector3(-4.38, 0, -3.51), Z, [2.62, 2.58, 2.24, 1.67], green)
	_wall(Vector3(4.38, 0, -3.51), Z, [1.73, 1.2, 0.81], green)
	# A broken radio tower, still striped in the camp's warning colours.
	var a := Vector3(-3.62, 2.21, -2.6)
	var b := Vector3(-2.55, 4.81, -2.02)
	var c := Vector3(3.46, 1.28, -1.24)
	for side: int in [-1, 1]:
		w._line(n, a + X * side, b + X * 0.6 * side, 0.21, IRON)
		w._line(n, b + UP * 0.6 * side, c + UP * 0.26 * side, 0.17, IRON)
		w._line(n, b + X * 0.6 * side, b + UP * 0.6 * side, 0.17, RUST)
	w._line(n, a - X, b + X * 0.6, 0.16, w.CANVAS)
	w._line(n, a + X, b - X * 0.6, 0.16, RED)
	for i in 5:
		var start := (b + UP * 0.6).lerp(c + UP * 0.26, i / 5.0)
		var end := (b - UP * 0.6).lerp(c - UP * 0.26, (i + 1) / 5.0)
		w._line(n, start, end, 0.15, w.CANVAS if i % 2 else RED)
	for i in 3:
		var mast := b.lerp(c, 0.69 + i * 0.14)
		var d := Vector3(0.63, 1.17 - i * 0.24, i * 0.42 - 0.45)
		w._line(n, mast - d, mast + d, 0.125, IRON)
	# Offset slabs and one surviving shutter make the old embrasure readable.
	var roof := Vector3(-3.24, 1.95, 0.4)
	_slab(roof, Vector3(3.88, 0.62, 7.05), Basis(X, 0.31) * Basis(Z, -0.19))
	var face: Node3D = w._group(n, Vector3(-3.27, 0.95, 3.98))
	face.rotation = Vector3(-0.35, 0.1, -0.16)
	w._plaque(face, Vector3.ZERO, "SIGNALS BUNKER", 0.32, w.BLUE)
	var slit := Vector3(3.11, 1.11, 3.41)
	var roll := Basis(Z, 0.26)
	for row in 2:
		var loc := slit + roll * UP * (row - 0.5)
		w._box(n, loc, Vector3(3.22, 0.68, 0.85), green if not row else CONCRETE, roll)
	w._solid(n, slit, Vector3(3.04, 1.83, 0.86))
	for i in 4:
		w._box(n, slit + roll * X * (i - 1.5), Vector3(0.18, 0.53, 0.61), IRON, roll)
	for i in 4:
		var at := Vector3(i - 4.37, 0.19, 4.25 + rng.randf_range(-0.42, 0.26))
		w._shape(n, "rock", at, Vector3(1.28, 0.47, 0.87), SAND, Basis(UP, i * 0.45))
	_fire(Vector3(2.81, 1.27, 1.61))
	_fire(Vector3(-2.13, 1.36, -0.89))


func _hangar() -> void:
	_wall(Vector3(-16, 0, -7.5), X * 1.8, [5.1, 4.9, 4.1, 3.25, 2.7, 1.41, 1.14], TIN)
	_wall(Vector3(16, 0, -7.5), -X * 1.8, [2.9, 2, 1.4, 1.43, 1.1, 0.8], TIN)
	_wall(Vector3(-16, 0, -7.18), Z * 2.0, [5.1, 5.1, 4.45, 3.66, 2.52], TIN)
	_wall(Vector3(16, 0, -7.18), Z * 2.0, [3.08, 2.65, 2.1, 1.11], TIN)
	# Echo the original barrel roof, with progressively more missing bays
	# towards the blast. Keep a clear path under the surviving arch.
	for i in 5:
		var t := i * PI / 16
		var a := Vector3(-16.24 * cos(t), 5.18 + 5.37 * sin(t), -7.6)
		var b := Vector3(-16.24 * cos(t + PI / 16), 5.18 + 5.37 * sin(t + PI / 16), -7.6)
		var depth := 5.15 - i * 0.92 + (i % 2) * 0.67
		w._line(n, a + Z * depth * 0.5, b + Z * depth * 0.5, 0.22, OLIVE, depth)
		w._line(n, a, b, 0.41, IRON)
		w._line(n, a + Z * 3.84, b + Z * 3.84, 0.38, IRON)
		w._line(n, a, a + Z * (depth + 0.55), 0.17, TIN)
	var bend := Vector3(-9.02, 9.67, -3.76)
	w._line(n, bend, Vector3(-6.2, 8.49, -3.15), 0.37, RUST)
	w._line(n, bend, Vector3(-10, 1.31, -1.01), 0.24, IRON)
	for i in 3:
		var root := Vector3(15.82 - i * 0.37, 0, -6.7 + i * 3.2)
		var top := root + Vector3(-0.36 - i * 0.95, 6.12 - i * 1.03, 0.15)
		var tip := top + Vector3(-5.72, -0.4 - i * 0.52, 1.15)
		w._line(n, root, top, 0.42, IRON)
		w._line(n, top, tip, 0.44, IRON)
		w._line(n, tip, tip + Vector3(-2.88, 1.36 - tip.y, 0.11), 0.41, RUST)
		w._line(n, top - UP * 2, top.lerp(tip, 0.5), 0.18, RUST)
	for side: int in [-1, 1]:
		var roof := Vector3(side * 11.19, 1.79, -0.72)
		var roll := Basis(Z, 0.36 * side) * Basis(X, 0.26)
		w._box(n, roof, Vector3(7.35, 0.19, 5.09), OLIVE, roll)
		for i in 6:
			var rib := roof + roll * Vector3(i * 1.28 - 3.27, 0.16, 0.11)
			w._box(n, rib, Vector3(0.13, 0.18, 5.44), IRON, roll)
		_fire(Vector3(side * 10.67, 1.27, 2.95), 1.32)
	# The left-hand plane lost its nose. The other's prop is skewed and
	# partly buried. Keep their original tail colours so the loss reads.
	var tail := Vector3(-8.68, 1.56, 2.87)
	var tilt := Basis(Z, -0.43) * Basis(X, 0.45)
	w._shape(n, "rock", tail, Vector3(1.23, 3.97, 1.22), OLIVE, tilt)
	w._box(n, tail + tilt * UP * 1.56, Vector3(3.77, 1.05, 0.18), TIN, tilt)
	w._box(n, tail + tilt * Vector3(0, 1.6, 0.68), Vector3(0.25, 1.18, 1.59), RED, tilt)
	var hub := Vector3(7.58, 1.29, 5.62)
	var axis := Basis(UP, -0.48) * Basis(X, 1.38)
	var nose: StaticBody3D = w._solid(n, hub - axis * UP * 1.33, Vector3(1.43, 2.65, 1.45))
	nose.basis = axis
	w._shape(n, "pole", hub - axis * UP * 1.53, Vector3(1.61, 2.46, 1.63), OLIVE, axis)
	w._shape(n, "pole", hub - axis * UP * 0.42, Vector3(1.69, 0.56, 1.69), w.GOLD, axis)
	w._shape(n, "rock", hub + axis * UP * 0.11, Vector3(0.69, 0.67, 0.69), IRON, axis)
	for i in 3:
		var blade := axis * Basis(UP, i * TAU / 3 + 0.16)
		w._box(n, hub + blade * X * 0.78, Vector3(1.38, 0.16, 0.24), SOOT, blade)
		w._box(n, hub + blade * X * 1.51, Vector3(0.18, 0.17, 0.25), w.GOLD, blade)
	var wing: StaticBody3D = w._solid(n, Vector3(10.77, 0.92, 5.71), Vector3(6.87, 0.25, 1.44))
	wing.basis = Basis(Z, -0.27)
	w._box(n, wing.position, Vector3(6.87, 0.25, 1.44), TIN, wing.basis)
	var wheel := Vector3(-5.41, 0.37, 6.02)
	var axle := Basis(X, 1.06)
	w._shape(n, "pole", wheel, Vector3(1.03, 0.54, 1.03), SOOT, axle)
	w._shape(n, "pole", wheel, Vector3(0.41, 0.59, 0.41), TIN, axle)
	w._line(n, wheel, wheel - axle * UP * 2.74, 0.17, IRON)
	var sign_face: Node3D = w._group(n, Vector3(-10.3, 0.89, 5.17))
	sign_face.rotation = Vector3(-0.22, -0.16, -0.2)
	w._plaque(sign_face, Vector3.ZERO, "AIRFIELD    /    03", 0.53, w.BLUE)


func bridge() -> void:
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var base := Vector3(side * 2.92, 0, end * 6.88)
			var corner := base + Vector3(side * 0.11, 2.72 + 0.58 * side * end, 0)
			var rail := Vector3(side * 2.68, 0.21, end * 2.32)
			var joint := corner.lerp(rail, 0.52) + UP * (0.29 + end * 0.33)
			w._solid(n, base + UP * 0.89, Vector3(0.36, 1.8, 0.35))
			w._line(n, base, corner, 0.29, RED)
			w._line(n, corner, joint, 0.26, RUST)
			w._line(n, joint, rail, 0.24, SOOT)
			w._line(n, base + UP * 0.29, rail, 0.22, RUST)
			w._line(n, base + UP * 0.29, joint, 0.17, IRON)
			w._line(n, base + UP * 1.11, rail + UP * 0.17, 0.15, RED)
			w._box(n, joint, Vector3(0.39, 0.45, 0.47), BURNT, Basis(X, end * 0.53))
			for i in 4:
				var plank := Vector3(side * (0.39 + i * 0.72), 0.1, end * rng.randf_range(3.86, 4.57))
				var tilt := Basis(X, rng.randf_range(-0.58, 0.62)) * Basis(UP, i * -0.06)
				w._box(n, plank, Vector3(0.68, 0.15, 1.79), ASH if i % 2 else BURNT, tilt)
	# The highest crossbeam falls to the north of the charge. A player
	# who planted it has a clear route off the southern end of the deck.
	var girder := -Z * 1.9
	w._solid(n, girder + UP * 1.11, Vector3(6.06, 2.22, 1.67))
	var slope := Basis(Z, -0.28) * Basis(UP, -0.07)
	for i in 2:
		var offset := girder + Vector3(-0.2, 1.41, 0.39 - i * 1.11)
		w._box(n, offset, Vector3(6.79, 0.29, 0.31), RUST if i else RED, slope)
		w._box(n, offset - UP * 1.03, Vector3(6.44, 0.32, 0.33), BURNT)
		for j in 4:
			var foot := offset + Vector3(j * 1.52 - 2.21, -1.03, 0)
			var top := offset + slope * X * (j * 1.52 - 2.89)
			w._line(n, foot, top, 0.24, IRON)
			w._line(n, foot, top + slope * X * 1.52, 0.17, RED)
	for i in 11:
		var at := Vector3(rng.randf_range(-4.88, 4.11), 0.13, rng.randf_range(-2.84, -0.96))
		w._box(n, at, Vector3(1.64, 0.19, 0.35), ASH if i % 2 else SAND,
			Basis(UP, i * 0.73) * Basis(Z, rng.randf_range(-0.6, 0.6)))
	var plate: Node3D = w._group(n, Vector3(-0.86, 1.47, -1.27))
	plate.rotation = Vector3(-0.17, -0.07, -0.28)
	w._plaque(plate, Vector3.ZERO, "EAST BRIDGE", 0.46, w.BLUE)
	_fire(Vector3(-1.68, 1.68, -1.63), 0.83)


# Warm cores, rising cinders, then cooling smoke. World.update_targets
# toggles emitters on damage, save restore, and the midnight rebuild.
func _fire(pos: Vector3, size := 1.0) -> void:
	for mode in ["smoke", "flame", "embers"]:
		var smoke: bool = mode == "smoke"
		var sparks: bool = mode == "embers"
		var fx := CPUParticles3D.new()
		fx.emitting = false
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.amount = 19 if smoke else 23
		fx.lifetime = 4.5 if smoke else (1.85 if sparks else 0.66)
		fx.direction = UP
		fx.gravity = Vector3(0.45, 0.22, 0.18)
		fx.spread = 8.0 if smoke else 21.0
		fx.initial_velocity_min = 1.33
		fx.initial_velocity_max = 3.6 if sparks else 1.96
		fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		fx.emission_box_extents = Vector3(0.38, 0.13, 0.33) * size
		fx.scale_amount_min = (1.24 if smoke else (0.069 if sparks else 0.51)) * size
		fx.scale_amount_max = fx.scale_amount_min * 1.46
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.35 if smoke else 0.72))
		curve.add_point(Vector2(0.54 if smoke else 0.24, 1))
		curve.add_point(Vector2(1, 0))
		fx.scale_amount_curve = curve
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color("35333c"), Color("5c5d61"), Color("979595")] if smoke else
			[Color("ffda59"), Color("ff8620"), Color("d9391d")])
		ramp.offsets = PackedFloat32Array([0, 0.52, 1])
		fx.color_ramp = ramp
		var puff := SphereMesh.new()
		puff.radial_segments = 6
		puff.rings = 2
		puff.height = 0.87 if smoke else 1.65
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		if not smoke:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = mat
		fx.mesh = puff
		n.add_child(fx)
		fx.position = pos + UP * (0.85 if smoke else -0.16) * size
