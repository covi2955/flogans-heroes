extends Node3D
## The host rolls for cave-ins. Both host and clients
## build the same small collision and render chunks from the replicated cells.

const Region = preload("res://region.gd")
const Disguises = preload("res://disguises.gd")
const CELL := 3.0
const HALF := CELL / 2.0
const DEPTH := CELL
const ROOF := -0.45
const SHAFT := 0.9
const LIMIT := int(Region.EXTENT / CELL)
const CHUNK := 5
const DIRECTIONS := [Vector3i.RIGHT, Vector3i.BACK, Vector3i.LEFT, Vector3i.FORWARD]
const CROSSING_CHANCE := 0.05
const HOURLY_CHANCE := 0.02
const BRACE_REACH := 3
# Keep the legacy durability field for old saves. It no longer decays.
const LIFE := 100.0
const DEBRIS_LIMIT := 12
const EARTH := Color("875238")
const SOIL := Color("af7347")
const SAND := Color("d5995c")
const DARK := Color("593523")
const TURF := Color("afad52")
const GRASS := Color("79933e")
const TRACK := Color("c49661")
const TARMAC := Color("697872")
const BOARDS := Color("c2844c")
const METAL := Color("4e5350")

var cells: Dictionary = {}
var _chunks: Dictionary = {}
var _open_shafts: Dictionary[Vector3i, Vector2] = {}
var _material := StandardMaterial3D.new()
var _traffic: Dictionary = {}
var _supported: Dictionary = {}
var _support_dirty := true
var _ground_colors: Dictionary[Vector3, Color] = {}
var _cave_rng := RandomNumberGenerator.new()


# Decorative details can share a draw call with solid geometry, while only
# the marked faces enter the physics engine.
class Batch:
	# Screen-space error thresholds. Roughly 28 m and 54 m at the default
	# gameplay FOV, 720p and a 1 px viewport mesh LOD threshold.
	const THIN_GRASS := 0.058
	const GROUND_ONLY := 0.112

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var collision := PackedVector3Array()
	var _middle := PackedInt32Array()
	var _far := PackedInt32Array()
	var _end_scatter := 0

	func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, solid := false) -> void:
		var normal := (c - a).cross(b - a).normalized()
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		for i in 3:
			normals.append(normal)
			colors.append(tint)
		if solid:
			collision.append(a)
			collision.append(b)
			collision.append(c)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, solid := false) -> void:
		tri(a, b, c, tint, solid)
		tri(a, c, d, tint, solid)

	func flat(lo: Vector3, hi: Vector3, tint: Color, solid := false, ceiling := false) -> void:
		var b := Vector3(hi.x, lo.y, lo.z)
		var d := Vector3(lo.x, lo.y, hi.z)
		if ceiling:
			quad(lo, d, hi, b, tint, solid)
		else:
			quad(lo, b, hi, d, tint, solid)

	func box(at: Vector3, size: Vector3, tint: Color) -> void:
		var lo := at - size * 0.5
		var hi := at + size * 0.5
		var a := Vector3(hi.x, lo.y, lo.z)
		var b := Vector3(hi.x, lo.y, hi.z)
		var c := Vector3(lo.x, lo.y, hi.z)
		var up := Vector3.UP * size.y
		quad(lo + up, a + up, hi, c + up, tint.lightened(0.08))
		quad(lo, c, b, a, tint.darkened(0.18))
		quad(lo, a, a + up, lo + up, tint)
		quad(a, b, hi, a + up, tint)
		quad(b, c, c + up, hi, tint)
		quad(c, lo, lo + up, c + up, tint)

	# Keep road markings, boards and the entire walkable slab at every range.
	# Only scattered flecks and grass can be skipped. These index lists share
	# one vertex buffer and the renderer selects one per chunk and camera.
	func retain_ground() -> void:
		var indices := PackedInt32Array(range(_end_scatter, vertices.size()))
		_middle.append_array(indices)
		_far.append_array(indices)
		_end_scatter = vertices.size()

	func retain_blade(start: int) -> void:
		_middle.append_array(PackedInt32Array(range(start, vertices.size())))

	func finish_scatter() -> void:
		_end_scatter = vertices.size()

	func ground_lods() -> Dictionary:
		if _end_scatter == 0:
			return {}
		retain_ground()
		if _middle.size() == vertices.size():
			return {}
		var lods := {THIN_GRASS: _middle}
		if _far.size() < _middle.size():
			lods[GROUND_ONLY] = _far
		return lods

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var lods := ground_lods()
		if not lods.is_empty():
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(vertices.size()))
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		return result


