extends RefCounted
## Static scenery stays when harvested. Only the ripe crop or unsearched
## contents live under the stockpile node driven by the host's restock clock.
const Region = preload("res://region.gd")
const UP := Vector3.UP
const OUT := Vector3.BACK
const RIGHT := Vector3.RIGHT
const LEAF := Color("548645")
const LIME := Color("93b543")
const DIRT := Color("815034")
const STRAW := Color("f2ba40")
const TIN := Color("7295a0")
const APPLE := Color("ec4334")

var world
var mesh := preload("res://gear.gd").new()


func build(camp: Node3D) -> void:
	world = camp
	_sugar()
	_trash()
	for side in [-1, 1]:
		var suffix := "_west" if side < 0 else ""
		# Mirror the two market gardens around the farm lane.
		_field(Region.FARM + RIGHT * 3 * side, "wheat", suffix)
		_field(Region.FARM + RIGHT * 7.5 * side, "potatoes", suffix)
		_tree(Region.FARM + RIGHT * 12 * side, "fruit_farm" + suffix)
		_tree(Vector3(31 * side, 0, -19), "fruit" + suffix)
		_nuts(Vector3(31 * side, 0, -14), "nuts" + suffix)
		_stump(Vector3(31 * side, 0, -9), "forest_bones" + suffix)
	mesh.finish()


func _field(at: Vector3, kind: String, suffix: String) -> void:
	var bed: Node3D = world._group(world, at)
	var wheat := kind == "wheat"
	var title := "Wheat" if wheat else "Potatoes"
	var crop: Node3D = world._stockpile(bed, kind + suffix, title, 0.86 if wheat else 0.61, kind)
	world._solid(bed, UP * 0.16, Vector3(3.44, 0.32, 2.2))
	world._box(bed, UP * 0.14, Vector3(3.38, 0.28, 2.12), DIRT)
	for side in [-1, 1]:
		world._box(bed, Vector3(0, 0.16, side * 1.06), Vector3(3.44, 0.32, 0.08), world.PLANK)
		world._box(bed, Vector3(side * 1.68, 0.16, 0), Vector3(0.08, 0.32, 2.12), world.LIGHT)
		for face in [-1, 1]:
			world._box(bed, Vector3(side * 1.68, 0.21, face * 1.06), Vector3(0.13, 0.42, 0.13), world.BEAM)
	world._plaque(bed, Vector3(0, 0.24, 1.14), " "+title.to_upper()+" ", 0.20, world.GREEN)
	for row in 4:
		var ridge := Vector3(0, 0.3, (row - 1.5) * 0.5)
		world._box(bed, ridge, Vector3(3.23, 0.095, 0.38), DIRT.lightened(0.1))
		if wheat:
			for i in 13:
				var plant := ridge + RIGHT * (i - 6) * 0.24
				for side in [-1, 1]:
					_wheat(bed, crop, plant + OUT * 0.105 * side, i * 9 + row * 7 + side)
		else:
			for i in 5:
				_potatoes(crop, ridge + RIGHT * (i - 2) * 0.61, row * 5 + i)


func _wheat(bed: Node3D, crop: Node3D, root: Vector3, seed_index: int) -> void:
	# The short stubble remains after reaping.
	var bend := sin(seed_index * 2.1) * 0.095
	var high := 0.61 + cos(seed_index * 0.77) * 0.12
	var tip := root + Vector3(bend, high, 0)
	var tint := STRAW.lightened(0.12 + sin(seed_index) * 0.15)
	world._box(bed, root + UP * 0.1, Vector3(0.03, 0.18, 0.03), STRAW.darkened(0.26))
	world._line(crop, root + UP * 0.16, tip, 0.029, STRAW)
	world._line(crop, root + UP * 0.19, root + Vector3(-bend * 1.7, 0.41, 0), 0.043, LIME)
	world._shape(crop, "rock", tip + UP * 0.12, Vector3(0.112, 0.25, 0.092), tint, Basis(OUT, -bend * 3))
	world._line(crop, tip, tip + Vector3(bend, 0.32, 0), 0.023, tint)


