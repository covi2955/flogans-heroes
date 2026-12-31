extends RefCounted
## Landmarks beyond the wire. Share the existing camp palette and draw batches.
const Region = preload("res://region.gd")
const Gear = preload("res://gear.gd")
const UP := Vector3.UP
const OUT := Vector3.BACK
const RIGHT := Vector3.RIGHT
const TIN := Color("7f9596")
const OLIVE := Color("66744d")
const GLASS := Color("85cdce")
const CONCRETE := Color("949786")
const HAY := Color("e9ac38")
var w
var detail := Gear.new()


func build(world: Node3D) -> void:
	w = world
	_motor_pool()
	_airport()
	_depot()
	_farm()
	for at: Vector3 in Region.SIGNS:
		_signpost(at, Region.SIGNS[at])
	detail.finish()


func _structure(parent: Node3D, center: Vector3, size: Vector3, tint: Color) -> void:
	w._box(parent, center, size, tint)
	w._solid(parent, center, size)


func _signpost(at: Vector3, names: Array) -> void:
	var post: Node3D = w._group(w, at)
	_structure(post, UP * 1.51, Vector3(0.16, 3.02, 0.16), w.BEAM)
	for i in names.size():
		w._plaque(post, UP * (2.64 - 0.54 * i) + OUT * 0.15, names[i], 0.31, w.GREEN if i % 2 == 0 else w.BLUE)
	w._lamp(post, UP * 3.15)


func _motor_pool() -> void:
	var bay: Node3D = w._group(w, Region.MOTOR_POOL)
	bay.name = "MotorPool"
	# Open on both road axes. The high roof clears a mounted rider.
	for side in [-1, 1]:
		for z: float in [-5.35, 4.35]:
			var foot := Vector3(6 * side, 0, z)
			_structure(bay, foot + UP * 1.83, Vector3(0.22, 3.66, 0.22), w.PLANK)
			w._box(bay, foot + UP * 0.42, Vector3(0.26, 0.84, 0.26), w.IRON)
			w._line(bay, foot + UP * 2.6, foot + UP * 3.57 - RIGHT * side, 0.155, w.BEAM)
		w._box(bay, Vector3(6 * side, 3.55, -0.5), Vector3(0.32, 0.28, 10.4), w.BEAM)
		w._box(bay, Vector3(3.19 * side, 4.14, -0.5), Vector3(6.63, 0.19, 10.4), OLIVE, Basis(OUT, -0.15 * side))
		for i in 17:
			w._line(bay, Vector3(0, 4.72, i * 0.64 - 5.62), Vector3(6.46 * side, 3.74, i * 0.64 - 5.62), 0.076, TIN)
		var fascia: Node3D = w._group(bay, Vector3(0, 3.6, 4.6 if side > 0 else -5.6), 0.0 if side > 0 else PI)
		w._box(fascia, Vector3.ZERO, Vector3(12.9, 0.22, 0.21), w.BEAM)
		w._plaque(fascia, Vector3(0, 0.06, 0.18), "MOTOR POOL", 0.48, w.GREEN)
		w._lamp(fascia, Vector3(3, -0.27, 0))
	w._box(bay, Vector3(0, 4.69, -0.5), Vector3(0.25, 0.18, 10.57), w.IRON)
	for x in [-5, 0, 5]:
		for z in [-3, 2]:
			w._box(bay, Vector3(x, 0.015, z), Vector3(0.12, 0.01, 2.3), w.CANVAS)


# Mark each facility's roadside power feed, attached to its own ruin state.
func _terminal(building: Node3D, id: String) -> void:
	var at: Vector3 = building.to_local(w.targets[id].pos) - OUT * 0.64 - UP * 0.95
	_structure(building, at + UP * 0.83, Vector3(1.55, 1.66, 0.94), w.IRON)
	w._box(building, at + UP * 1.68, Vector3(1.68, 0.17, 1.07), w.RED)
	w._box(building, at + OUT * 0.48 + UP * 0.88, Vector3(1.38, 1.29, 0.075), TIN)
	for side in [-1, 1]:
		var duct: Vector3 = at + RIGHT * 0.41 * side + UP * 0.25
		w._line(building, duct, duct - OUT * (5.1 if id == "hangar" else 3.1), 0.22, w.IRON)
		w._shape(building, "pole", at + RIGHT * 0.53 * side + UP * 1.89, Vector3(0.19, 0.36, 0.19), w.GOLD)
	w._plaque(building, at + UP * 1.59 + OUT * 0.56, "HANGAR" if id == "hangar" else "DEPOT", 0.21, w.RED)