func _ready() -> void:
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.95
	var count := ceili(float(LIMIT * 2 + 1) / CHUNK)
	for x in count:
		for z in count:
			_rebuild(Vector3i(x, 0, z))
	# Surface sections already include all saved shaft openings.
	var caves := {}
	for cell: Vector3i in cells:
		caves[_section_for(cell)] = true
		_track_shaft(cell,cells[cell])
	for section in caves:
		_rebuild(section)
	_boundary()


# Voxel coordinates name the floor, so the first excavation spans -3…0.
# A walking player on the surface targets the first voxel beneath them.
func cell_at(pos: Vector3) -> Vector3i:
	return Vector3i(roundi(pos.x / CELL), mini(-1, roundi(pos.y / DEPTH)), roundi(pos.z / CELL))


func can_dig(cell: Vector3i) -> bool:
	return absi(cell.x) < LIMIT and absi(cell.z) < LIMIT and cell.y < 0


func dig(cell: Vector3i, open: bool) -> void:
	if not can_dig(cell) or (open and cell.y < -1 and not cells.has(cell + Vector3i.UP)):
		return
	if cells.has(cell) and (not open or cells[cell].open):
		return
	var previous: Dictionary = cells.get(cell, {}).duplicate()
	if cells.has(cell):
		cells[cell].open = true
	else:
		cells[cell] = {"open": open, "braced": false, "hidden": false, "disguise": 0, "life": LIFE}
	_refresh({cell: previous})


func install(cell: Vector3i, tier: int) -> void:
	if not cells.has(cell) or not cells[cell].open or Disguises.cost(tier) == 0:
		return
	var previous: Dictionary = cells[cell].duplicate()
	cells[cell].disguise = tier
	cells[cell].hidden = true
	_refresh({cell: previous})


func cover(cell: Vector3i, hidden: bool) -> void:
	if cells.has(cell) and cells[cell].open and cells[cell].get("hidden", false) != hidden:
		var previous: Dictionary = cells[cell].duplicate()
		if hidden and not cells[cell].get("disguise", 0):
			cells[cell].disguise = 1
		cells[cell].hidden = hidden
		_refresh({cell: previous})


func brace(cell: Vector3i) -> void:
	if cells.has(cell) and not cells[cell].braced:
		var previous: Dictionary = cells[cell].duplicate()
		cells[cell].braced = true
		cells[cell].life = LIFE
		_refresh({cell: previous})


func collapse(cell: Vector3i) -> void:
	collapse_many([cell])


func collapse_many(removed: Array) -> void:
	var dirty := {}
	for cell: Vector3i in removed:
		if cells.has(cell):
			dirty[cell] = cells[cell]
			cells.erase(cell)
	var lost := dirty.keys()
	for cell: Vector3i in lost:
		# A severed shaft now terminates at intact soil.
		var under := cell + Vector3i.DOWN
		if cells.has(under):
			dirty[under] = cells[under].duplicate()
			cells[under].open = false
			cells[under].hidden = false
			cells[under].disguise = 0
	_refresh(dirty)
	for i in mini(lost.size(), DEBRIS_LIMIT):
		_debris(lost[i])


