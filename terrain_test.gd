extends SceneTree
## Run with godot --headless --path game --script terrain_test.gd

const Ground = preload("res://terrain.gd")
var ground := Ground.new()
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func _ray(start: Vector3, end: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.hit_back_faces = false
	var hit := ground.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("position", Vector3.INF)


func _run() -> void:
	root.add_child(ground)
	await physics_frame
	var shaft := Vector3i.DOWN
	var next := shaft + Vector3i.LEFT
	var left := Vector3.LEFT * 3
	_check(ground.cell_at(left) == next, "Cell mapping")
	_check(not ground.can_dig(Vector3i(35, -1, 0)), "Excavation bounds")
	_check(_ray(Vector3.UP, Vector3.DOWN).is_equal_approx(Vector3.ZERO), "Unbroken surface")
	_check(_ray(Vector3.UP * 2, Vector3(110, 2, 0)).is_equal_approx(Vector3(105, 2, 0)), "Boundary")
	ground.dig(shaft, true)
	ground.dig(next, false)
	await physics_frame
	_check(_ray(Vector3.UP, Vector3.DOWN * 4).is_equal_approx(Vector3.DOWN * 3), "Open shaft")
	_check(_ray(left + Vector3.UP, left + Vector3.DOWN * 4).is_equal_approx(left), "Covered terrain")
	_check(_ray(left + Vector3.DOWN, left).is_equal_approx(left + Vector3.DOWN * 0.45), "Ceiling")
	_check(_ray(Vector3.DOWN, left + Vector3.DOWN) == Vector3.INF, "Cross-chunk tunnel")
	_check(_ray(Vector3.DOWN, left * 2 + Vector3.DOWN).is_equal_approx(Vector3(-4.5, -1, 0)), "Tunnel end")
	ground.cover(shaft, true)
	await physics_frame
	_check(_ray(Vector3.UP, Vector3.DOWN * 4).is_equal_approx(Vector3.ZERO), "Hatch closed")
	ground.cover(shaft, false)
	await physics_frame
	_check(_ray(Vector3.UP, Vector3.DOWN * 4).is_equal_approx(Vector3.DOWN * 3), "Hatch re-opened")
	ground.brace(shaft)
	var snapshot := ground.cells.duplicate(true)
	ground.tick(0.1, [left])
	_check(ground.cells[next].life < 75, "Unbraced roof loses strength underfoot")
	_check(ground.tick(5.0, [left]).has(next), "Unbraced section collapses")
	ground.collapse(next)
	_check(ground.tick(180.0, [Vector3.ZERO]).is_empty(), "Timbers prevent cave-in")
	await physics_frame
	_check(_ray(Vector3.DOWN, left + Vector3.DOWN).is_equal_approx(Vector3(-1.5, -1, 0)), "Tunnel sealed")
	ground.sync(snapshot)
	await physics_frame
	_check(_ray(Vector3.DOWN, left + Vector3.DOWN) == Vector3.INF, "Sync restores connection")
	ground.tick(1.0, [])
	_check(snapshot[next].life == Ground.LIFE, "Replicated snapshot is independent")
	await _vertical()
	print("Terrain checks complete. Failures: ", failures)
	quit(int(failures > 0))


func _vertical() -> void:
	var second := Vector3i.DOWN * 2
	var third := Vector3i.DOWN * 3
	ground.dig(third, true)
	_check(not ground.cells.has(third), "Prevent ladder into solid rock")
	ground.dig(second, false)
	ground.dig(third, false)
	ground.tick(0.1, [Vector3.DOWN * 3])
	_check(ground.cells[second].life < 75 and ground.cells[third].life > 99, "Load only hits the floor underneath")
	ground.dig(second, true)
	ground.dig(third, true)
	await physics_frame
	_check(_ray(Vector3.UP, Vector3.DOWN * 12).is_equal_approx(Vector3.DOWN * 9), "Continuous three-level shaft")
	ground.cover(third, true)
	await physics_frame
	_check(_ray(Vector3.UP, Vector3.DOWN * 12).is_equal_approx(Vector3.DOWN * 6), "Internal hatch")
	ground.collapse(second)
	await physics_frame
	_check(_ray(Vector3.UP, Vector3.DOWN * 12).is_equal_approx(Vector3.DOWN * 3), "Shaft sealed above cave-in")
	_check(not ground.cells[third].open and not ground.cells[third].hidden, "Lower ladder removed")
	_check(_ray(Vector3.DOWN * 8, Vector3.DOWN * 5).is_equal_approx(Vector3.DOWN * 6.45), "Lower ceiling rebuilt")
	ground.dig(second, false)
	ground.dig(third, true)
	await physics_frame
	_check(_ray(Vector3.DOWN * 4, Vector3.DOWN * 10).is_equal_approx(Vector3.DOWN * 9), "Reconnected from below")
	var before := ground._chunks.size()
	var deep := Vector3i(5, -258, 3)
	var floor_pos := Vector3(deep) * Ground.CELL
	ground.dig(deep, false)
	await physics_frame
	_check(ground.cell_at(floor_pos) == deep, "No fixed vertical grid depth")
	_check(ground._chunks.size() == before + 1, "Sparse deep excavation")
	_check(_ray(floor_pos + Vector3.UP, floor_pos + Vector3.DOWN).is_equal_approx(floor_pos), "Deep voxel collision")
	ground.collapse(deep)
	await physics_frame
	_check(ground._chunks.size() == before, "Reclaimed empty chunk")
