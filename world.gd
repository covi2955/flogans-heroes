extends Node3D
## Deterministic scenery and physical props shared by every peer.
## Camp buildings use local +Z for the front.

const Sites = preload("res://sabotage_sites.gd")
const Region = preload("res://region.gd")
const Gear = preload("res://gear.gd")
const Watchlight = preload("res://watchlight.gd")
const TOWER_ORDER := ["tower_1_-1","tower_-1_1","tower_-1_-1","tower_1_1"]
const INITIAL_TOWERS := 2
const BEAM := Color("714332")
const PLANK := Color("b8713c")
const LIGHT := Color("dc9952")
const IRON := Color("3d484c")
const CANVAS := Color("fff1c6")
const GREEN := Color("437873")
const BLUE := Color("377091")
const RED := Color("c34d39")
const GOLD := Color("ffbd3b")
const INK := Color("283540")
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const OUT := Vector3.BACK
const CONTACT := Region.CONTACT
const BUNKER := Vector3(3.4, 0, 16.15)
const BUNKER_WIDTH := 5.4
const BUNKER_DEPTH := 3.0

var targets: Dictionary = Sites.ANCHORS.duplicate(true)
var props: Dictionary = {}
var jail := Vector3(12, 0.1, 9)
var release_pos := Vector3(12, 0.1, 3)
var _structures: Dictionary = {}
var _towers: Dictionary = {}
var _fence_panels: Dictionary = {}
var _gate_panels: Array[Node3D] = []
var _gate_body: StaticBody3D
var _gate_tween: Tween
var gate_open := false
var _batches: Dictionary = {}
var _forest := preload("res://forest_detail.gd").new()
var _grove_trees := {}
var _small_details: Array[GeometryInstance3D] = []
var _medium_details: Array[GeometryInstance3D] = []
var _meshes: Dictionary = {}
var _random := RandomNumberGenerator.new()
var _dispatch: Node3D
var _dossier: Node3D
var _loot: Dictionary = {}


func build() -> void:
	_random.seed = 7305
	_meshes = {
		"box": BoxMesh.new(), "pole": _frustum(12, 1.0), "pine": _frustum(9, 0.0),
		"roof": _frustum(4, 0.0), "rock": _frustum(8, 0.45),
	}
	for mesh in _meshes.values():
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.93
		if mesh is ArrayMesh:
			mesh.surface_set_material(0, mat)
		else:
			mesh.material = mat
	_landscape()
	_fence()
	_building("barracks", "BARRACKS   01", -12, 9, BLUE)
	_building("mess", "MESS & REC HALL", -12, -9, RED)
	_building("klink", "THE KLINK", 12, 9, IRON)
	_building("office", "COMMANDANT'S OFFICE", 12, -9, GREEN)
	_yard()
	_village()
	_rendezvous()
	preload("res://outposts.gd").new().build(self)
	Sites.new().build(self)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_tower(sx, sz)
	set_security(0)
	_kennel()
	_ammunition_bunker()
	# Keep harvest locations independent of the original landscape's RNG stream.
	preload("res://harvest_map.gd").new().build(self)
	_flush()


func blocks_shaft(point: Vector3) -> bool:
	return Sites.in_channel(point)


# Snapshots and saves carry IDs, never scene nodes. Toggle whole subtrees,
# including parked aircraft and the raised bridge rails, only on transitions.
func update_targets(destroyed: Dictionary) -> bool:
	var changed := false
	for id in targets:
		var site: Dictionary = targets[id]
		var broken: bool = destroyed.get(id, false)
		if site.intact.visible != broken and site.ruins.visible == broken:
			continue
		changed = true
		for group: Node3D in [site.intact, site.ruins]:
			var enabled: bool = (group == site.ruins) == broken
			group.visible = enabled
			for body: StaticBody3D in group.find_children("*", "StaticBody3D", true, false):
				body.collision_layer = 1 if enabled else 0
				body.collision_mask = 1 if enabled else 0
			for smoke: CPUParticles3D in group.find_children("*", "CPUParticles3D", true, false):
				smoke.emitting = enabled
	return changed


