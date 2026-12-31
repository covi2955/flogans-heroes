extends RefCounted
## The intact scenery, marked weak points and wreckage are deterministic.
## Only the site IDs destroyed today need to cross the network.
const Wreckage = preload("res://site_wreckage.gd")
const ANCHORS := {
	"hangar": {"pos": Vector3(-61, 0.95, -59.4), "title": "Airfield Hangar", "points": 750},
	"depot": {"pos": Vector3(-68.4, 0.95, -6), "title": "Military Depot", "points": 500},
	"bunker": {"pos": Vector3(-60.8, 0.95, 13), "title": "Signals Bunker", "points": 500},
	"bridge": {"pos": Vector3(63.55, 0.95, 0), "title": "East Bridge", "points": 600},
}
const BRIDGE := Vector3(61, 0, 0)
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const OUT := Vector3.BACK
const RED := Color("c44d37")
const IRON := Color("37444b")
const RUST := Color("873d32")
const STONE := Color("8c9693")
const CHAR := Color("443b3a")
const WATER := Color("388da6")
const FOAM := Color("b3e4dc")
const BANK := Color("8d8146")
var w
var random := RandomNumberGenerator.new()


static func _bend(x: float) -> float:
	return 2.9 * sin((x - BRIDGE.x) * 0.16) * smoothstep(5.0, 21.0, absf(x - BRIDGE.x))


static func in_channel(p: Vector3) -> bool:
	# A shaft is wider than its centre and the deck extends past the banks.
	if absf(p.x - BRIDGE.x) < 4.0 and absf(p.z) < 8.0:
		return true
	return p.x > 33.0 and absf(p.z - _bend(p.x)) < 6.3


static func clearing(p: Vector3) -> bool:
	return (p.x > 32.0 and absf(p.z - _bend(p.x)) < 9.5
		or absf(p.x + 55) < 8 and absf(p.z - 13) < 8)


func build(world) -> void:
	w = world
	random.seed = 14687
	_river()
	_bridge()
	_bunker()
	_building("depot", w.get_node("MilitaryDepot"), Vector2(12, 8))
	_building("hangar", w.get_node("Airfield"), Vector2(32, 15))
	w.update_targets({})


# Anchor the red-and-white rings directly to the object. The exposed centre
# sits just ahead of its collider, so an approach from the road passes LOS.
func _mark(id: String, intact: Node3D, ruins: Node3D, yaw: float) -> void:
	var site: Dictionary = w.targets[id]
	site.intact = intact
	site.yaw = yaw
	site.ruins = ruins
	var plate: Node3D = w._group(intact, intact.to_local(site.pos), yaw - intact.rotation.y)
	w._box(plate, -OUT * 0.17, Vector3(0.76, 0.76, 0.09), IRON, Basis(OUT, PI / 4))
	for i in 4:
		var width := 0.74 - i * 0.19
		w._shape(plate, "pole", OUT * (-0.11 + i * 0.026), Vector3(width, 0.03, width),
			w.CANVAS if i % 2 == 0 else RED, Basis(RIGHT, PI / 2))