func _potatoes(crop: Node3D, root: Vector3, index: int) -> void:
	for side in [-1, 1]:
		var tuber := root + Vector3(0.115 * side, 0.09, 0.081)
		mesh.bulb(crop, tuber, Vector3(0.21, 0.17, 0.18), Color("dea058"), OUT * sin(index) * 0.3)
		world._box(crop, tuber + Vector3(-0.024, 0.039, 0.074), Vector3.ONE * 0.024, DIRT)
		var leaf := root + Vector3(side * 0.11, 0.22 + cos(index) * 0.045, -0.07)
		mesh.bulb(crop, leaf, Vector3(0.335, 0.119, 0.193), LEAF if side < 0 else LIME, OUT * side * 0.56)
	world._line(crop, root, root + Vector3(0, 0.23, -0.082), 0.044, LEAF)


func _tree(at: Vector3, id: String) -> void:
	var tree: Node3D = world._group(world, at)
	world._solid(tree, UP * 1.18, Vector3(0.42, 2.36, 0.42))
	world._shape(tree, "pole", UP * 1.1, Vector3(0.46, 2.2, 0.46), world.BEAM)
	world._shape(tree, "rock", UP * 0.23, Vector3(0.82, 0.46, 0.82), world.BEAM)
	for side in [-1, 1]:
		world._line(tree, UP * 1.23, Vector3(1.08 * side, 2.45, 0), 0.22, world.BEAM)
	# Ripe fruit hangs on the skirt of the canopy. The low front cluster is
	# reachable without shooting the sight ray through the trunk.
	mesh.bulb(tree, UP * 3.14, Vector3(2.68, 2.12, 2.56), LIME)
	var base: Node3D = world._group(tree, OUT * 0.92)
	var crop: Node3D = world._stockpile(base, id, "Fruit tree", 1.72, "fruit")
	for i in 7:
		var dir := OUT.rotated(UP, i * TAU / 7)
		var at_leaf := dir * 1.07 + UP * (2.61 + 0.16 * sin(i * 2.0))
		mesh.bulb(tree, at_leaf, Vector3(1.75, 1.58, 1.61), LEAF.lightened((i % 3) * 0.105))
		for offset: float in [-0.18, 0.18]:
			var fruit := at_leaf + dir.rotated(UP, PI / 2) * offset - UP * 0.82
			fruit += dir * (0.36 if offset > 0 else -0.04)
			fruit.y += offset * 0.59
			_apple(crop, fruit - base.position)
	world._plaque(tree, Vector3(0, 1.06, 0.25), "FRUIT", 0.162, world.RED)


func _apple(crop: Node3D, at: Vector3) -> void:
	mesh.bulb(crop, at, Vector3(0.243, 0.232, 0.243), APPLE)
	world._line(crop, at + UP * 0.08, at + Vector3(0.039, 0.32, 0), 0.025, world.BEAM)
	world._box(crop, at + Vector3(-0.035, 0.134, 0), Vector3(0.128, 0.037, 0.083), LIME, Basis(OUT, -0.33))


func _nuts(at: Vector3, id: String) -> void:
	var bush: Node3D = world._group(world, at)
	world._solid(bush, UP * 0.35, Vector3(1.43, 0.7, 0.87))
	for i in 5:
		var side := (i - 2) * 0.405
		var center := Vector3(side, 0.99 - 0.48 * absf(side), 0.08 * cos(i))
		world._line(bush, Vector3.ZERO, center, 0.11, world.BEAM)
		mesh.bulb(bush, center, Vector3(1.05, 0.94, 1.08), LEAF.lightened(0.19 if i % 2 else 0.0))
	var base: Node3D = world._group(bush, OUT * 0.56)
	var crop: Node3D = world._stockpile(base, id, "Forest nuts", 0.82, "nuts")
	for i in 9:
		var x := (i - 4) * 0.235
		var nut := Vector3(x, 1.03 - 0.44 * absf(x) + 0.093 * sin(3.7 * i), 0.08 * cos(i))
		mesh.bulb(crop, nut, Vector3(0.19, 0.23, 0.19), Color("ee9c49"))
		world._shape(crop, "rock", nut + UP * 0.075, Vector3(0.21, 0.10, 0.21), world.BEAM)
		world._box(crop, nut + UP * 0.133, Vector3(0.037, 0.06, 0.037), world.BEAM, Basis(OUT, 0.18))
	world._box(base, UP * 0.16, Vector3(0.085, 0.32, 0.085), world.BEAM)
	world._plaque(base, UP * 0.28 + OUT * 0.09, " NUTS ", 0.164, world.GREEN)