func _debris(cell: Vector3i) -> void:
	if not is_node_ready() or DisplayServer.get_name() == "headless":
		return
	# A brief fountain of earth marks a failed roof on both peers. Particles
	# are cosmetic, never replicated bodies or additional sources of dirt.
	var puff := CPUParticles3D.new()
	var clod := BoxMesh.new()
	var clay := StandardMaterial3D.new()
	clay.albedo_color = SOIL
	clod.material = clay
	clod.size = Vector3(0.15, 0.13, 0.18)
	puff.mesh = clod
	puff.one_shot = true
	puff.amount = 19
	puff.lifetime = 0.72
	puff.explosiveness = 0.93
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(0.85, 0.04, 0.85)
	puff.direction = Vector3.UP
	puff.spread = 38
	puff.initial_velocity_min = 2.8
	puff.initial_velocity_max = 4.6
	puff.angular_velocity_min = -220
	puff.angular_velocity_max = 220
	puff.scale_amount_min = 0.36
	puff.scale_amount_max = 1.35
	puff.gravity = Vector3.DOWN * 14
	puff.position = Vector3(cell + Vector3i.UP) * CELL + Vector3.UP * 0.09
	puff.finished.connect(puff.queue_free)
	add_child(puff)
	puff.emitting = true


# An open voxel owns a ladder even when disguised. Its upper landing must
# survive too, since removing it would sever the ladder in collapse_many().
func is_entrance(cell: Vector3i) -> bool:
	return cells.get(cell, {}).get("open", false) or cells.get(cell + Vector3i.DOWN, {}).get("open", false)


# Spread support along the excavated passages, never through solid earth.
# A lid or bulkhead can hide a route without removing its structural support.
func has_support(cell: Vector3i) -> bool:
	if _support_dirty:
		_rebuild_support()
	return _supported.has(cell)


func _rebuild_support() -> void:
	_supported.clear()
	_support_dirty = false
	var frontier: Array[Vector3i] = []
	for cell: Vector3i in cells:
		if cells[cell].braced:
			_supported[cell] = true
			frontier.append(cell)
	for step in BRACE_REACH:
		var next: Array[Vector3i] = []
		for cell in frontier:
			for side: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK, Vector3i.DOWN, Vector3i.UP]:
				var neighbor := cell + side
				if _supported.has(neighbor) or not cells.has(neighbor):
					continue
				if side.y != 0:
					var lower := cell if side.y > 0 else neighbor
					if not cells[lower].open:
						continue
				_supported[neighbor] = true
				next.append(neighbor)
		frontier = next


func _roll(chance: float) -> bool:
	return _cave_rng.randf() < chance


# Track individual walkers, including over intact soil. Standing still,
# loading a save or digging beneath a stationary guard isn't a new crossing.
func tick(feet: Dictionary, hours: int) -> Array:
	var current := {}
	var failing := {}
	for actor in feet:
		var pos: Vector3 = feet[actor]
		var level := roundi(pos.y / DEPTH)
		if absf(pos.y - level * DEPTH) > 0.25:
			current[actor] = Vector3i.ZERO  # Airborne, no roof underfoot.
			continue
		var roof := cell_at(pos)
		roof.y = level - 1
		current[actor] = roof
		if _traffic.get(actor, roof) == roof or not cells.has(roof) or failing.has(roof):
			continue
		if not cells[roof].braced and not is_entrance(roof) and _roll(CROSSING_CHANCE):
			failing[roof] = true
	_traffic = current
	for hour in hours:
		for cell: Vector3i in cells:
			if failing.has(cell) or is_entrance(cell) or has_support(cell):
				continue
			if _roll(HOURLY_CHANCE):
				failing[cell] = true
	return failing.keys()


func sync(data: Dictionary) -> void:
	var dirty := {}
	for cell in cells:
		if not data.has(cell):
			dirty[cell] = cells[cell]
			if dirty.size() <= DEBRIS_LIMIT:
				_debris(cell)
	for cell in data:
		if not cells.has(cell) or cells[cell].open != data[cell].open \
			or cells[cell].get("hidden", false) != data[cell].get("hidden", false) \
			or cells[cell].get("disguise", 0) != data[cell].get("disguise", 0) \
			or cells[cell].braced != data[cell].braced:
			dirty[cell] = cells.get(cell, {})
	cells = data.duplicate(true)
	_traffic.clear()
	# Legacy saves had a single removable plank cover.
	for state in cells.values():
		state.life = LIFE
		if not state.has("disguise"):
			state.disguise = 1 if state.get("hidden", false) else 0
	_refresh(dirty)


