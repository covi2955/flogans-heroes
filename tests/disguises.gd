extends SceneTree
## Run with godot --headless --script tests/disguises.gd.
const Terrain = preload("res://terrain.gd")
const Covers = preload("res://disguises.gd")
const SAMPLE_CELLS := {
	Vector3i(-4, -1, 3): "Camp building",
	Vector3i(0, -1, 0): "Camp yard",
	Vector3i(13, -1, 2): "Woods",
	Vector3i(0, -1, -11): "Town",
	Vector3i(1, -2, 1): "Underground",
}
var ground := Terrain.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func _floor(cell: Vector3i) -> Vector3:
	var lip := Vector3(cell + Vector3i.UP) * Terrain.CELL
	var query := PhysicsRayQueryParameters3D.create(lip + Vector3.UP, lip + Vector3.DOWN * 4)
	query.hit_back_faces = false
	return root.world_3d.direct_space_state.intersect_ray(query).get("position", Vector3.INF)


func _run() -> void:
	root.add_child(ground)
	await physics_frame
	var titles := {}
	for cell: Vector3i in SAMPLE_CELLS:
		_check(Covers.zone(cell) == SAMPLE_CELLS[cell], "Wrong location for " + str(cell))
		if cell.y < -1:
			ground.dig(cell + Vector3i.UP, false)
		ground.dig(cell, true)
		var lip := Vector3(cell + Vector3i.UP) * Terrain.CELL
		for tier in range(1, 4):
			var title := Covers.title(cell, tier)
			titles[title] = true
			_check(Covers.cost(tier) > Covers.cost(tier - 1), "Invalid cost for " + title)
			_check(Covers.rating(tier) > Covers.rating(tier - 1), "Invalid rating for " + title)
			ground.install(cell, tier)
			_check(ground.cells[cell].hidden and ground.cells[cell].disguise == tier, "Install " + title)
			var batch := Terrain.Batch.new()
			Covers.draw(batch, Vector3.ZERO, cell, tier)
			_check(not batch.vertices.is_empty(), "Missing mesh for " + title)
			var clear := true
			for vertex in batch.vertices:
				if vertex.y >= 0.2:
					clear = false
			_check(clear, "Peeking view obstructed by " + title)
			await physics_frame
			_check(_floor(cell).is_equal_approx(lip), "Closed hatch is not solid for " + title)
			ground.cover(cell, false)
			_check(ground.cells[cell].disguise == tier, "Lost cover on reopening " + title)
			await physics_frame
			_check(_floor(cell).is_equal_approx(lip - Vector3.UP * Terrain.CELL), "Opening blocked for " + title)
			ground.cover(cell, true)
	_check(titles.size() == SAMPLE_CELLS.size() * 3, "All zone and tier variants need distinct names")
	var legacy := ground.cells.duplicate(true)
	for state in legacy.values():
		state.erase("disguise")
	ground.sync(legacy)
	_check(ground.cells[Vector3i.DOWN].disguise == 1, "Legacy hatch restored as basic cover")
	var upgrade := ground.cells.duplicate(true)
	upgrade[Vector3i.DOWN].disguise = 3
	var mesh = ground._chunks[ground._section_for(Vector3i.DOWN)][0]
	var original = mesh.mesh
	ground.sync(upgrade)
	_check(original != mesh.mesh, "Upgrading a closed cover refreshes its replica")
	var lower := Vector3i(1, -2, 1)
	ground.collapse(lower + Vector3i.UP)
	_check(ground.cells[lower].disguise == 0, "Cover survived destruction of the upper room")
	print("Disguise checks complete. Failures: ", failures)
	quit(int(failures > 0))