func _bunker() -> void:
	var bunker: Node3D = w._group(w, Vector3(-55.9, 0, 13), -PI / 2)
	bunker.name = "SignalsBunker"
	# Slotted windows under a heavy slab. The mast is visible above the firs.
	_block(bunker, UP * 1.32, Vector3(9.4, 2.64, 8.1), Color("52675d"))
	_block(bunker, UP * 2.93, Vector3(10.1, 0.59, 8.71), STONE)
	w._box(bunker, UP * 0.27, Vector3(9.76, 0.54, 8.51), STONE)
	for side: int in [-1, 1]:
		var window := Vector3(2.62 * side, 1.75, 4.1)
		w._box(bunker, window, Vector3(3.18, 0.7, 0.16), IRON)
		for i in 4:
			w._box(bunker, window + Vector3((i - 1.5) * 0.73, 0, 0.1), Vector3(0.57, 0.36, 0.05), w.GOLD)
		for row in 2:
			for i in 4:
				var at := Vector3((i * 0.96 + 1.44 + row * 0.17) * side, 0.18 + 0.33 * row, 4.61)
				w._shape(bunker, "rock", at, Vector3(1.17, 0.39, 0.84), Color("a99a63"))
		w._solid(bunker, Vector3(2.9 * side, 0.35, 4.58), Vector3(3.79, 0.7, 0.76))
		w._lamp(bunker, Vector3(4 * side, 2.43, 4.36))
	_block(bunker, Vector3(0, 1.2, 4.26), Vector3(1.82, 2.4, 0.58), IRON)
	for i in 8:
		w._box(bunker, Vector3(0, i * 0.28 + 0.21, 4.59), Vector3(1.52, 0.18, 0.052), STONE)
	w._plaque(bunker, Vector3(0, 2.86, 4.65), "SIGNALS BUNKER", 0.405, w.BLUE)
	for side: int in [-1, 1]:
		w._line(bunker, Vector3(1.25 * side, 3.2, 0), Vector3(0.31 * side, 11.31, 0), 0.17, IRON)
		for i in 5:
			var lower := Vector3((1.25 - 0.19 * i) * side, 3.2 + 1.62 * i, 0)
			w._line(bunker, lower, Vector3(-lower.x + 0.19 * side, lower.y + 1.62, 0), 0.12, RED if i % 2 else w.CANVAS)
	for i in 3:
		w._box(bunker, UP * (8.4 + 1.32 * i), Vector3(4.9 - i, 0.13, 0.21), IRON)
	w._lamp(bunker, UP * 11.39)
	_building("bunker", bunker, Vector2(9.4, 8.1))