func _depot() -> void:
	var base: Node3D = w._group(w, Region.DEPOT - RIGHT * 6, PI / 2)
	base.name = "MilitaryDepot"
	_structure(base, Vector3(0, 1.8, -3.8), Vector3(12, 3.6, 0.5), CONCRETE)
	_structure(base, UP * 3.8, Vector3(12.8, 0.5, 8.8), CONCRETE)
	for side in [-1, 1]:
		_structure(base, Vector3(5.75 * side, 1.8, 0), Vector3(0.5, 3.6, 8), CONCRETE)
		_structure(base, Vector3(3.81 * side, 1.8, 3.8), Vector3(4.38, 3.6, 0.5), CONCRETE)
		w._box(base, Vector3(1.65 * side, 1.63, 4.1), Vector3(0.21, 3.26, 0.15), w.INK)
		for tier in 9:
			w._box(base, Vector3(1.65 * side, 0.23 + tier * 0.342, 4.19), Vector3(0.24, 0.17, 0.04), w.GOLD, Basis(OUT, side * 0.6))
		for i in 3:
			var box := Vector3((4.65 - i * 1.5) * side, 0, -2.68)
			w._crate(base, box, OLIVE)
			if i < 2:
				w._crate(base, box + UP * 0.86, OLIVE)
		for i in 6:
			for tier in 2:
				var bag := Vector3(side * (i * 0.91 + 0.89), 4.19 + tier * 0.26, 2.99 + tier * 0.21)
				w._shape(base, "rock", bag, Vector3(1.07, 0.32, 0.74), Color("b5a773"))
		for x in 5:
			w._shape(base, "rock", Vector3(7.7 * side, 1.95, x * 1.7 - 3.4), Vector3(4.5, 3.9, 3.4), OLIVE)
		w._solid(base, Vector3(7.66 * side, 1.6, 0), Vector3(3.7, 3.2, 9.1))
		w._lamp(base, Vector3(2.32 * side, 2.91, 4.2))
	w._plaque(base, Vector3(0, 3.63, 4.51), "MILITARY DEPOT", 0.48, w.RED)
	w._plaque(base, Vector3(4, 1.91, 4.16), "OFF LIMITS", 0.26, w.INK)
	_structure(base, Vector3(0, 3.41, 3.8), Vector3(3.4, 0.39, 0.5), CONCRETE)
	var mast := Vector3(-4, 4.05, 0)
	w._box(base, mast + UP * 3, Vector3(0.15, 6, 0.15), w.IRON)
	for y in [3, 4, 5]:
		w._box(base, mast + UP * y, Vector3(4.7 - 0.57 * y, 0.095, 0.12), TIN)
	w._lamp(base, mast + UP * 6.2)
	_terminal(base, "depot")