func _stump(at: Vector3, id: String) -> void:
	var stump: Node3D = world._group(world, at)
	world._solid(stump, UP * 0.32, Vector3(0.84, 0.64, 0.84))
	world._shape(stump, "pole", UP * 0.33, Vector3(1, 0.66, 1), world.BEAM)
	world._shape(stump, "pole", UP * 0.66, Vector3(1.03, 0.055, 1.03), world.LIGHT)
	world._shape(stump, "pole", UP * 0.69, Vector3(0.76, 0.012, 0.76), DIRT.darkened(0.64))
	for i in 5:
		var dir := OUT.rotated(UP, TAU * i / 5)
		world._line(stump, dir * 0.33 + UP * 0.32, dir * 0.81, 0.22, world.BEAM)
	var leaves: Node3D = world._stockpile(stump, id, "Hollow stump", 0.76, "scavenge")
	for i in 8:
		var rot := Basis(UP, i * TAU / 8)
		world._box(leaves, rot * Vector3(0, 0.739, 0.19), Vector3(0.12, 0.063, 0.302),
			STRAW if i % 2 else LIME, rot * Basis(RIGHT, 0.28))
	world._plaque(stump, Vector3(0, 0.39, 0.49), " SEARCH ", 0.148, world.GREEN)


func _trash() -> void:
	var bin: Node3D = world._group(world, Vector3(-12, 0, -15.55), PI)
	world._solid(bin, UP * 0.46, Vector3(1.88, 0.92, 0.81))
	for i in 2:
		var p := RIGHT * i * 0.96 - RIGHT * 0.48
		world._shape(bin, "pole", p + UP * 0.47, Vector3(0.84, 0.94, 0.84), TIN)
		for y in [0.08, 0.89]:
			world._shape(bin, "pole", p + UP * y, Vector3(0.89, 0.091, 0.89), world.IRON)
		world._shape(bin, "pole", p + UP * 0.94, Vector3(0.78, 0.018, 0.78), world.INK)
		var lid := p + Vector3(0, 1.19, -0.32)
		world._shape(bin, "rock", lid, Vector3(0.93, 0.14, 0.93), TIN.lightened(0.21), Basis(RIGHT, 1.08))
	world._plaque(bin, Vector3(0, 0.56, 0.446), " TRASH ", 0.181, world.BLUE)
	var pile: Node3D = world._stockpile(bin, "trash", "Mess hall trash", 1.02, "scavenge")
	for i in 8:
		var offset := Vector3(-0.48 if i < 4 else 0.48, 0.99, 0)
		offset += Vector3(0.173 * sin(i * 2), 0.044 * cos(i), 0.131 * cos(i * 2))
		mesh.bulb(pile, offset, Vector3(0.29, 0.24, 0.285), [DIRT, LIME, world.CANVAS, STRAW][i % 4])


func _sugar() -> void:
	# Use the existing crate stack in the back right of the office.
	var tray: Node3D = world._group(world, Vector3(16.8, 1.68, -12.4))
	world._plaque(tray, Vector3(0, -0.32, 0.542), " RAW SUGAR ", 0.139, world.RED)
	world._shape(tray, "pole", UP * 0.035, Vector3(0.81, 0.075, 0.81), world.GOLD)
	var pile: Node3D = world._stockpile(tray, "sugar", "Raw sugar", 0.36)
	mesh.loft(pile, UP * 0.07, [Vector4(0, 0.46, 0.43, 0), Vector4(0.09, 0.58, 0.49, 0),
		Vector4(0.44, 0.54, 0.48, 0), Vector4(0.57, 0.4, 0.36, 0)], world.CANVAS, 8)
	world._shape(pile, "pole", UP * 0.63, Vector3(0.478, 0.079, 0.444), world.LIGHT)
	for i in 9:
		var p := Vector3((i % 3 - 1) * 0.106, 0.675 + sin(7 * i) * 0.025, (floori(i / 3.0) - 1) * 0.106)
		world._box(pile, p, Vector3.ONE * 0.101, STRAW.lightened(0.27), Basis(OUT, i * 0.48))
	world._box(pile, Vector3(0, 0.36, 0.234), Vector3(0.36, 0.156, 0.054), world.RED)
	world._text(pile, Vector3(0, 0.36, 0.266), "SUGAR", 0.091, world.CANVAS)