# A section covers CHUNK × CHUNK horizontal cells and a single vertical
# level. Deep digging never visits, meshes, or allocates intervening earth.
func _section_for(cell: Vector3i) -> Vector3i:
	return Vector3i((cell.x + LIMIT) / CHUNK, cell.y, (cell.z + LIMIT) / CHUNK)


# Only an open ladder or its surface camouflage changes the floor above it.
func _landing(state: Dictionary, surface: bool) -> int:
	if not state.get("open", false):
		return 0
	if not state.get("hidden", false):
		return -1
	return state.get("disguise", 1) if surface else 0


# Compare the same old and new cell shapes on both host edits and replicas.
# Bracing changes just its own section. A newly dug passage may also open
# a wall in the next section, but never disturbs the unbroken turf above.
func _refresh(previous: Dictionary) -> void:
	if previous.is_empty():
		return
	_support_dirty = true
	if not is_node_ready():
		return
	var sections := {}
	for cell: Vector3i in previous:
		var before: Dictionary = previous[cell]
		var after: Dictionary = cells.get(cell, {})
		_track_shaft(cell,after)
		sections[_section_for(cell)] = true
		var above := cell + Vector3i.UP
		if (above.y == 0 or cells.has(above)) and _landing(before, above.y == 0) != _landing(after, above.y == 0):
			sections[_section_for(above)] = true
		if before.is_empty() != after.is_empty():
			for side in DIRECTIONS:
				if cells.has(cell + side):
					sections[_section_for(cell + side)] = true
	for section in sections:
		_rebuild(section)


func _track_shaft(cell: Vector3i, state: Dictionary) -> void:
	if cell.y != -1:
		return
	if _landing(state,true) == -1:
		_open_shafts[cell] = Vector2(cell.x,cell.z)*CELL
	else:
		_open_shafts.erase(cell)


# Every line of sight to the sky must pass through both ends of a shaft.
# In each axis it can travel at most the shaft width through the thickness
# of the roof. Project that bound down to the camera, leaving a cell of
# margin for the hatch trim, lantern and near plane. Ignore view direction
# so looking up or turning around at a ladder never exposes a missing camp.
func can_see_surface(eye: Vector3) -> bool:
	if eye.y >= ROOF:
		return true
	var reach := SHAFT + CELL + 2.0*SHAFT*(ROOF-eye.y)/(-ROOF)
	for cell: Vector3i in _open_shafts:
		var center := _open_shafts[cell]
		if absf(center.x-eye.x) <= reach and absf(center.y-eye.z) <= reach:
			return true
	return false


func _rebuild(section: Vector3i) -> void:
	var origin := Vector2i(section.x, section.z) * CHUNK - Vector2i.ONE * LIMIT
	var batch := Batch.new()
	var random := RandomNumberGenerator.new()
	for x in range(origin.x, mini(origin.x + CHUNK, LIMIT + 1)):
		for z in range(origin.y, mini(origin.y + CHUNK, LIMIT + 1)):
			var cell := Vector3i(x, section.y, z)
			if section.y == 0:
				random.seed = hash(cell) ^ 77839
				_surface(batch, Vector3(cell) * CELL, cells.get(cell + Vector3i.DOWN, {}), random)
			elif cells.has(cell):
				random.seed = hash(cell) ^ 881
				_cave(batch, Vector3(cell + Vector3i.UP) * CELL, cell, cells[cell], random)
	if batch.vertices.is_empty():
		if _chunks.has(section):
			var old: Node = _chunks[section][0].get_parent()
			remove_child(old)
			old.queue_free()
			_chunks.erase(section)
		return
	if _chunks.has(section):
		# Bracing changes the mesh, but the same floor should stay in the
		# physics tree so a tool dropped on this tick still lands on it.
		var collider: CollisionShape3D = _chunks[section][1]
		if collider.shape.get_faces() != batch.collision:
			collider.shape = _collision_shape(batch)
		_chunks[section][0].mesh = batch.mesh()
		return
	var body := StaticBody3D.new()
	body.name = "Tile_%d_%d_%d" % [section.x, section.y, section.z]
	var view := MeshInstance3D.new()
	view.mesh = batch.mesh()
	view.material_override = _material
	if section.y == 0:
		view.layers = preload("res://graphics.gd").SURFACE_MASK
	var floor_shape := CollisionShape3D.new()
	# Register a complete body, ready for queries as soon as it enters.
	floor_shape.shape = _collision_shape(batch)
	body.add_child(view)
	body.add_child(floor_shape)
	add_child(body)
	_chunks[section] = [view, floor_shape]