func _farm() -> void:
	var barn: Node3D = w._group(w, Region.FARM - OUT * 11)
	barn.name = "OrchardFarm"
	_structure(barn, UP * 2.4, Vector3(11.9, 4.8, 7.9), w.RED)
	for i in 22:
		w._box(barn, Vector3(i * 0.56 - 5.88, 2.4, 3.96), Vector3(0.055, 4.8, 0.08), Color("9e4730"))
	for side in [-1, 1]:
		var end := Vector3(side * 6.3, 4.69, 0)
		w._line(barn, end, UP * 8.04, 0.24, w.INK, 8.9)
		w._line(barn, end + OUT * 4.46, UP * 8.04 + OUT * 4.46, 0.27, w.CANVAS)
		w._box(barn, Vector3(side * 5.94, 2.4, 3.97), Vector3(0.19, 4.8, 0.21), w.CANVAS)
		var door := Vector3(side * 1.18, 1.86, 4.08)
		w._box(barn, door, Vector3(2.28, 3.72, 0.17), w.BEAM)
		for slash in [-1, 1]:
			var d := Vector3(slash * 1.06, 1.74, 0)
			w._line(barn, door + OUT * 0.1 - d, door + OUT * 0.1 + d, 0.135, w.CANVAS)
		for i in 3:
			var bale := Vector3((i * 1.35 + 6.88) * side, 0.47, 3.15)
			_structure(barn, bale, Vector3(1.32, 0.94, 1.19), HAY)
			for offset in [-0.4, 0.4]:
				w._box(barn, bale + RIGHT * offset, Vector3(0.072, 0.98, 1.22), w.BEAM)
	for row in 10:
		w._box(barn, Vector3(0, 4.9 + row * 0.3, 0), Vector3(11.44 - row * 1.12, 0.32, 7.9), w.RED)
	w._plaque(barn, Vector3(0, 4.37, 4.29), "ORCHARD FARM", 0.42, w.GREEN)
	w._box(barn, Vector3(0, 6, 4), Vector3(1.85, 1.38, 0.14), w.INK)
	w._box(barn, Vector3(0, 6, 4.1), Vector3(0.12, 1.38, 0.12), w.CANVAS)
	var silo := Vector3(10.48, 0, -1.05)
	w._shape(barn, "pole", silo + UP * 4.52, Vector3(5, 9.04, 5), TIN)
	w._solid(barn, silo + UP * 4.52, Vector3(4.23, 9.04, 4.23))
	for i in 6:
		w._shape(barn, "pole", silo + UP * (0.62 + 1.6 * i), Vector3(5.14, 0.13, 5.14), w.IRON)
	w._shape(barn, "pine", silo + UP * 10.13, Vector3(5.63, 2.2, 5.63), w.RED)


func _airport() -> void:
	# A ribbed barrel roof with clear-span bays. The two planes are parked
	# either side of the taxi lane, facing out towards the arriving courier.
	var hangar: Node3D = w._group(w, Region.AIRPORT - OUT * 7.5)
	hangar.name = "Airfield"
	_structure(hangar, Vector3(0, 2.6, -7.5), Vector3(32.5, 5.2, 0.3), TIN)
	for side in [-1, 1]:
		_structure(hangar, Vector3(16 * side, 2.6, 0), Vector3(0.34, 5.2, 15), TIN)
		_structure(hangar, Vector3(14.83 * side, 2.6, 7.5), Vector3(2.42, 5.2, 0.31), OLIVE)
		for i in 6:
			w._box(hangar, Vector3(16.02 * side, 2.71, i * 3 - 7.5), Vector3(0.59, 5.42, 0.22), w.IRON)
		w._lamp(hangar, Vector3(13.78 * side, 4.25, 7.91))
		for i in 3:
			w._crate(hangar, Vector3((14.82 - i * 1.47) * side, 0, -5.95), OLIVE)
	for i in 16:
		var a := i * PI / 16
		var b := (i + 1) * PI / 16
		var start := Vector3(16.24 * cos(a), 5.18 + 5.37 * sin(a), 0)
		var end := Vector3(16.24 * cos(b), 5.18 + 5.37 * sin(b), 0)
		w._line(hangar, start, end, 0.28, OLIVE.lightened(0.05 if i % 2 else 0), 15.92)
		for z in [-7.99, -3.85, 0, 3.85, 7.99]:
			w._line(hangar, start + OUT * z, end + OUT * z, 0.41, w.IRON, 0.18)
	for i in 10:
		var t := (i + 0.48) / 10.0
		var width := 32.4 * sqrt(1.0 - t * t)
		var tint: Color = GLASS if i in [2, 3] else TIN
		for z in [-7.52, 7.52]:
			w._box(hangar, Vector3(0, 5.44 + i * 0.531, z), Vector3(width, 0.54, 0.22), tint)
	for x in range(-14, 15, 2):
		w._box(hangar, Vector3(x, 6.76, 7.69), Vector3(0.12, 1.2, 0.19), w.IRON)
	w._box(hangar, Vector3(0, 5.24, 7.67), Vector3(32, 0.32, 0.33), w.IRON)
	w._plaque(hangar, Vector3(0, 5.32, 7.91), "AIRFIELD    /    03", 0.76, w.BLUE)
	_plane(hangar, Vector3(-10.28, 0, 5.02), w.RED)
	_plane(hangar, Vector3(5.51, 0, 6.29), w.GOLD)
	_terminal(hangar, "hangar")
	var pole := Vector3(17.6, 0, 9.37)
	_structure(hangar, pole + UP * 3.91, Vector3(0.145, 7.82, 0.145), w.IRON)
	for i in 8:
		var end: Vector3 = pole + Vector3(0.41 * i, 7.62 - i * 0.11, 0)
		var diameter := 0.92 - i * 0.07
		w._shape(hangar, "pole", end, Vector3(diameter, 0.44, diameter), w.RED if i % 2 == 0 else w.CANVAS, Basis(OUT, 1.31))