# One instance batch per shape per sector. Uniform vertex colors and flat faces
# keep the silhouettes distinct even on machines without antialiasing.
func _frustum(sides: int, top: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in sides:
		var angle := (float(i) + 0.5) * TAU / sides
		var next := angle + TAU / sides
		var a := 0.5 * Vector3(cos(angle), 0, sin(angle))
		var b := 0.5 * Vector3(cos(next), 0, sin(next))
		var lo := -UP * 0.5
		var hi := UP * 0.5
		for v in [lo, b + lo, a + lo, a + lo, b + lo, a * top + hi]:
			surface.add_vertex(v)
		if top > 0:
			for v in [hi, a * top + hi, b * top + hi, a * top + hi, b + lo, b * top + hi]:
				surface.add_vertex(v)
	surface.generate_normals()
	return surface.commit()


func _group(parent: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	n.rotation.y = yaw
	return n


func _shape(n: Node3D, kind: String, p: Vector3, size: Vector3, col: Color, rot := Basis.IDENTITY) -> void:
	if not _batches.has(n):
		_batches[n] = {}
	if not _batches[n].has(kind):
		_batches[n][kind] = []
	_batches[n][kind].append([Transform3D(rot.scaled_local(size), p), col])


func _box(n: Node3D, p: Vector3, size: Vector3, col: Color, rot := Basis.IDENTITY) -> void:
	_shape(n, "box", p, size, col, rot)


func _line(n: Node3D, start: Vector3, end: Vector3, width: float, col: Color, depth := 0.0) -> void:
	var d := end - start
	_box(n, (start + end) * 0.5, Vector3(width, d.length(), depth if depth else width), col, Basis(Quaternion(UP, d.normalized())))


func _make_batch(n: Node3D, kind: String) -> MultiMesh:
	var records: Array = _batches[n][kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _meshes[kind]
	mm.instance_count = records.size()
	for i in records.size():
		mm.set_instance_transform(i, records[i][0])
		mm.set_instance_color(i, records[i][1])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	n.add_child(instance)
	return mm


func _flush() -> void:
	for n in _batches:
		for kind in _batches[n]:
			_make_batch(n, kind)
	for grove: StaticBody3D in _grove_trees:
		if not _grove_trees[grove].is_empty():
			_forest.add_grove(grove,_grove_trees[grove],_meshes.pine.surface_get_material(0))
	_batches.clear()
	_forest.set_distance(80.0)
	# Classify scenery once. Never hide a gameplay node, just limit the
	# draw distance of its small geometry (bolts, tools, crops and trim).
	for part: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false):
		part.layers = preload("res://graphics.gd").SURFACE_MASK
		if _grove_trees.has(part.get_parent()) or part is Label3D or part is CPUParticles3D or part is Sprite3D:
			continue
		var span := (part.global_transform*part.get_aabb()).get_longest_axis_size()
		if span<=0.0:
			continue
		if span<1.5:
			_small_details.append(part)
		elif span<5.0:
			_medium_details.append(part)
	_grove_trees.clear()


func set_render_detail(mode: String) -> void:
	var fast := mode=="performance"
	var full := mode=="quality"
	_forest.set_distance(43.0 if fast else (80.0 if full else 58.0))
	for part in _small_details:
		part.visibility_range_end = 25.0 if fast else (62.0 if full else 42.0)
	for part in _medium_details:
		part.visibility_range_end = 40.0 if fast else (100.0 if full else 66.0)


func _solid(n: Node3D, p: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	n.add_child(body)
	body.position = p
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = size
	body.add_child(hit)
	return body


func _shade(col: Color, scale := 0.13) -> Color:
	return col.darkened(_random.randf_range(-scale, scale))


func _text(n: Node3D, p: Vector3, words: String, height: float, col := CANVAS, yaw := 0.0) -> void:
	var label := Label3D.new()
	n.add_child(label)
	label.position = p
	label.rotation.y = yaw
	label.font_size = 64
	label.pixel_size = height / 64
	label.text = words
	label.modulate = col
	label.outline_size = 5
	label.outline_modulate = col.darkened(0.4)
	label.double_sided = false
	label.visibility_range_end = 54


func _plaque(n: Node3D, p: Vector3, words: String, size: float, col: Color) -> void:
	var w := size * (0.66 * words.length() + 1.3)
	_box(n, p, Vector3(w, size * 1.55, 0.14), CANVAS)
	_box(n, p + OUT * 0.05, Vector3(w - 0.08, size * 1.55 - 0.08, 0.08), col)
	_text(n, p + OUT * 0.1, words, size)
	for side in [-1, 1]:
		_box(n, p + OUT * 0.09 + RIGHT * (w * 0.5 - 0.11) * side, Vector3.ONE * 0.045, IRON)


func _register(id: String, kind: String, p: Vector3, title: String, limit := 0) -> void:
	props[id] = {"kind": kind, "pos": p, "title": title, "max": limit}


func can_reach(id: String, eye: Vector3) -> bool:
	# Destructible targets sit inside their physics bodies. Only ignore the
	# target's own collider, never a nearby wall or another piece of furniture.
	var ray := PhysicsRayQueryParameters3D.create(eye, props[id].pos, 1)
	if _structures.has(id):
		ray.exclude = [_structures[id].hit.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _landscape() -> void:
	# A narrow, non-colliding apron hides the cut edge of the voxel surface
	# behind the last line of trees. Never extend it under playable terrain.
	for i in 4:
		var rot := Basis(UP, i * PI / 2)
		var edge := Region.EXTENT + 1.5
		_box(self, rot * Vector3(0, -0.13, edge + 27), Vector3(2 * edge + (108 if i % 2 == 0 else 0), 0.2, 54), Color("79933e"), rot)
	# Keep the mountain skirts outside all four corners of the diggable map.
	for sector in 12:
		var sector_root := _group(self, Vector3.ZERO)
		for i in 7:
			var a := (sector + _random.randf()) * TAU / 12
			var dir := Vector3(cos(a), 0, sin(a))
			var h := _random.randf_range(36, 71)
			var w := h * _random.randf_range(1.3, 2)
			var p := dir * ((Region.EXTENT + w * 0.5 + _random.randf_range(4, 24)) / maxf(absf(dir.x), absf(dir.z)))
			var rot := Basis(UP, _random.randf())
			_shape(sector_root, "pine", p + UP * (h * 0.5 - 3), Vector3(w, h, w), _shade(Color("628794")), rot)
			_shape(sector_root, "pine", p + UP * (h * 0.875 - 2.96), Vector3(w * 0.251, h * 0.25, w * 0.251), CANVAS, rot)
	# One static body per grove, sharing trunk shapes, and instanced crowns.
	# Jittered spacing avoids both grid lines and impassable clumps.
	const STEP := 3.65
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.255
	trunk.height = 3.0
	var groves := {}
	var radius := ceili((Region.EXTENT + 10.0) / STEP)
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			var p := Vector3(x * STEP + _random.randf_range(-1.22, 1.22), 0, z * STEP + _random.randf_range(-1.22, 1.22))
			if Region.reserved(p):
				continue
			var key := Vector2i(floori(p.x / 29), floori(p.z / 29))
			if not groves.has(key):
				var sector := StaticBody3D.new()
				sector.name = "Grove_%d_%d" % [key.x, key.y]
				add_child(sector)
				groves[key] = sector
				_grove_trees[sector] = []
			var grove: StaticBody3D = groves[key]
			# Preserve the existing RNG stream when a new landmark replaces
			# a tree, so old saves keep the same paths through the woods.
			var cleared := Sites.clearing(p)
			var roll := _random.randf()
			if roll < 0.13:
				var size := _random.randf_range(0.45, 1.9)
				var tint := _shade(Color("86918a"))
				var tilt := Basis(OUT, _random.randf_range(-0.3, 0.3))
				if cleared:
					continue
				_shape(grove, "rock", p, Vector3(size, size * 0.65, size * 0.77), tint, tilt)
				if size > 1.35:
					_solid(grove, p, Vector3(size * 0.63, size * 0.53, size * 0.56))
			elif roll < 0.91:
				_fir(null if cleared else grove, p, _random.randf_range(5.8, 12.5))
				if not cleared and maxf(absf(p.x), absf(p.z)) <= Region.EXTENT:
					var owner_id := grove.create_shape_owner(grove)
					grove.shape_owner_set_transform(owner_id, Transform3D(Basis.IDENTITY, p + UP * 1.5))
					grove.shape_owner_add_shape(owner_id, trunk)


func _fir(n: Node3D, p: Vector3, h: float) -> void:
	if n:
		_shape(n, "pole", p + UP * h * 0.26, Vector3(0.56, h * 0.52, 0.56), BEAM)
	var amber := _random.randf() < 0.095
	for i in 3:
		var w := 0.49 - i * 0.094
		var tint := [Color("325d51"), Color("487657"), Color("60944f")][i] as Color
		if amber:
			tint = [Color("95622c"), Color("cb7d32"), Color("eeb94b")][i]
		var crown_y := h * (0.41 + 0.2 * i) + maxf(0, 1.93 - h * 0.185)
		var shade := _shade(tint)
		var turn := Basis(UP, _random.randf())
		if n:
			_shape(n, "pine", p + UP * crown_y, Vector3(w, 0.45, w) * h, shade, turn)
			if i==2 and _grove_trees.has(n):
				_grove_trees[n].append([Transform3D(turn.scaled_local(Vector3.ONE*h),p),shade])
	if n and not n is StaticBody3D:
		_solid(n, p + UP * h * 0.26, Vector3(0.52, 0.52 * h, 0.52))


func _fence() -> void:
	for face in 4:
		var yaw := PI * 0.5 * face
		var length := 48 if face % 2 == 0 else 36
		var n := _group(self, Basis(UP, yaw) * OUT * (18 if length == 48 else 24), yaw)
		if face == 2:
			for side in [-1, 1]:
				_solid(n, Vector3(side * 13.5, 1.45, 0), Vector3(21.2, 3.5, 0.3))
			_gate_body = _solid(n, UP * 1.45, Vector3(6, 3.5, 0.3))
		else:
			_solid(n, UP * 1.45, Vector3(length + 0.2, 3.5, 0.3))
		var panels: Dictionary[Vector3, int] = {}
		for x in range(-length / 2, length / 2 + 1, 3):
			if face == 2 and x == 0:
				continue
			_box(n, Vector3(x, 1.22, 0), Vector3(0.24, 2.52, 0.24), _shade(PLANK))
			_box(n, Vector3(x, 2.5, 0), Vector3(0.28, 0.12, 0.28), BEAM)
			if x == length / 2 or (face == 2 and x == -3):
				continue
			var center := (n.transform * Vector3(x + 1.5, 0, 0)).snappedf(0.5)
			if center.z != -18 or absf(center.x) >= 3.0:
				panels[center] = _batches[n]["box"].size()
			for y in [0.48, 1.16, 1.8]:
				_box(n, Vector3(x + 1.5, y, 0.08), Vector3(3.01, 0.18, 0.12), _shade(LIGHT))
			for y in [2.09, 2.3]:
				_box(n, Vector3(x + 1.5, y, 0), Vector3(3, 0.031, 0.031), IRON)
				for dx in [0.75, 2.25]:
					_box(n, Vector3(x + dx, y, 0), Vector3(0.032, 0.18, 0.032), IRON, Basis(OUT, 0.48))
		# Keep a single batch per wall. Remember the resting transforms so
		# a late join, cancellation or repeated snapshot gives the same pose.
		var mesh := _make_batch(n, "box")
		var records: Array = _batches[n]["box"]
		for center in panels:
			var i := panels[center]
			_fence_panels[center] = {"mesh":mesh, "first":i, "bottom":records[i][0], "middle":records[i+1][0]}
		_batches.erase(n)
	var gate := _group(self, Vector3(0, 0, -17.75))
	for side in [-1, 1]:
		var leaf := _group(gate, RIGHT * 2.96 * side)
		_gate_panels.append(leaf)
		for i in 8:
			_box(leaf, Vector3(-(i + 0.5) * 0.37 * side, 1.28, 0), Vector3(0.35, 2.56, 0.15), _shade(BEAM))
		_line(leaf, Vector3(-2.9 * side, 0.2, 0.1), Vector3(0, 2.4, 0.1), 0.18, PLANK)
		if side > 0:
			_plaque(leaf, Vector3(-1.45, 1.31, 0.24), "NO EXIT", 0.27, RED)
		_box(gate, Vector3(3.1 * side, 1.95, 0), Vector3(0.36, 3.9, 0.36), PLANK)
		_lamp(gate, Vector3(3.1 * side, 4.05, 0))
	_box(gate, UP * 3.46, Vector3(7, 0.23, 0.23), BEAM)
	_plaque(gate, Vector3(0, 3.46, 0.15), "CAMP   47", 0.55, GREEN)
	var outside := _group(gate, Vector3.ZERO, PI)
	_plaque(outside, Vector3(0, 3.46, 0.15), "CAMP   47", 0.55, GREEN)


# The vehicle controller submits one proximity result for the entire fleet.
# Never toggle individual fence bays or rebuild the shared patrol grid here.
func vehicle_gate(open: bool) -> void:
	if gate_open == open:
		return
	gate_open = open
	_gate_body.collision_layer = 0 if open else 1
	if _gate_tween:
		_gate_tween.kill()
	_gate_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for leaf in _gate_panels:
		var angle := signf(leaf.position.x) * PI * 0.5 if open else 0.0
		_gate_tween.tween_property(leaf, "rotation:y", angle, 0.28)


func set_fence_lift(center: Vector3, amount: float) -> void:
	center.y = 0
	var panel: Dictionary = _fence_panels.get(center.snappedf(0.5), {})
	if panel.is_empty():
		return
	# The lower rail catches the middle one and stacks it under the fixed
	# top rail. Collision stays solid for everyone outside the slip action.
	var bottom: Transform3D = panel.bottom
	var middle: Transform3D = panel.middle
	bottom.origin.y = lerpf(bottom.origin.y, 1.37, clampf(amount, 0, 1))
	middle.origin.y = maxf(middle.origin.y, bottom.origin.y + 0.215)
	panel.mesh.set_instance_transform(panel.first, bottom)
	panel.mesh.set_instance_transform(panel.first + 1, middle)


func _lamp(n: Node3D, p: Vector3) -> void:
	_shape(n, "pole", p, Vector3(0.24, 0.36, 0.24), Color("ffe8a2"))
	_shape(n, "rock", p + UP * 0.215, Vector3(0.41, 0.13, 0.41), IRON)
	_shape(n, "pole", p - UP * 0.18, Vector3(0.3, 0.075, 0.3), IRON)


func _roof(n: Node3D, y: float, tint: Color) -> void:
	for side in [-1, 1]:
		var angle: float = 0.37 * side
		var rot := Basis(RIGHT, angle)
		# The roofs are otherwise decorative. Only the searchlight rays
		# use this mask so a roof shields the room without changing movement.
		var cover := _solid(n,Vector3(0,y+0.97,side*2.47),Vector3(13.1,0.18,5.35))
		cover.rotation.x = angle
		cover.collision_layer = Watchlight.ROOF_MASK
		cover.collision_mask = 0
		for i in 14:
			var p := Vector3((i - 6.5) * 0.93, y + 0.97, side * 2.47)
			_box(n, p, Vector3(0.92, 0.18, 5.35), _shade(tint, 0.075), rot)
			_box(n, p + RIGHT * 0.45 + UP * 0.085, Vector3(0.058, 0.084, 5.35), tint.lightened(0.12), rot)
		for end in [-1, 1]:
			_box(n, Vector3(end * 6.5, y + 0.87, side * 2.47), Vector3(0.16, 0.3, 5.4), BEAM, rot)
		_box(n, Vector3(0, y - 0.1, 4.88 * side), Vector3(13.1, 0.28, 0.2), BEAM)
		for i in 8:
			_box(n, Vector3(side * 5.95, y + 0.1 + i * 0.22, 0), Vector3(0.15, 0.225, 9.34 - i * 1.1), _shade(PLANK))
	_box(n, UP * (y + 1.97), Vector3(13.2, 0.22, 0.38), tint.lightened(0.15))
	_box(n, Vector3(4, y + 1.72, 1.5), Vector3(0.65, 1.72, 0.65), RED)
	_box(n, Vector3(4, y + 2.55, 1.5), Vector3(0.85, 0.23, 0.85), BEAM)
	for x in [-5.8, -3.4, 0, 3.4, 5.8]:
		_box(n, Vector3(x, y - 0.1, 0), Vector3(0.22, 0.24, 9), BEAM)
		for end in [-1, 1]:
			_line(n, Vector3(x, y - 0.1, 4.2 * end), Vector3(x, y + 1.77, 0), 0.16, BEAM)
		_box(n, Vector3(x, y + 0.7, 0), Vector3(0.16, 1.6, 0.16), BEAM)


func _building(id: String, title: String, x: float, z: float, tint: Color, town := false) -> Node3D:
	var n := _group(self, Vector3(x, 0, z), PI if z > 0 else 0.0)
	n.name = id
	var wood := Color("e0b982") if town else PLANK
	var prison := id == "klink"
	_roof(n, 3.4, RED if town else Color("46646b"))
	# Side walls, corner uprights and sill trim
	for s in [-1, 1]:
		_solid(n, Vector3(5.95 * s, 1.68, 0), Vector3(0.2, 3.5, 9))
		for i in 12:
			_box(n, Vector3(5.95 * s, 0.14 + i * 0.28, 0), Vector3(0.17, 0.282, 9), _shade(wood))
		for j in [-4.42, -1.5, 1.5, 4.42]:
			_box(n, Vector3(5.95 * s, 1.68, j), Vector3(0.32, 3.4, 0.29), BEAM)
		for y in [0.2, 3.12]:
			_box(n, Vector3(5.95 * s, y, 0), Vector3(0.29, 0.26, 9), BEAM)
	# Each wall has two open casements
	for face in [-1, 1]:
		var wall := _group(n, OUT * 4.43 * face, 0.0 if face > 0 else PI)
		for side in [-1, 1]:
			var section := _group(wall, RIGHT * 3.5 * side)
			for i in 12:
				var y := 0.14 + i * 0.28
				if i >= 4 and i < 9:
					for a in [-1, 1]:
						_box(section, Vector3(a * 1.735, y, 0), Vector3(1.45, 0.281, 0.17), _shade(wood))
				else:
					_box(section, Vector3(0, y, 0), Vector3(4.92, 0.281, 0.17), _shade(wood))
			_solid(section, UP * 0.54, Vector3(4.96, 1.12, 0.2))
			_solid(section, UP * 2.95, Vector3(4.96, 0.87, 0.2))
			for a in [-1, 1]:
				_solid(section, Vector3(a * 1.735, 1.82, 0), Vector3(1.46, 1.4, 0.2))
				_box(section, Vector3(a * 1.02, 1.82, 0), Vector3(0.15, 1.57, 0.23), BEAM)
				_box(section, Vector3(a * 1.59, 1.82, 0.15), Vector3(0.85, 1.46, 0.11), _shade(tint))
				for k in 5:
					_box(section, Vector3(a * 1.59, 1.35 + k * 0.23, 0.214), Vector3(0.74, 0.145, 0.075), tint.lightened(0.1), Basis(RIGHT, -0.2))
			for y in [1.12, 2.52]:
				_box(section, UP * y, Vector3(2.34, 0.14, 0.33), BEAM)
			_box(section, Vector3(0, 1.07, -0.18), Vector3(2.26, 0.11, 0.37), LIGHT)
			for k in range(-3, 4):
				if prison or k == 0:
					_box(section, Vector3(k * 0.29, 1.82, 0), Vector3(0.069, 1.43, 0.069), IRON if prison else BEAM)
			_box(section, UP * 1.84, Vector3(2.02, 0.055, 0.055), BEAM)
			if prison:
				_solid(section, UP * 1.82, Vector3(2.02, 1.42, 0.1))
			_box(wall, Vector3(side * 1.06, 1.68, 0), Vector3(0.22, 3.37, 0.31), BEAM)
			for y in [0.21, 1.07, 2.53]:
				_box(wall, Vector3(side * 1.064, y, -0.157), Vector3(0.057, 0.056, 0.015), IRON)
			_box(section, UP * 0.2, Vector3(5, 0.27, 0.26), BEAM)
		if face < 0 or prison:
			_solid(wall, UP * 1.65, Vector3(2.1, 3.4, 0.2))
			for i in 8:
				_box(wall, Vector3((i - 3.5) * 0.25, 1.65, 0), Vector3(0.247, 3.36, 0.17), _shade(tint if face > 0 else wood))
			if face > 0:
				for y in [0.38, 1.2, 2.16]:
					_box(wall, UP * y + OUT * 0.08, Vector3(1.94, 0.21, 0.18), IRON.darkened(0.3))
				_box(wall, Vector3(0.65, 1.02, 0.21), Vector3(0.28, 0.2, 0.15), GOLD)
		else:
			_box(wall, UP * 2.96, Vector3(2.1, 0.8, 0.21), BEAM)
			_solid(wall, UP * 2.96, Vector3(2.1, 0.8, 0.22))
		if face > 0:
			if not town:
				_plaque(wall, Vector3(0, 2.82, 0.28), title, 0.39, tint)
			_lamp(wall, Vector3(-1.28, 2.05, 0.36))
	_lamp(n, UP * 2.78)
	var glow := OmniLight3D.new()
	n.add_child(glow)
	glow.position = UP * 2.58
	glow.omni_range = 7.6
	glow.light_energy = 1.35
	glow.light_color = Color("ffe0ad")
	if not town:
		_furnish(id, n)
	return n


func _furnish(id: String, n: Node3D) -> void:
	match id:
		"barracks":
			for x in [-15.6, -8.4]:
				for z in [9.2, 12.1]:
					_bed(Vector3(x, 0, z), -1 if x < -12 else 1)
			_barrack_front()
		"klink":
			_register("klink", "klink", Vector3(12, 1, 4.28), "The Klink")
			_table(n, Vector3(4.4, 0, -2.6), 1.7, 0.72)
			for k in 11:
				_box(n, Vector3(-2.0 + k * 0.134, 1.67, -4.316), Vector3(0.03, 0.27, 0.024), CANVAS)
				if k % 4 == 3:
					_box(n, Vector3(-2.2 + k * 0.134, 1.67, -4.3), Vector3(0.64, 0.028, 0.024), CANVAS, Basis(OUT, 0.36))
			_plaque(n, Vector3(0, 2.3, -4.25), "ENJOY YOUR STAY", 0.25, RED)
			_shape(n, "pole", Vector3(3.9, 1.03, -2.56), Vector3(0.17, 0.22, 0.17), IRON)
		"mess":
			_register("mess", "mess", Vector3(-12, 1.12, -7), "Mess counter")
			_table(n, Vector3(0, 0, 2), 3.1, 0.95)
			_table(n, Vector3(0, 0, -3.3), 5.1, 0.88)
			_plaque(n, Vector3(0, 0.72, 2.53), "BONES", 0.23, RED)
			for x in [-1.96, -1.1, 0.0, 1.1, 1.96]:
				_pot(n, Vector3(x, 0.92, -3.3))
			_pot(n, Vector3(0.93, 0.92, 2))
			for x in [-0.83, -0.22]:
				_box(n, Vector3(x, 1, 2), Vector3(0.46, 0.092, 0.1), CANVAS)
				for s in [-1, 1]:
					for k in [-1, 1]:
						_shape(n, "pole", Vector3(x + s * 0.216, 1, 2 + k * 0.063), Vector3.ONE * 0.15, CANVAS)
			for side in [-1, 1]:
				_table(n, Vector3(side * 4.2, 0, 0), 1.25, 4.1)
				_barrel(n, Vector3(side * 4.71, 0, -3.32))
			_checkers(_group(n, Vector3(4.2, 0.92, 0)))
			_ration_packs(_group(n, Vector3(-4.2, 0.92, 0), PI / 2))
		"office":
			_commandants_desk(n)
			_register("duty", "duty", Vector3(12, 1.14, -7), "Extra duty")
			_table(n, Vector3(0, 0, 2), 2.66, 1)
			_plaque(n, Vector3(0, 0.73, 2.52), "SIGN IN", 0.21, GREEN)
			for dx in [-0.89, -0.66, -0.43]:
				_box(n, Vector3(dx, 1.18, 2), Vector3(0.2, 0.5, 0.32), _shade(BLUE))
				_box(n, Vector3(dx, 1.23, 2.17), Vector3(0.16, 0.087, 0.022), CANVAS)
			_box(n, Vector3(0.15, 0.94, 2.18), Vector3(0.54, 0.057, 0.38), CANVAS, Basis(UP, 0.11))
			_lamp(n, Vector3(0.97, 1.15, 2))
			_box(n, Vector3(0, 1.8, -4.28), Vector3(4.26, 2.3, 0.16), BEAM)
			_box(n, Vector3(0, 1.8, -4.17), Vector3(4, 2.05, 0.08), CANVAS)
			for side in [-1, 1]:
				for i in [-1, 1]:
					_box(n, Vector3(side * 0.99, 1.8 + i * 0.47, -4.11), Vector3(1, 0.67, 0.02), _tint_for_map(side, i))
				_crate(n, Vector3(side * 4.8, 0, -3.4), PLANK)
				_crate(n, Vector3(side * 4.8, 0.84, -3.4), GREEN, false)


func _checkers(board: Node3D) -> void:
	_box(board, UP * 0.02, Vector3(1.1, 0.04, 1.1), BEAM)
	_box(board, UP * 0.042, Vector3(1, 0.004, 1), CANVAS)
	for row in 8:
		for file in range(row % 2, 8, 2):
			var square := Vector3((file - 3.5) / 8, 0.045, (row - 3.5) / 8)
			_box(board, square, Vector3(0.125, 0.005, 0.125), GREEN)
			if row in [3, 4]:
				continue
			var tint := RED if row < 3 else INK
			_shape(board, "pole", square + UP * 0.021, Vector3(0.101, 0.038, 0.101), tint)
			_shape(board, "pole", square + UP * 0.042, Vector3(0.077, 0.008, 0.077), tint.lightened(0.15))


func _commandants_desk(office: Node3D) -> void:
	var desk := _group(office, Vector3(0, 0, -2))
	_register("intel", "intel", office.transform * desk.position + UP * 1.1, "Commandant's desk")
	_table(desk, Vector3.ZERO, 2.64, 1.08)
	_box(desk, Vector3(0, 0.44, 0.38), Vector3(2.31, 0.69, 0.13), BEAM)
	_plaque(desk, Vector3(0, 0.53, 0.48), " COMMANDANT ", 0.18, GREEN)
	_box(desk, UP * 0.928, Vector3(1.42, 0.016, 0.91), GREEN.darkened(0.24))
	_desk_phone(_group(desk, Vector3(-0.97, 0.92, 0.06), 0.43))
	# Brass banker's lamp.
	var lamp := _group(desk, Vector3(0.98, 0.92, -0.15), -0.35)
	_shape(lamp, "pole", UP * 0.026, Vector3(0.33, 0.052, 0.33), IRON)
	_shape(lamp, "pole", UP * 0.27, Vector3(0.05, 0.5, 0.05), GOLD)
	_shape(lamp, "pole", UP * 0.54, Vector3(0.225, 0.45, 0.225), GREEN, Basis(OUT, PI / 2))
	_box(lamp, UP * 0.459, Vector3(0.4, 0.04, 0.21), Color("ffed99"))
	_dispatch = _folder(desk, false)
	_dossier = _folder(desk, true)
	set_intel_available(true, false)


func _desk_phone(phone: Node3D) -> void:
	var black := Color("25252e")
	_box(phone, UP * 0.061, Vector3(0.39, 0.12, 0.32), black)
	_box(phone, Vector3(0, 0.146, -0.091), Vector3(0.32, 0.149, 0.12), INK)
	var dial := _group(phone, Vector3(0, 0.128, 0.051))
	dial.rotation.x = 0.39
	_shape(dial, "pole", Vector3.ZERO, Vector3(0.199, 0.025, 0.199), LIGHT)
	_shape(dial, "pole", UP * 0.014, Vector3(0.079, 0.01, 0.079), CANVAS)
	for i in 10:
		var p := Vector3(0.071, 0.014, 0).rotated(UP, i * TAU / 10)
		_shape(dial, "pole", p, Vector3(0.026, 0.011, 0.026), black)
	_shape(phone, "pole", Vector3(0, 0.248, -0.088), Vector3(0.072, 0.406, 0.072), black, Basis(OUT, PI / 2))
	for side in [-1, 1]:
		_shape(phone, "rock", Vector3(0.197 * side, 0.215, -0.088), Vector3(0.151, 0.138, 0.151), black)


func _folder(desk: Node3D, large: bool) -> Node3D:
	var folder := _group(desk, Vector3(0, 0.936, 0.052), -0.11 if large else 0.14)
	var tint := RED if large else GOLD
	var height := 0.193 if large else 0.058
	if large:
		folder.scale = Vector3(1.32, 1, 1.32)
	_box(folder, UP * height / 2, Vector3(0.59, height, 0.44), CANVAS)
	for y in [0.01, height]:
		_box(folder, UP * y, Vector3(0.63, 0.02, 0.47), tint)
	_box(folder, Vector3(-0.174, height, -0.245), Vector3(0.221, 0.021, 0.063), tint)
	_box(folder, Vector3(-0.221, height / 2, 0), Vector3(0.051, height + 0.03, 0.477), BEAM)
	var stamp := _group(folder, Vector3(0.058, height + 0.013, 0), -0.18)
	stamp.rotation.x = -PI / 2
	_box(stamp, Vector3.ZERO, Vector3(0.386, 0.119, 0.005), CANVAS)
	_text(stamp, OUT * 0.005, "TOP SECRET" if large else "SECRET", 0.055 if large else 0.073, RED)
	return folder


func set_intel_available(normal: bool, large: bool) -> void:
	_dispatch.visible = normal and not large
	_dossier.visible = large


func _stockpile(base: Node3D, id: String, title: String, height: float, kind := "") -> Node3D:
	# Only the goods disappear. Keep the sign and interaction point for restock.
	var pile := _group(base, Vector3.ZERO)
	_loot[id] = pile
	_register(id, id if kind.is_empty() else kind, to_local(base.to_global(UP * height)), title)
	return pile


func update_harvest(loot_at: Dictionary, elapsed: float) -> void:
	# Each location has its own timer. Missing entries in older camps are ripe.
	for id in _loot:
		set_loot_available(id, elapsed >= loot_at.get(id, 0.0))


func set_loot_available(id: String, available: bool) -> void:
	_loot[id].visible = available


func _packages(pile: Node3D, item: String, layout: Array[Vector4]) -> void:
	# Reuse the held models, enlarged for readability. Each placement is x, y, z, yaw.
	var gear := Gear.new()
	for placement in layout:
		var pack := _group(pile, Vector3(placement.x, placement.y, placement.z), placement.w)
		pack.scale = Vector3.ONE * 1.7
		pack.translate_object_local(Vector3(0.048, -0.016, 0))
		gear.equipment(pack, item)
	gear.finish()


func _ration_packs(table: Node3D) -> void:
	_plaque(table, Vector3(0, -0.16, 0.64), "RATIONS", 0.24, RED)
	var pile := _stockpile(table, "rations", "Ration packs", 0.25)
	_packages(pile, "rations", [
		Vector4(-0.53, 0, 0.12, 0.12), Vector4(0, 0, 0.11, 0), Vector4(0.53, 0, 0.13, -0.19),
		Vector4(-0.25, 0.31, 0.11, -0.09), Vector4(0.26, 0.31, 0.12, 0.13),
	])


func _ammo_boxes(crate: Node3D) -> void:
	_plaque(crate, Vector3(0, 0.83, -0.51), " AMMO ", 0.23, GREEN)
	var pile := _stockpile(crate, "ammo", "Ammo boxes", 0.29)
	_packages(pile, "ammo", [
		Vector4(-0.3, 0, -0.13, -0.26), Vector4(0.3, 0, -0.13, -0.14),
		Vector4(0, 0, 0.23, -0.34),
	])


func _scrap_bin(bin: Node3D) -> void:
	const STEEL := Color("a5b7c4")
	# Shallow enough to leave the adjacent dig cell clear.
	_box(bin, UP * 0.32, Vector3(1.38, 0.64, 0.46), GREEN)
	_solid(bin, UP * 0.32, Vector3(1.38, 0.64, 0.46))
	_box(bin, UP * 0.63, Vector3(1.45, 0.08, 0.51), IRON)
	_box(bin, UP * 0.67, Vector3(1.32, 0.01, 0.4), INK)
	_plaque(bin, Vector3(0, 0.34, 0.24), "SCRAP", 0.21, BLUE)
	var pile := _stockpile(bin, "scrap", "Scrap metal", 0.8)
	for i in 4:
		var p := Vector3(0.02 + 0.14 * i, 0.74, -0.07)
		var axis := Basis(OUT, -0.19 * i)
		_shape(pile, "pole", p, Vector3(0.13, 0.42, 0.13), STEEL, axis)
		_shape(pile, "pole", p + axis.y * 0.21, Vector3(0.09, 0.01, 0.09), INK, axis)
	var hub := Vector3(-0.33, 0.79, 0.08)
	for i in 4:
		_box(pile, hub, Vector3(0.49, 0.095, 0.09), STEEL, Basis(OUT, PI / 4 * i))
	_shape(pile, "pole", hub, Vector3(0.39, 0.12, 0.39), STEEL, Basis(RIGHT, PI / 2))
	_shape(pile, "pole", hub + OUT * 0.06, Vector3(0.16, 0.02, 0.16), IRON, Basis(RIGHT, PI / 2))


func _barrack_front() -> void:
	_scrap_bin(_group(self, Vector3(-15.9, 0, 4.17), PI))
	var locker := _group(self, Vector3(-9.72, 0, 5.98), -0.26)
	_crate(locker, Vector3.ZERO, GREEN)
	_plaque(locker, Vector3(0, 0.4, 0.54), "SUPPLIES", 0.17, GREEN)
	_register("stash", "stash", Vector3(-9.72, 0.9, 5.98), "Supply chest")
	var board := _group(self, Vector3(-13.84, 0, 4.74))
	_box(board, UP * 1.71, Vector3(1.22, 1.51, 0.12), BEAM)
	_box(board, UP * 1.71 + OUT * 0.063, Vector3(1.13, 1.42, 0.04), GREEN)
	_text(board, Vector3(0, 2.19, 0.102), "CAMP RULES", 0.137)
	_box(board, Vector3(0, 2.058, 0.101), Vector3(0.91, 0.014, 0.014), CANVAS)
	for i in 2:
		var page := _group(board, Vector3(0.26 * (2 * i - 1), 1.64, 0.103))
		page.rotation.z = 0.11 if i else -0.19
		_box(page, Vector3.ZERO, Vector3(0.41, 0.61, 0.025), CANVAS)
		_shape(page, "pole", Vector3(0, 0.25, 0.04), Vector3(0.064, 0.069, 0.064), RED, Basis(RIGHT, PI / 2))
		for j in 5:
			_box(page, Vector3(0, 0.14 - j * 0.084, 0.017), Vector3(0.25 if j % 2 else 0.31, 0.026, 0.011), BEAM)
	_register("sign", "sign", Vector3(-13.84, 1.7, 4.87), "Camp rules")
	var frame := _group(self, Vector3(-12, 0, 4.82))
	_plaque(frame, UP * 2.85, "MIND THE FLOOR", 0.17, BLUE)
	_box(frame, Vector3(1.8, 1.83, 0), Vector3(1.16, 0.17, 0.13), BEAM)
	for i in 3:
		var x := 1.42 + i * 0.38
		_shape(frame, "pole", Vector3(x, 1.83, 0.107), Vector3(0.078, 0.22, 0.078), GOLD, Basis(RIGHT, PI / 2))
		if i != 1:
			var hat := _group(frame, Vector3(x, 1.847, 0.21))
			hat.rotation.z = -0.21 if i else 0.3
			hat.rotation.x = -0.29
			_shape(hat, "pole", Vector3.ZERO, Vector3(0.335, 0.16, 0.36), BLUE)
			_shape(hat, "pole", Vector3(0, -0.055, 0.14), Vector3(0.34, 0.031, 0.31), INK)
			_box(hat, Vector3(0, 0.016, 0.17), Vector3(0.059, 0.068, 0.018), GOLD)
	for dx in [-1.94, -1.67]:
		var boot := _group(frame, Vector3(dx, 0, 0.42), 0.34 if dx < -1.9 else 0.15)
		_box(boot, Vector3(0, 0.1, 0), Vector3(0.209, 0.18, 0.4), INK)
		_box(boot, Vector3(0, 0.24, -0.1), Vector3(0.209, 0.37, 0.2), IRON)
		_box(boot, Vector3(0, 0.39, -0.1), Vector3(0.225, 0.075, 0.224), BEAM)


func _tint_for_map(x: int, z: int) -> Color:
	return BLUE if x + z == 0 else RED


func _crate(n: Node3D, p: Vector3, tint: Color, solid := true) -> void:
	_box(n, p + UP * 0.42, Vector3(1.3, 0.81, 0.94), tint)
	for y in [0.09, 0.75]:
		_box(n, p + UP * y, Vector3(1.36, 0.14, 0.99), tint.lightened(0.18))
	for s in [-1, 1]:
		_box(n, p + Vector3(s * 0.42, 0.42, 0), Vector3(0.094, 0.86, 1), IRON)
		_box(n, p + Vector3(0, 0.61, s * 0.52), Vector3(0.19, 0.23, 0.069), GOLD)
	if solid:
		_solid(n, p + UP * 0.42, Vector3(1.36, 0.84, 1))


func _barrel(n: Node3D, p: Vector3) -> void:
	_shape(n, "pole", p + UP * 0.53, Vector3(0.92, 1.07, 0.92), PLANK)
	for y in [0.19, 0.86]:
		_shape(n, "pole", p + UP * y, Vector3(0.96, 0.1, 0.96), IRON)
	_solid(n, p + UP * 0.53, Vector3(0.86, 1.06, 0.86))


func _pot(n: Node3D, p: Vector3) -> void:
	_shape(n, "pole", p + UP * 0.22, Vector3(0.62, 0.42, 0.62), IRON)
	_shape(n, "pole", p + UP * 0.42, Vector3(0.7, 0.07, 0.7), IRON.lightened(0.2))
	_shape(n, "pole", p + UP * 0.46, Vector3(0.58, 0.02, 0.58), GOLD)
	for s in [-1, 1]:
		_box(n, p + Vector3(0.34 * s, 0.31, 0), Vector3(0.16, 0.09, 0.13), INK)


func _table(n: Node3D, p: Vector3, w: float, d: float) -> void:
	for x in [-1, 1]:
		for z in [-1, 1]:
			_box(n, p + Vector3(x * (w / 2 - 0.13), 0.42, z * (d / 2 - 0.13)), Vector3(0.14, 0.84, 0.14), BEAM)
	_box(n, p + UP * 0.85, Vector3(w, 0.14, d), LIGHT)
	_box(n, p + UP * 0.72, Vector3(w - 0.16, 0.15, d - 0.13), PLANK)
	_solid(n, p + UP * 0.46, Vector3(w, 0.92, d))


# Destructibles own an independent render root and an upright collision body.
# Reapplying a snapshot is idempotent, and repairs restore each stolen brace.
func _destructible(id: String, kind: String, title: String, p: Vector3, size: Vector3, parts: int) -> Node3D:
	var node := _group(self, p)
	var hit := _solid(self, p + UP * size.y * 0.5, size)
	# The legs spread outward. A round footprint lets the player approach
	# any face without a box corner obscuring the interaction target.
	if kind == "tower":
		var base := CylinderShape3D.new()
		base.height = size.y
		base.radius = 1.39
		hit.get_child(0).shape = base
	var slats := []
	for i in parts:
		slats.append(_group(node, Vector3.ZERO))
	_structures[id] = {"root": node, "hit": hit, "slats": slats, "tween": null, "count": 0}
	_register(id, kind, p + UP * minf(1, size.y), title, parts)
	return node


func set_damage(id: String, count: int) -> void:
	if not _structures.has(id):
		return
	var item: Dictionary = _structures[id]
	var node: Node3D = item.root
	var total: int = item.slats.size()
	count = clampi(count, 0, total)
	if item.count == count:
		return
	var ruined := count == total
	var was_intact: bool = item.count < total
	var last_board: bool = ruined and item.count == total - 1
	item.count = count
	for i in total:
		item.slats[i].visible = i >= count
	if id in _towers:
		if ruined:
			_towers[id].lamp.update(0.0,false)
		item.hit.collision_layer = 0 if ruined or not node.visible else 1
	else:
		item.hit.set_deferred("collision_layer", 0 if ruined else 1)
	if is_instance_valid(item.tween):
		item.tween.kill()
	var turn := 1.0 if node.position.x < 0 else -1.0
	var tilt := 0.078 * turn * count / total
	var squash := Vector3(1, 0.092, 1) if ruined else Vector3.ONE
	if not is_inside_tree() or not was_intact:
		node.scale = squash
		node.rotation.z = tilt
		return
	var tween := node.create_tween()
	item.tween = tween
	tween.tween_property(node, "rotation:z", turn * (0.23 if ruined else 0.089), 0.13)
	tween.tween_property(node, "rotation:z", tilt, 0.43).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "scale", squash, 0.38).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if last_board and DisplayServer.get_name() != "headless":
		tween.parallel().tween_callback(_splinters.bind(node.position, total)).set_delay(0.22)


func _splinters(at: Vector3, boards: int) -> void:
	# Local-only burst on a live break. Loading a saved wreck stays quiet.
	var burst := CPUParticles3D.new()
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 0.96
	burst.amount = 7 * boards
	burst.lifetime = 0.79
	burst.direction = UP
	burst.spread = 62
	burst.initial_velocity_min = 2.1
	burst.initial_velocity_max = 5.6
	burst.angular_velocity_min = -600
	burst.angular_velocity_max = 600
	burst.gravity = Vector3.DOWN * 14
	burst.scale_amount_min = 0.38
	burst.scale_amount_max = 1.0
	var chip := BoxMesh.new()
	chip.size = Vector3(0.031, 0.076, 0.21)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LIGHT
	chip.material = mat
	burst.mesh = chip
	burst.position = at + UP * 0.42
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.emitting = true


func _bed(p: Vector3, dir: int) -> void:
	var id := "bed_%s_%s" % [int(p.x), int(p.z)]
	var n := _destructible(id, "bed", "Bunk bed", p, Vector3(2.38, 1.67, 1.14), 4)
	for x in [-1, 1]:
		for z in [-1, 1]:
			_box(n, Vector3(x * 1.14, 0.97, z * 0.53), Vector3(0.135, 1.97, 0.135), BEAM)
		for i in 2:
			var y := 0.33 + i * 1.09
			var post: Node3D = _structures[id].slats[i * 2 + (1 if x > 0 else 0)]
			_box(post, Vector3(0, y, x * 0.53), Vector3(2.33, 0.18, 0.122), LIGHT)
			for side in [-1, 1]:
				_box(post, Vector3(side * 0.93, y, x * 0.597), Vector3(0.05, 0.05, 0.023), IRON)
			_box(n, Vector3(x * 1.14, y + 0.19, 0), Vector3(0.1, 0.36, 1.05), PLANK)
	for y in [0.33, 1.42]:
		_box(n, UP * (y + 0.13), Vector3(2.2, 0.19, 1), CANVAS)
		_box(n, Vector3(0.74 * dir, y + 0.29, 0), Vector3(0.43, 0.15, 0.75), Color.WHITE, Basis(OUT, 0.09 * dir))
		_box(n, Vector3(-0.35 * dir, y + 0.21, 0), Vector3(1.5, 0.115, 1.05), BLUE)
		for i in [0.11, 0.24]:
			_box(n, Vector3(i * dir, y + 0.215, 0), Vector3(0.066, 0.119, 1.06), CANVAS)


func _tower(sx: int, sz: int) -> void:
	var id := "tower_%d_%d" % [sx, sz]
	var p := Vector3(sx * 21, 0, sz * 15)
	var n := _destructible(id, "tower", "Watchtower", p, Vector3(2.6, 6.9, 2.6), 8)
	for side in 4:
		var rot := Basis(UP, PI * 0.5 * side)
		var base := Vector3(1.22, 0, 1.22)
		_line(n, rot * base, rot * Vector3(0.95, 5.2, 0.95), 0.26, PLANK)
		_box(n, rot * Vector3(0.98, 6.31, 0.98), Vector3(0.2, 2.54, 0.2), LIGHT)
		_box(n, rot * Vector3(0, 1.88, 1.16), Vector3(2.44, 0.17, 0.17), BEAM, rot)
		for tier in 2:
			for k in 2:
				var s := k * 2 - 1
				var strut: Node3D = _structures[id].slats[tier * 4 + (side + k * 2) % 4]
				var low := Vector3(s * (1.12 - tier * 0.1), 0.18 + tier * 1.82, 1.19 - tier * 0.1 + k * 0.11)
				var high := Vector3(-s * (1.07 - tier * 0.12), 1.91 + tier * 3.17, 1.11 - tier * 0.14 + k * 0.11)
				_line(strut, rot * low, rot * high, 0.16, LIGHT if k else PLANK)
		for i in 4:
			_box(n, rot * Vector3(0, 5.23 + i * 0.23, 1.22), Vector3(2.49, 0.222, 0.16), _shade(PLANK), rot)
		_box(n, rot * Vector3(0, 6.06, 1.22), Vector3(2.65, 0.13, 0.25), LIGHT, rot)
	_box(n, UP * 5.04, Vector3(2.68, 0.25, 2.68), BEAM)
	_box(n, UP * 7.49, Vector3(3.04, 0.21, 3.04), BEAM)
	_shape(n, "roof", UP * 8.12, Vector3(4.35, 1.17, 4.35), Color("bb5835"))
	_line(n, UP * 8.45, UP * 9.58, 0.21, IRON)
	_shape(n, "pole", UP * 8.91, Vector3(0.48,0.13,0.48), GOLD)
	var lamp := Watchlight.new()
	n.add_child(lamp)
	lamp.position = UP*9.56
	lamp.build(self,p,TOWER_ORDER.find(id))
	_towers[id] = {"lamp":lamp,"prop":props[id]}


func tower_site(id:String) -> Vector3:
	return _towers[id].prop.pos


func set_security(tier:int,blocked:Dictionary={}) -> bool:
	# A new tower waits until its footprint is clear. Keep each physical
	# structure intact across snapshots so a looted tower stays looted.
	var changed := false
	for i in TOWER_ORDER.size():
		var id:String = TOWER_ORDER[i]
		var structure:Dictionary = _structures[id]
		var present:bool = props.has(id)
		var needed:bool = i<INITIAL_TOWERS+tier and (present or not blocked.has(id))
		if present==needed:
			continue
		changed = true
		if needed:
			props[id] = _towers[id].prop
		else:
			props.erase(id)
			_towers[id].lamp.update(0.0,false)
		structure.root.visible = needed
		structure.hit.collision_layer = 1 if needed and structure.count<structure.slats.size() else 0
	return changed


func update_lights(elapsed:float,night:bool) -> void:
	for id in _towers:
		if props.has(id):
			_towers[id].lamp.update(elapsed,night and _structures[id].count<props[id].max)


func in_spotlight(point:Vector3) -> bool:
	for tower in _towers.values():
		if tower.lamp.reaches(point):
			return true
	return false


func _kennel() -> void:
	# Three open stalls face the parade ground. Keep the approach along
	# z=14 and all three dog home cells clear on the one-metre patrol grid.
	var house := _group(self,Vector3(-3,0,15.85),PI)
	house.name = "Kennel"
	_solid(house,Vector3(0,0.89,-1.34),Vector3(6.12,1.78,0.14))
	for i in 8:
		_box(house,Vector3(0,i*0.221+0.11,-1.34),Vector3(6.1,0.213,0.14),PLANK)
	for j in [-3,-1,1,3]:
		_solid(house,Vector3(j,0.91,0),Vector3(0.13,1.82,2.69))
		for side in [-1,1]:
			_box(house,Vector3(j,0.91,side*1.32),Vector3(0.17,1.82,0.17),BEAM)
			_box(house,Vector3(j,0.13,side*1.32),Vector3(0.21,0.26,0.21),IRON)
		for i in 8:
			_box(house,Vector3(j,i*0.221+0.11,0),Vector3(0.104,0.213,2.57),LIGHT)
	for side in [-1,1]:
		var angle:float = side*0.34
		var slope := Basis(RIGHT,angle)
		var roof := Vector3(0,2.02,side*0.80)
		var size := Vector3(6.56,0.16,1.72)
		var cover := _solid(house,roof,size)
		cover.rotation.x = angle
		_box(house,roof,size,RED,slope)
		for i in 9:
			_box(house,roof+Vector3((i-4)*0.8,0.10,0),Vector3(0.048,0.065,1.72),RED.lightened(0.22),slope)
		for end in [-1,1]:
			_box(house,roof+RIGHT*3.26*end,Vector3(0.14,0.21,1.74),CANVAS,slope)
	_box(house,UP*2.31,Vector3(6.71,0.12,0.15),BEAM)
	_box(house,Vector3(0,1.68,1.49),Vector3(6.45,0.24,0.17),BEAM)
	_plaque(house,Vector3(0,1.71,1.66),"KENNEL",0.234,GREEN)
	for i in [-2,0,2]:
		var bed := _group(house,Vector3(i,0,-0.46))
		_box(bed,UP*0.074,Vector3(1.53,0.148,1.18),GOLD)
		for side in [-1,1]:
			_box(bed,Vector3(side*0.77,0.119,0),Vector3(0.083,0.238,1.34),BEAM)
			_box(bed,Vector3(0,0.09,side*0.62),Vector3(1.56,0.18,0.085),BEAM)
		var bowl := Vector3(i+0.65,0.075,1.05)
		_shape(house,"pole",bowl,Vector3(0.42,0.15,0.42),BLUE)
		_shape(house,"pole",bowl+UP*0.08,Vector3(0.37,0.026,0.37),CANVAS)
		_shape(house,"pole",bowl+UP*0.094,Vector3(0.297,0.018,0.297),Color("65c3db"))
	for x in [-2,2]:
		var badge := _group(house,Vector3(x,1.68,1.59))
		_box(badge,Vector3.ZERO,Vector3(0.48,0.089,0.046),CANVAS)
		for side in [-1,1]:
			for half in [-1,1]:
				_shape(badge,"pole",Vector3(0.23*side,half*0.049,0),Vector3(0.121,0.05,0.121),CANVAS,Basis(RIGHT,PI/2))


func _yard() -> void:
	# Chalk on the parade ground
	for i in 56:
		var rot := Basis(UP, TAU * i / 56)
		_box(self, rot * Vector3(0, 0.01, 4), Vector3(0.398, 0.012, 0.138), _shade(CANVAS, 0.06), rot)
	for x in [-2, -1, 0, 1, 2]:
		for z in [-1, 1]:
			_box(self, Vector3(x * 1.16, 0.012, z), Vector3(0.57, 0.014, 0.14), CANVAS)
	var signpost := _group(self, Vector3(4.81, 0, 2.5), -2.02)
	_box(signpost, UP * 0.77, Vector3(0.16, 1.62, 0.16), BEAM)
	_plaque(signpost, UP * 1.45 + OUT * 0.1, "ROLL CALL", 0.229, RED)
	_solid(signpost, UP * 0.77, Vector3(0.19, 1.53, 0.19))
	for side in [-1, 1]:
		var bench_id := "bench_%d" % side
		var bench := _destructible(bench_id, "bench", "Yard bench", Vector3(8.34 * side, 0, -3.48), Vector3(2.46, 1, 0.69), 3)
		for s in [-1, 1]:
			_box(bench, Vector3(s * 1.03, 0.23, 0), Vector3(0.18, 0.46, 0.67), BEAM)
			_box(bench, Vector3(s * 1.03, 0.57, -0.26), Vector3(0.15, 1.14, 0.15), BEAM)
		for i in 3:
			var rest := i == 0
			var pos := Vector3(0, 0.94, -0.25) if rest else Vector3(0, 0.51, -0.39 + i * 0.33)
			var size := Vector3(2.42, 0.26, 0.14) if rest else Vector3(2.42, 0.13, 0.31)
			_box(_structures[bench_id].slats[i], pos, size, _shade(LIGHT))
		var rack_id := "rack_%d" % side
		var rack := _destructible(rack_id, "wood", "Laundry rack", Vector3(4 * side, 0, -12.35), Vector3(2.03, 2.05, 0.35), 4)
		for s in [-1, 1]:
			_box(rack, Vector3(s * 0.98, 1.04, 0), Vector3(0.14, 2.12, 0.14), BEAM)
			_box(rack, Vector3(s * 0.98, 0.095, 0), Vector3(0.18, 0.19, 1.34), PLANK)
			for k in 2:
				_line(_structures[rack_id].slats[k + int(s > 0) * 2], Vector3(s * 0.98, 0.82, 0), Vector3(s * 0.98, 0.13, 0.55 * (k * 2 - 1)), 0.13, LIGHT)
		_box(rack, UP * 1.9, Vector3(2.32, 0.16, 0.16), PLANK)
		for i in 3:
			var p := Vector3((i - 1) * 0.58, 1.89, 0)
			if i==1:
				var hanger := _group(rack,p-UP*0.452)
				_loot[rack_id] = hanger
				var jacket := preload("res://gear.gd").new()
				preload("res://props_kit.gd").shirt(jacket,hanger,Vector3.ZERO,false)
				jacket.finish()
				hanger.scale = Vector3(1.52,2.48,1.5)
				continue
			_box(rack, p - UP * 0.44, Vector3(0.49, 0.87, 0.2), CANVAS)
			_box(rack, p - UP * 0.74, Vector3(0.5, 0.07, 0.21), RED)
			for s in [-1, 1]:
				_box(rack, p + RIGHT * 0.16 * s, Vector3(0.047, 0.21, 0.24), LIGHT)
		# Signal flags across each side of the parade ground.
		_flags(Vector3(5.96 * side, 3.28, -4.42), Vector3(5.96 * side, 3.28, 4.42))


func _flags(a: Vector3, b: Vector3) -> void:
	var start := a
	for k in 16:
		var t := float(k + 1) / 16.0
		var end := a.lerp(b, t) - UP * (sin(t * PI) * 0.51)
		_line(self, start, end, 0.024, BEAM)
		_shape(self, "roof", (start + end) * 0.5 - UP * 0.205, Vector3(0.07, 0.41, 0.53), [RED, CANVAS, BLUE, GOLD][k % 4], Basis(RIGHT, PI))
		start=end


static func in_bunker(pos: Vector3) -> bool:
	var d := pos - BUNKER
	return d.y >= -0.5 and d.y < 2.78 and absf(d.x) < BUNKER_WIDTH / 2 and absf(d.z) < BUNKER_DEPTH / 2


func _ammunition_bunker() -> void:
	# Face the parade ground. Leave the east-west patrol lane at z=14 open.
	const CONCRETE := Color("838d83")
	const OLIVE := Color("596142")
	const DOOR := 2.2
	var n := _group(self, BUNKER, PI)
	n.name = "AmmunitionBunker"
	var front := BUNKER_DEPTH / 2 - 0.1
	var panel := (BUNKER_WIDTH - DOOR) / 2
	var sections := [
		[Vector3(0, 1.39, -front), Vector3(BUNKER_WIDTH, 2.78, 0.2)],
		[Vector3(0, 2.51, front), Vector3(DOOR, 0.54, 0.2)],
		[Vector3(0, 2.91, 0), Vector3(BUNKER_WIDTH + 0.27, 0.26, BUNKER_DEPTH + 0.25)],
	]
	for side in [-1, 1]:
		var x: float = (BUNKER_WIDTH / 2 - 0.1) * side
		sections.append([Vector3(x, 1.39, 0), Vector3(0.2, 2.78, BUNKER_DEPTH - 0.4)])
		sections.append([Vector3((DOOR + panel) * 0.5 * side, 1.39, front), Vector3(panel, 2.78, 0.2)])
		_box(n, Vector3(x, 1.39, front + 0.11), Vector3(0.21, 2.78, 0.11), IRON)
		var jamb := Vector3((DOOR / 2 + 0.078) * side, 1.13, front + 0.08)
		_box(n, jamb, Vector3(0.16, 2.26, 0.34), INK)
		for i in 8:
			_box(n, jamb + Vector3(0, i * 0.27 - 0.95, 0.176), Vector3(0.187, 0.125, 0.016),
				GOLD, Basis(OUT, side * 0.52))
		for level in (2 if side < 0 else 1):
			var crate := Vector3(side * 1.64, 0.86 * level, -0.75)
			_crate(n, crate, OLIVE)
			if side > 0:
				_ammo_boxes(_group(n, crate + UP * 0.86))
			else:
				_text(n, crate + Vector3(0, 0.33, 0.49), "RESERVE", 0.146)
	for section in sections:
		_box(n, section[0], section[1], CONCRETE)
		_solid(n, section[0], section[1])
	# A staggered row of sandbags along the low concrete roof.
	for level in 2:
		for k in (7 - level):
			var p := Vector3((k - 3 + 0.5 * level) * 0.77, 3.15 + level * 0.21, 1.15)
			_shape(n, "rock", p, Vector3(0.83, 0.25, 0.66), _shade(Color("b5a773")))
	_plaque(n, Vector3(0, 2.54, front + 0.17), "AMMO BUNKER", 0.298, RED)
	_plaque(n, Vector3(1.89, 1.54, front + 0.18), "OFF LIMITS", 0.154, RED)
	_box(n, Vector3(-1.9, 1.52, front + 0.15), Vector3(0.74, 0.74, 0.054), GOLD, Basis(OUT, PI/4))
	_text(n, Vector3(-1.9, 1.52, front + 0.19), "!", 0.7, INK)
	_lamp(n, Vector3(0, 2.49, 0))
	var glow := OmniLight3D.new()
	n.add_child(glow)
	glow.position = UP * 2.26
	glow.omni_range = 3.8
	glow.light_energy = 1.5
	glow.light_color = Color("ffdf9f")


func _rendezvous() -> void:
	var post := _group(self, CONTACT, 0.84)
	_register("spy", "spy", CONTACT + UP * 1.25, "American spy")
	var agent := preload("res://contact.gd").new()
	post.add_child(agent)
	agent.rotation.y = PI
	agent.build("spy", 1)
	# Stop feet and new dig sites without intercepting interaction rays.
	_solid(post, UP * 0.46, Vector3(0.59, 0.92, 0.49))
	var mailbox := _group(post, Vector3(1.25, 0, -0.2))
	_solid(mailbox, UP * 0.83 + OUT * 0.19, Vector3(0.67, 1.66, 0.55))
	_box(mailbox, UP * 1.42, Vector3(0.19, 2.84, 0.19), BEAM)
	_box(mailbox, UP * 1.28 + OUT * 0.22, Vector3(0.67, 0.75, 0.48), BLUE)
	_box(mailbox, UP * 1.66 + OUT * 0.22, Vector3(0.72, 0.11, 0.54), INK)
	_box(mailbox, UP * 1.47 + OUT * 0.47, Vector3(0.47, 0.075, 0.025), INK)
	_box(mailbox, UP * 1.19 + OUT * 0.47, Vector3(0.33, 0.2, 0.025), CANVAS)
	for side in [-1, 1]:
		_line(mailbox, Vector3(0, 1.16, 0.484), Vector3(side * 0.16, 1.28, 0.484), 0.014, BLUE)
	_plaque(mailbox, UP * 2.31 + OUT * 0.1, "POST", 0.27, BLUE)
	_lamp(mailbox, UP * 3.02)


func _village() -> void:
	for side in [-1, 1]:
		var shop: bool = side < 0
		var key := "shop" if shop else "buyer"
		var tint := GREEN if shop else BLUE
		var title := "GENERAL STORE" if shop else "EXPORT OFFICE"
		var house := _building(key, title, side * 9, Region.TOWN.z, tint, true)
		_register(key, key, Vector3(side * 9, 1.21, Region.TOWN.z + 2), "General store" if shop else "Village buyer")
		_table(house, OUT * 2, 3.6, 0.95)
		_plaque(house, Vector3(0, 0.78, 2.54), "TRADE" if shop else "SELL", 0.29, tint)
		_box(house, Vector3(0.99, 1.13, 2), Vector3(0.61, 0.41, 0.52), INK)
		_box(house, Vector3(0.99, 1.38, 2.03), Vector3(0.49, 0.18, 0.08), GOLD)
		_lamp(house, Vector3(-1.22, 1.13, 1.93))
		for i in 15:
			var p := Vector3((i - 7) * 0.36, 2.67, 5.3)
			var color: Color = CANVAS if i % 2 else tint
			_box(house, p, Vector3(0.36, 0.102, 1.71), color, Basis(RIGHT, 0.21))
			_box(house, p + Vector3(0, -0.31, 0.805), Vector3(0.36, 0.27, 0.088), color)
		_plaque(house, Vector3(0, 2.72, 6.22), title, 0.39, tint)
		for i in [-1, 1]:
			_barrel(house, Vector3(i * 4.41, 0, 5.34))
			_crate(house, Vector3(i * 3.8, 0, -2.82), PLANK)
			_crate(house, Vector3(i * 4.83, 0, -1.52), tint)
			_crate(house, Vector3(i * 4.83, 0.86, -1.52), PLANK, false)
		_table(house, Vector3(0, 0, -3.38), 4.32, 0.86)
		for i in 8:
			var pos := Vector3(0.45 * (i - 3.5), 1.18, -3.38)
			_box(house, pos, Vector3(0.41, 0.56, 0.62), _shade(PLANK))
			_box(house, pos + OUT * 0.31, Vector3(0.24, 0.15, 0.018), CANVAS)
		_fir(house, Vector3(side * 7.6, 0, 2.14), 9.6)
		_fir(house, Vector3(side * 8.9, 0, -2.36), 6.6)
	_flags(Vector3(-3.06, 3.4, Region.TOWN.z + 4.5), Vector3(3.06, 3.4, Region.TOWN.z + 4.5))