func _collision_shape(batch: Batch) -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(batch.collision)
	return shape


func _boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "WorldBoundary"
	add_child(body)
	for side in DIRECTIONS:
		var wall := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var span := 2 * Region.EXTENT + 2
		shape.size = Vector3(1, 40, span) if side.x else Vector3(span, 40, 1)
		wall.shape = shape
		wall.position = Vector3(side) * (LIMIT * CELL + 0.5)
		body.add_child(wall)


# Ground and ceiling share an identical cutout, so no invisible floor spans
# the ladder. Underground additions never change the neighboring turf seed.
func _slab(batch: Batch, p: Vector3, hole: bool, tint: Color, ceiling := false) -> void:
	var extent := Vector3(HALF, 0, HALF)
	if not hole:
		batch.flat(p - extent, p + extent, tint, true, ceiling)
		return
	batch.flat(p - extent, p + Vector3(-SHAFT, 0, HALF), tint, true, ceiling)
	batch.flat(p + Vector3(SHAFT, 0, -HALF), p + extent, tint, true, ceiling)
	batch.flat(p + Vector3(-SHAFT, 0, -HALF), p + Vector3(SHAFT, 0, -SHAFT), tint, true, ceiling)
	batch.flat(p + Vector3(-SHAFT, 0, SHAFT), p + Vector3(SHAFT, 0, HALF), tint, true, ceiling)


func _road(p: Vector3) -> float:
	var x := absf(p.x)
	var z := absf(p.z)
	var yard := maxf(x - 5.0, z - 4.4)
	var north := maxf(x - 2.0, z - 15.0)
	var east := maxf(z - 2.2, x - 22.0)
	var doors := maxf(absf(x - 12.0) - 1.45, z - 7.0)
	var market := maxf(absf(p.z - Region.TOWN.z - 6) - 2.3, x - 13.0)
	var edge := minf(minf(doors, yard), minf(market, minf(north, east)))
	edge = minf(edge, Region.road_distance(p) - Region.ROAD_HALF)
	# Packed earth under the hangar, motor pool and supply yard.
	edge = minf(edge, maxf(absf(p.x - Region.MOTOR_POOL.x) - 6.0, absf(p.z - Region.MOTOR_POOL.z) - 5.0))
	edge = minf(edge, maxf(absf(p.x - Region.AIRPORT.x) - 16.0, absf(p.z + 71) - 14.0))
	edge = minf(edge, maxf(absf(p.x - Region.DEPOT.x) - 11.0, absf(p.z) - 10.0))
	edge = minf(edge, maxf(absf(p.x - Region.FARM.x) - 1.65, absf(p.z + 64) - 8.5))
	return smoothstep(-1.0, 1.0, edge + sin(p.x * 1.3 + p.z * 0.8) * 0.55)