func _block(node: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	w._box(node, at, size, color)
	w._solid(node, at, size)


func _building(id: String, intact: Node3D, size: Vector2) -> void:
	var ruins: Node3D = w._group(w, intact.position, intact.rotation.y)
	ruins.name = intact.name + "Ruins"
	_mark(id, intact, ruins, intact.rotation.y)
	Wreckage.new(w, ruins).building(id, size)


func _river() -> void:
	var stream: Node3D = w._group(w, Vector3.ZERO)
	stream.name = "EastRiver"
	# The stream springs from a rock face east of the camp.
	var source := Vector3(35, 0, _bend(35))
	for i in range(-3, 4):
		var h := 3.65 - 0.59 * absi(i)
		var center := source + Vector3(absf(i) * 0.47, h * 0.5, i * 1.53)
		w._shape(stream, "rock", center, Vector3(3.3, h, 2.45), STONE.darkened(0.08 * (i % 3)))
		w._solid(stream, center - RIGHT * 0.19, Vector3(2.22, h, 1.51))
	for i in 5:
		var lip := source + Vector3(1.22, 2.16, (i - 2) * 0.52)
		var bottom := lip + Vector3(1.28, -2.15, 0)
		w._line(stream, lip, bottom, 0.61, WATER if i % 2 else Color("53aebb"))
		w._shape(stream, "rock", bottom, Vector3(1.24, 0.44, 0.91), FOAM)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(UP)
	for x in range(35, 112):
		var a := Vector3(x, 0.025, _bend(x))
		var b := Vector3(x + 1, 0.025, _bend(x + 1))
		var middle := (a + b) * 0.5
		var under_bridge := absf(middle.x - BRIDGE.x) < 3
		# Continuous banks run right up to the width of the deck. Shallow
		# water can be jumped into on foot but cars cannot ford the channel.
		if not under_bridge:
			w._solid(stream, middle + UP * 0.27, Vector3(1.01, 0.57, 6.9))
		for side: int in [-1, 1]:
			for row in 3:
				var tint: Color = [WATER, Color("4aa5ad"), BANK][row]
				var lo: float = [0.0, 2.6, 4.1][row]
				var hi: float = [2.6, 4.1, 5.0][row]
				surface.set_color(tint)
				var edge := OUT * side
				var p := a + edge * lo
				var q := b + edge * lo
				var r := a + edge * hi
				var s := b + edge * hi
				for vertex in ([p, q, s, p, s, r] if side > 0 else [p, s, q, p, r, s]):
					surface.add_vertex(vertex)
			if under_bridge:
				continue
			var stone := middle + OUT * side * random.randf_range(4.1, 4.85)
			var size := random.randf_range(0.4, 1.26)
			w._shape(stream, "rock", stone, Vector3(1.34, size, 1.14), STONE if x % 3 else BANK)
			if x % 3 == 0:
				for i in 4:
					var reed := stone + RIGHT * (i * 0.14 - 0.21) - OUT * side * 0.54
					var tip := reed + Vector3(i * 0.09 - 0.14, random.randf_range(0.59, 1.15), 0)
					w._line(stream, reed, tip, 0.052, BANK)
					w._shape(stream, "pole", tip, Vector3(0.1, 0.21, 0.1), w.BEAM)
			var glint := middle + Vector3(0, 0.008, random.randf_range(0.12, 3.85) * side)
			w._box(stream, glint, Vector3(random.randf_range(0.19, 0.83), 0.005, 0.079), FOAM)
	var water := MeshInstance3D.new()
	water.mesh = surface.commit()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	water.material_override = mat
	stream.add_child(water)


func _bridge() -> void:
	var span: Node3D = w._group(w, BRIDGE)
	span.name = "EastBridge"
	var ruins: Node3D = w._group(w, BRIDGE)
	ruins.name = "EastBridgeRuins"
	_mark("bridge", span, ruins, -PI / 2)
	Wreckage.new(w, ruins).bridge()
	# The road's voxel floor is the wheel surface. Only the trusses and
	# the collapsed central girder block motion.
	for i in range(-16, 17):
		var plank := Vector3(0, 0.043, 0.43 * i)
		var wood: Color = w.LIGHT if i % 3 == 0 else w.PLANK
		w._box(span, plank, Vector3(5.94, 0.038, 0.416), wood)
		if absi(i) > 10:
			w._box(ruins, plank, Vector3(5.94, 0.038, 0.416), CHAR if absi(i) <= 12 else wood)
	for side: int in [-1, 1]:
		var rail := RIGHT * side * 2.92
		w._solid(span, rail + UP * 1.27, Vector3(0.32, 2.54, 13.91))
		for y in [0.27, 1.08, 3.66]:
			w._box(span, rail + UP * y, Vector3(0.23, 0.23, 14.21), RED)
		for i in range(-3, 4):
			var foot := rail + OUT * (2.29 * i)
			w._box(span, foot + UP * 1.89, Vector3(0.28, 3.78, 0.28), RED)
			w._box(span, foot + UP * 0.21, Vector3(0.48, 0.42, 0.51), IRON)
			if i < 3:
				var slope := 1.28 if i % 2 == 0 else -1.28
				var start := foot + UP * (2.34 + slope)
				var end := foot + UP * (2.34 - slope) + OUT * 2.29
				w._line(span, start, end, 0.16, RED)
			if side == 1 and i % 2:
				w._box(span, Vector3(0, 3.62, foot.z), Vector3(6, 0.23, 0.21), RUST)
		var arch: Node3D = w._group(span, OUT * 6.99 * side, 0 if side > 0 else PI)
		w._plaque(arch, Vector3(0, 3.65, 0.09), "EAST BRIDGE", 0.466, w.BLUE)
		for end: int in [-1, 1]:
			var foot := rail + OUT * end * 6.88
			w._lamp(span, foot + UP * 3.98)
			w._box(span, foot + UP * 0.91 + OUT * 0.16 * end, Vector3(0.32, 1.42, 0.079), w.GOLD)
			for i in 4:
				w._box(span, foot + UP * (i * 0.33 + 0.4) + OUT * 0.21 * end, Vector3(0.39, 0.13, 0.039), IRON, Basis(OUT, 0.53))
	w._box(span, Vector3(2.79, 0.93, 0), Vector3(0.32, 0.79, 0.71), IRON)
