extends SceneTree
## Run with godot --headless --path game --script terrain_test.gd

const Ground = preload("res://terrain.gd")
# Force the outcome without depending on a particular engine RNG sequence.
class TestGround extends Ground:
	var rolls := []
	var fail_roll := true

	func _roll(chance: float) -> bool:
		rolls.append(chance)
		return fail_roll

var ground := TestGround.new()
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
	_surface_lods()
	var intact: Mesh = ground._chunks[ground._section_for(Vector3i.ZERO)][0].mesh
	ground.dig(shaft, true)
	var opening: Mesh = ground._chunks[ground._section_for(Vector3i.ZERO)][0].mesh
	_check(opening != intact, "Opening the shaft updates the landing")
	var next_surface: Mesh = ground._chunks[ground._section_for(next + Vector3i.UP)][0].mesh
	ground.dig(next, false)
	_check(next_surface == ground._chunks[ground._section_for(next + Vector3i.UP)][0].mesh, "Tunneling leaves intact turf alone")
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
	ground.tick({1: Vector3.ZERO}, 0)
	_check(ground.tick({1: left}, 0) == [next], "A crossing can break an unbraced roof")
	var snapshot := ground.cells.duplicate(true)
	ground.collapse(next)
	_check(ground.tick({1: Vector3.ZERO}, 24).is_empty(), "An open entrance never fails")
	await physics_frame
	_check(_ray(Vector3.DOWN, left + Vector3.DOWN).is_equal_approx(Vector3(-1.5, -1, 0)), "Tunnel sealed")
	ground.sync(snapshot)
	await physics_frame
	_check(_ray(Vector3.DOWN, left + Vector3.DOWN) == Vector3.INF, "Sync restores connection")
	var shaft_mesh: Mesh = ground._chunks[ground._section_for(shaft)][0].mesh
	var floor_shape: Shape3D = ground._chunks[ground._section_for(next)][1].shape
	ground.brace(next)
	_check(floor_shape == ground._chunks[ground._section_for(next)][1].shape, "Bracing retains floor collision")
	_check(_ray(left + Vector3.DOWN, left + Vector3.DOWN * 4).is_equal_approx(left + Vector3.DOWN * 3), "Can drop tools immediately")
	_check(shaft_mesh == ground._chunks[ground._section_for(shaft)][0].mesh, "Shoring leaves the adjacent section alone")
	_check(next_surface == ground._chunks[ground._section_for(next + Vector3i.UP)][0].mesh, "Collapse, sync and shoring preserve unbroken turf")
	_check(not snapshot[next].braced, "Replicated snapshot is independent")
	_check(ground.tick({1: left}, 24).is_empty(), "Timbers prevent cave-ins")
	_risks()
	_support()
	await _vertical()
	print("Terrain checks complete. Failures: ", failures)
	quit(int(failures > 0))


func _surface_lods() -> void:
	var batch := Ground.Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	ground._surface(batch, Vector3(39, 0, 12), {}, rng)
	ground._surface(batch, Vector3.ZERO, {"open": true, "hidden": false}, rng)
	ground._surface(batch, Vector3(-12, 0, -9), {}, rng)
	ground._surface(batch, Vector3(-81, 0, -90), {}, rng)
	var lods := batch.ground_lods()
	_check(lods.size() == 2, "Both grass simplification levels exist")
	for indices: PackedInt32Array in lods.values():
		var slabs := PackedVector3Array()
		var markings := 0
		for i in indices:
			var v := batch.vertices[i]
			if v.y == 0:
				slabs.append(v)
			elif v.x < -6:
				markings += 1
		_check(slabs == batch.collision, "LOD retains exact walkable triangles and shaft cutouts")
		_check(markings == (10 + 3) * 6, "LOD preserves floorboards and runway stripes")


func _vertical() -> void:
	var second := Vector3i.DOWN * 2
	var third := Vector3i.DOWN * 3
	ground.dig(third, true)
	_check(not ground.cells.has(third), "Prevent ladder into solid rock")
	ground.dig(second, false)
	ground.dig(third, false)
	ground.tick({1: Vector3.ZERO}, 0)
	_check(ground.tick({1: Vector3.DOWN * 3}, 0) == [second], "Only the roof directly underfoot is at risk")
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

func _risks() -> void:
	var cave := TestGround.new()
	var roof := Vector3i.DOWN
	var start := Vector3.RIGHT * Ground.CELL
	cave.dig(roof, false)
	cave.fail_roll = false
	cave.tick({1: start, "Otto": Vector3.ZERO}, 0)
	_check(cave.tick({1: Vector3.ZERO, "Otto": start}, 0).is_empty(), "A crossing can be lucky")
	for i in 180:
		cave.tick({1: Vector3.ZERO, "Otto": start}, 0)
	_check(cave.rolls == [Ground.CROSSING_CHANCE], "Swapping walkers rolls once, standing never repeats")
	cave.rolls.clear()
	cave.tick({1: Vector3.ZERO, "Otto": Vector3.ZERO}, 2)
	_check(cave.rolls == [Ground.CROSSING_CHANCE, Ground.HOURLY_CHANCE, Ground.HOURLY_CHANCE], "A second walker and two hours each roll separately")
	cave.fail_roll = true
	cave.tick({1: start, "Otto": start}, 0)
	_check(cave.tick({1: Vector3.ZERO, "Otto": Vector3.ZERO}, 1) == [roof], "Only one collapse for simultaneous failures")
	cave.dig(roof, true)
	cave.cover(roof, true)
	var old := cave.cells.duplicate(true)
	old[roof].life = 0.01
	cave.sync(old)
	cave.rolls.clear()
	cave.tick({1: start}, 0)
	_check(cave.tick({1: Vector3.ZERO}, 48).is_empty() and cave.rolls.is_empty(), "Even an old damaged concealed entrance is immune")
	cave.free()


func _support() -> void:
	var cave := TestGround.new()
	var origin := Vector3i.DOWN
	var path := [origin, origin + Vector3i.RIGHT, origin + Vector3i.RIGHT * 2]
	var third: Vector3i = path.back() + Vector3i.BACK
	var fourth := third + Vector3i.BACK
	for cell in path + [third, fourth]:
		cave.dig(cell, false)
	_check(cave.tick({}, 1).size() == 5, "Isolated unbraced rooms each get an hourly check")
	cave.brace(origin)
	_check(cave.tick({}, 1) == [fourth], "Support reaches three connected blocks, including around a corner")
	cave.tick({1: Vector3.ZERO}, 0)
	_check(cave.tick({1: Vector3(third + Vector3i.UP) * Ground.CELL}, 0) == [third], "Nearby bracing only prevents hourly failure")
	cave.collapse(path[1])
	_check(not cave.has_support(third), "A gap breaks support")
	cave.dig(path[1], false)
	_check(cave.has_support(third), "Digging restores the support path")
	var lower := origin + Vector3i.DOWN
	cave.dig(lower, false)
	_check(not cave.has_support(lower), "Support cannot pass through a solid floor")
	cave.dig(lower, true)
	cave.cover(lower, true)
	cave.dig(lower + Vector3i.LEFT, false)
	_check(cave.has_support(lower + Vector3i.LEFT), "Support passes down a connected ladder")
	cave.collapse(origin)
	_check(not cave.has_support(lower), "Losing a brace removes support")
	cave.dig(origin, false)
	cave.dig(lower, true)
	cave.cover(lower, true)
	var failures_now := cave.tick({}, 1)
	_check(not failures_now.has(origin) and not failures_now.has(lower), "An underground hatch protects both ends of its ladder")
	cave.free()