func _surface(batch: Batch, p: Vector3, below: Dictionary, rng: RandomNumberGenerator) -> void:
	# A closed lid continues the local ground and floorboards seamlessly.
	var hole: bool = below.get("open", false) and not below.hidden
	var covered: bool = below.get("hidden", false)
	var skip_grass: bool = hole or (covered and (below.disguise < 3 or Disguises.zone(cell_at(p)) == "Town"))
	# The landing strip is part of the voxel surface, including its paint.
	# A runway shaft must cut through it just like a shaft in the woods.
	if absf(p.x + 63) <= 18 and absf(p.z + 90) <= 3:
		_slab(batch, p, hole, TARMAC.darkened(rng.randf_range(-0.02, 0.02)))
		if not hole:
			if absf(p.x + 63) == 18:
				for side in [-1, 0, 1]:
					var stripe := p + Vector3(0.77 * side, 0.009, 0)
					batch.flat(stripe + Vector3(-0.19, 0, -1.34), stripe + Vector3(0.19, 0, 1.34), Color("f3dfb0"))
			elif p.z == -90 and int(p.x) % 6 == 0:
				batch.flat(p + Vector3(-1.21, 0.009, -0.157), p + Vector3(1.21, 0.009, 0.157), Color("f3dfb0"))
		return
	var start := batch.vertices.size()
	_slab(batch, p, hole, TRACK)
	# Sample shared vertices in world space so tracks blend into the grass
	# without revealing the square collision grid.
	for i in range(start, batch.vertices.size()):
		var v := batch.vertices[i]
		if _ground_colors.has(v):
			batch.colors[i] = _ground_colors[v]
			continue
		var moss := TURF.lerp(GRASS, 0.5 + 0.3 * sin(v.x * 0.51 + v.z * 0.39))
		batch.colors[i] = TRACK.lerp(moss, _road(v))
		if not hole: # Cache only shared grid corners, never one-off shaft cuts.
			_ground_colors[v] = batch.colors[i]
	var building := 0.0
	if absf(absf(p.z) - 9.0) < 4.5:
		building = 12.0
	elif absf(p.z - Region.TOWN.z) < 4.5:
		building = 9.0
	if building and absf(absf(p.x) - building) <= 6.0:
		_floorboards(batch, p, building, hole, rng)
		if absf(absf(p.x) - building) < 6.0:
			return
	# Keep the ground detailed near the huts. Trees and undergrowth
	# supply most of the silhouette outside camp.
	batch.retain_ground()
	for i in (15 if absf(p.x) < 27 and absf(p.z) < 21 else 6):
		var offset := Vector3(rng.randf_range(-1.38, 1.38), 0.004 + i * 0.00025, rng.randf_range(-1.38, 1.38))
		if skip_grass and maxf(absf(offset.x), absf(offset.z)) < SHAFT + 0.28:
			continue
		var at := p + offset
		if building and absf(absf(at.x) - building) < 6.1:
			continue
		var local := _road(at)
		var mark := TRACK.lerp(TURF, local).darkened(rng.randf_range(-0.07, 0.19))
		var r := rng.randf_range(0.05, 0.24)
		if local > 0.72 and i < 5:
			if covered and absf(offset.x) < SHAFT and absf(offset.z) < SHAFT:
				r = minf(r, 0.12) # Keep the foliage below a peeking prisoner's eyes.
			_tuft(batch, at, rng, r)
		else:
			batch.quad(at + Vector3(-r, 0, -0.04), at + Vector3(0.02, 0, -r * 0.6),
				at + Vector3(r, 0, 0.02), at + Vector3(0, 0, r * 0.57), mark)
	batch.finish_scatter()
	if not hole:
		_wheel_tracks(batch, p)


func _wheel_tracks(batch: Batch, p: Vector3) -> void:
	# Clip to this voxel so opening a shaft takes the tracks with it even
	# on roads whose centre lines fall between cell centres.
	var lo := Vector2(p.x - HALF, p.z - HALF)
	var hi := lo + Vector2.ONE * CELL
	for r: Vector4 in Region.ROADS:
		if r.x > hi.x + 1 or r.z < lo.x - 1 or r.y > hi.y + 1 or r.w < lo.y - 1:
			continue
		var vertical := r.x == r.z
		var across := Vector2.RIGHT if vertical else Vector2.DOWN
		var height := 0.009 if vertical else 0.01
		for side: float in [-0.88, 0.88]:
			var start := lo.max(Vector2(r.x, r.y) + across * (side - 0.09))
			var end := hi.min(Vector2(r.z, r.w) + across * (side + 0.09))
			if start.x < end.x and start.y < end.y:
				batch.flat(Vector3(start.x, height, start.y), Vector3(end.x, height, end.y), TRACK.darkened(0.12))