func _plane(parent: Node3D, at: Vector3, trim: Color) -> void:
	var plane: Node3D = w._group(parent, at)
	var axis := RIGHT * PI / 2
	var fuselage := UP * 1.67
	detail.loft(plane, fuselage, [
		Vector4(-4.48, 0.24, 0.28, 0.44), Vector4(-3.1, 0.52, 0.62, 0.32),
		Vector4(-0.6, 1.17, 1.35, 0.09), Vector4(1.56, 1.42, 1.46, 0),
		Vector4(2.41, 1.25, 1.32, 0)], OLIVE, 10, axis)
	detail.loft(plane, fuselage, [Vector4(2.31, 1.37, 1.42, 0), Vector4(2.89, 1.34, 1.36, 0)], trim, 10, axis)
	detail.bulb(plane, Vector3(0, 2.08, 0.22), Vector3(1.04, 1.47, 2.24), GLASS)
	detail.bulb(plane, Vector3(0, 2.08, 0.1), Vector3(1.12, 1.53, 0.22), w.IRON)
	detail.loft(plane, Vector3(0, 1.14, -4.02), [Vector4(0, 0.23, 1.5, 0), Vector4(1.47, 0.18, 0.85, -0.33),
		Vector4(1.78, 0.11, 0.59, -0.39)], trim)
	detail.bulb(plane, Vector3(0, 1.15, -3.66), Vector3(3.37, 0.21, 1.19), OLIVE)
	for side in [-1, 1]:
		var span: Vector3 = -OUT * side * PI / 2
		detail.loft(plane, Vector3(0, 1.28, 0.72), [Vector4(0, 0.39, 2.42, 0),
			Vector4(3.69, 0.25, 1.43, -0.23), Vector4(4.31, 0.21, 1.12, -0.29)], TIN, 8, span)
		detail.loft(plane, Vector3(0, 1.28, 0.72), [Vector4(4.29, 0.23, 1.16, -0.29),
			Vector4(4.62, 0.14, 0.74, -0.32)], trim, 8, span)
		var wheel := Vector3(1.22 * side, 0.38, 0.79)
		detail.block(plane, wheel + UP * 0.48, Vector3(0.11, 0.81, 0.11), w.IRON)
		detail.bulb(plane, wheel, Vector3(0.38, 0.75, 0.75), w.INK)
		detail.bulb(plane, wheel, Vector3(0.4, 0.29, 0.29), TIN)
	detail.block(plane, Vector3(0, 0.91, -3.54), Vector3(0.12, 1.27, 0.12), w.IRON)
	detail.bulb(plane, Vector3(0, 0.23, -3.54), Vector3(0.24, 0.45, 0.45), w.INK)
	var hub := Vector3(0, 1.66, 3.04)
	for i in 3:
		var spin := i * TAU / 3 + 0.51
		var dir := UP.rotated(OUT, spin)
		detail.bulb(plane, hub + dir * 0.84, Vector3(0.25, 1.39, 0.13), w.INK, OUT * spin)
		detail.bulb(plane, hub + dir * 1.44, Vector3(0.17, 0.24, 0.15), w.GOLD, OUT * spin)
	detail.bulb(plane, hub, Vector3(0.62, 0.62, 0.74), trim)
	w._solid(plane, Vector3(0, 1.55, 0), Vector3(1.26, 1.46, 6.16))
	w._solid(plane, Vector3(0, 1.22, 0.68), Vector3(8.93, 0.38, 1.63))
	w._solid(plane, Vector3(0, 0.64, 0.79), Vector3(2.62, 1.25, 0.38))