func _floorboards(batch: Batch, p: Vector3, building: float, hole: bool, rng: RandomNumberGenerator) -> void:
	# Booths and huts are 12 m wide. The 30 cm boards divide the 1.8 m
	# opening exactly, including the half tiles along both exterior walls.
	for i in 10:
		var x := (i - 4.5) * 0.3
		if absf(absf(p.x + x) - building) > 6.0:
			continue
		var tint := BOARDS.darkened(rng.randf_range(0.12, 0.31))
		var lo := p + Vector3(x - 0.15, 0.006, -HALF)
		var hi := p + Vector3(x + 0.15, 0.006, HALF)
		if hole and absf(x) < SHAFT:
			batch.flat(lo, hi - Vector3.BACK * (HALF + SHAFT), tint)
			batch.flat(lo + Vector3.BACK * (HALF + SHAFT), hi, tint)
		else:
			batch.flat(lo, hi, tint)


func _tuft(batch: Batch, at: Vector3, rng: RandomNumberGenerator, scale: float) -> void:
	var start := batch.vertices.size()
	var angle := rng.randf_range(0.0, PI)
	for i in 3:
		var dir := Vector3(cos(angle), 0, sin(angle))
		var base := at + dir * scale * 0.12
		var tip := base + (Vector3.UP + dir * 0.67) * scale * rng.randf_range(0.62, 1.5)
		var right := dir.cross(Vector3.UP) * scale * 0.29
		var color := GRASS.lerp(Color("cee372"), rng.randf())
		batch.tri(base - right, tip, base + right, color)
		batch.tri(base + right, tip, base - right, color)
		if i == 0:
			batch.retain_blade(start) # One two-sided blade represents the tuft at midrange.
		angle += 2.094


func _cave(batch: Batch, p: Vector3, cell: Vector3i, state: Dictionary, rng: RandomNumberGenerator) -> void:
	var below: Dictionary = cells.get(cell + Vector3i.DOWN, {})
	var ladder_below: bool = below.get("open", false) and not below.hidden
	_slab(batch, p + Vector3.DOWN * DEPTH, ladder_below, SOIL.darkened(rng.randf_range(0.16, 0.24)))
	_slab(batch, p + Vector3.UP * ROOF, state.open, EARTH, true)
	for direction in DIRECTIONS:
		var outward := Vector3(direction)
		if not cells.has(cell + direction):
			_rock_face(batch, p, outward, rng)
		if state.open:
			var right := outward.cross(Vector3.UP)
			var edge := p + outward * SHAFT
			batch.quad(edge - right * SHAFT, edge + right * SHAFT, edge + right * SHAFT + Vector3.UP * ROOF,
				edge - right * SHAFT + Vector3.UP * ROOF, EARTH, true)
			if not state.hidden:
				batch.box(edge + outward * 0.06, right.abs() * 1.8 + outward.abs() * 0.12 + Vector3.UP * 0.07, BOARDS)
	if state.open:
		var hidden: bool = state.get("hidden", false)
		_ladder(batch, p, hidden)
		if hidden:
			_hatch(batch, p)
			Disguises.draw(batch, p, cell, state.disguise)
	if state.braced:
		_frame(batch, p, cell)
	for i in 13:
		var at := p + Vector3(rng.randf_range(-1.36, 1.36), -DEPTH + 0.004 + 0.0002 * i, rng.randf_range(-1.36, 1.36))
		if ladder_below and maxf(absf(at.x - p.x), absf(at.z - p.z)) < SHAFT + 0.13:
			continue
		var half := Vector3(rng.randf_range(0.025, 0.13), 0, rng.randf_range(0.025, 0.09))
		batch.flat(at - half, at + half, SOIL.darkened(rng.randf_range(0.07, 0.39)))


func _rock_face(batch: Batch, p: Vector3, outward: Vector3, rng: RandomNumberGenerator) -> void:
	var base := p + outward * HALF
	var right := outward.cross(Vector3.UP)
	var depths := [ROOF, -0.94, -1.19, -2.14, -2.39, -DEPTH]
	var tones := [EARTH, SAND, SOIL, EARTH, SOIL.darkened(0.15)]
	var prior := PackedVector3Array()
	for j in depths.size():
		var row := PackedVector3Array()
		for i in 5:
			var point: Vector3 = base + right * (i * 0.75 - HALF) + Vector3.UP * depths[j]
			if j > 0 and j < depths.size() - 1 and i > 0 and i < 4:
				point += Vector3.UP * rng.randf_range(-0.1, 0.1) - outward * rng.randf_range(0.0, 0.12)
			row.append(point)
			if j > 0 and i > 0:
				var tint: Color = tones[j - 1].darkened(rng.randf_range(-0.09, 0.1))
				batch.tri(prior[i - 1], prior[i], point, tint)
				batch.tri(prior[i - 1], point, row[i - 1], tint.darkened(0.04))
		prior = row
	var a := base - right * HALF
	var b := base + right * HALF
	var up := Vector3.UP * ROOF
	var down := Vector3.DOWN * DEPTH
	batch.collision.append_array(PackedVector3Array([a + up, b + up, b + down, a + up, b + down, a + down]))


func _hatch(batch: Batch, p: Vector3) -> void:
	var span := Vector3(SHAFT, 0, SHAFT)
	# The upper voxel already supplies the lid’s walkable surface.
	batch.flat(p - span + Vector3.UP * ROOF, p + span + Vector3.UP * ROOF, DARK, true, true)
	for i in range(-3, 4):
		var center := p + Vector3(i * 0.25, 0, 0)
		var underside := center + Vector3.UP * (ROOF - 0.012)
		var extent := Vector3(0.12, 0, SHAFT)
		batch.flat(underside - extent, underside + extent, BOARDS, false, true)
	var latch := p + Vector3(0.26, ROOF - 0.033, 0)
	batch.box(latch, Vector3(0.28, 0.04, 0.086), METAL)
	batch.box(latch - Vector3.UP * 0.023, Vector3(0.16, 0.024, 0.042), SAND)


func _ladder(batch: Batch, p: Vector3, hidden: bool) -> void:
	var top := 0.67 if hidden else 0.0
	for z in [-0.35, 0.35]:
		batch.box(p + Vector3(0.80, -1.44 - top * 0.5, z), Vector3(0.10, 3.12 - top, 0.10), BOARDS)
	for i in range(2 if hidden else 0, 9):
		batch.box(p + Vector3(0.75, -0.16 - i * 0.33, 0), Vector3(0.11, 0.078, 0.74), SAND)


func _frame(batch: Batch, p: Vector3, cell: Vector3i) -> void:
	var along_x := cells.has(cell + Vector3i.RIGHT) or cells.has(cell + Vector3i.LEFT)
	var forward := Vector3.RIGHT if along_x else Vector3.BACK
	var across := forward.cross(Vector3.UP)
	for end in [-1, 1]:
		var top: Vector3 = p + forward * (1.15 * end) + Vector3.UP * (ROOF - 0.09)
		batch.box(top, across.abs() * 2.93 + forward.abs() * 0.19 + Vector3.UP * 0.18, BOARDS)
		for side in [-1, 1]:
			var post: Vector3 = top + across * (side * 1.32)
			batch.box(post - Vector3.UP * 1.24, Vector3(0.18, 2.44, 0.18), BOARDS.darkened(0.16))
			batch.box(post - Vector3.UP * 0.25, Vector3(0.215, 0.13, 0.215), METAL)
			batch.box(post - Vector3.UP * 2.32, Vector3(0.23, 0.2, 0.23), DARK)
	for side in [-1, 1]:
		var rail: Vector3 = p + across * (side * 1.2) + Vector3.UP * (ROOF - 0.2)
		batch.box(rail, forward.abs() * 3.0 + across.abs() * 0.14 + Vector3.UP * 0.12, BOARDS.darkened(0.12))
