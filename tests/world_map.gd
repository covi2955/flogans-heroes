extends SceneTree
## Real geometry tests, without AI or vehicle spawns obscuring the swept paths.
const Region = preload("res://region.gd")
const Covers = preload("res://disguises.gd")
var world := preload("res://world.gd").new()
var terrain := preload("res://terrain.gd").new()
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func clear(center: Vector3, size: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = 1
	return root.world_3d.direct_space_state.intersect_shape(query, 1).is_empty()


func hit(start: Vector3, end: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1)
	return root.world_3d.direct_space_state.intersect_ray(ray).get("position", Vector3.INF)


func roads() -> void:
	var gate := Vector3(0, 1.2, -18)
	check(not clear(gate, Vector3.ONE), "Gate blocks walkers at rest")
	world.vehicle_gate(true)
	await physics_frame
	check(clear(gate, Vector3(5.1, 2.2, 7)), "Two-way vehicle passage")
	check(not clear(gate + Vector3.RIGHT * 4.5, Vector3.ONE), "Adjacent fence remains solid")
	for r: Vector4 in Region.ROADS:
		var start := Vector3(r.x, 1.2, r.y)
		var end := Vector3(r.z, 1.2, r.w)
		var size := end - start + Vector3(4.5, 2.26, 4.5)
		check(clear((start + end) * 0.5, size), "Clear road, including turning room at " + str(r))
	check(clear(Vector3(10, 1.2, -23.5), Vector3(11.4, 2.28, 9.25)), "Motor pool has parking room")
	world.vehicle_gate(false)
	await physics_frame
	check(not clear(gate, Vector3.ONE), "Gate relocks when vehicles leave")


func landmarks() -> void:
	for name in ["MotorPool", "Airfield", "MilitaryDepot", "OrchardFarm"]:
		check(world.has_node(name), "Missing landmark " + name)
	for site: Vector3 in Region.CRASH_SITES + [Region.VIP]:
		var query := PhysicsShapeQueryParameters3D.new()
		var footprint := CylinderShape3D.new()
		footprint.height = 4.9
		footprint.radius = Region.CLEARING
		query.shape = footprint
		query.transform = Transform3D(Basis.IDENTITY, site + Vector3.UP * 2.5)
		check(root.world_3d.direct_space_state.intersect_shape(query, 1).is_empty(), "Clear mission site " + str(site))
	for item in ["wheat", "potatoes", "fruit_farm", "wheat_west", "potatoes_west", "fruit_farm_west"]:
		check(world.props[item].pos.distance_to(Region.FARM) < 13, "Farm harvest " + item)
	for source in ["spy", "shop", "buyer"]:
		var center: Vector3 = world.props[source].pos
		check(clear(Vector3(center.x, 1.0, center.z + 2), Vector3(0.7, 1.86, 0.7)), "Approach " + source)
		check(world.can_reach(source, Vector3(center.x, 1.55, center.z + 2)), "Interaction " + source)
	check(Covers.zone(terrain.cell_at(Region.TOWN)) == "Town", "Shop hatches")
	check(Covers.zone(terrain.cell_at(Region.CONTACT)) == "Woods", "Forest hatches")
	var trunk_count := 0
	for grove: StaticBody3D in world.find_children("Grove_*", "StaticBody3D", false, false):
		trunk_count += grove.get_shape_owners().size()
	check(trunk_count > 1000, "Forest has colliding tree trunks")


func edges() -> void:
	for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var edge: Vector3 = axis * Region.EXTENT + Vector3.UP * 2
		# Offset toward a corner to exercise the full length of each wall.
		edge += axis.cross(Vector3.UP) * (Region.EXTENT - 1)
		check(hit(edge - axis * 0.2, edge + axis).is_equal_approx(edge), "World perimeter " + str(axis))
		check(not terrain.can_dig(terrain.cell_at(edge)), "Solid rim " + str(axis))
	var foot := Vector3(0, 0, -96)
	var cell := terrain.cell_at(foot)
	terrain.dig(cell, true)
	await physics_frame
	check(hit(foot + Vector3.UP, foot + Vector3.DOWN * 4).is_equal_approx(foot + Vector3.DOWN * terrain.CELL), "Open a shaft beyond the old perimeter")
	terrain.install(cell, 3)
	await physics_frame
	check(hit(foot + Vector3.UP, foot + Vector3.DOWN * 4).is_equal_approx(foot), "Cover the new shaft")


func run() -> void:
	root.add_child(terrain)
	root.add_child(world)
	world.build()
	await physics_frame
	await physics_frame
	await roads()
	landmarks()
	await edges()
	print(checks, " world map checks, ", failures, " failures")
	world.queue_free()
	terrain.queue_free()
	await create_timer(0.15).timeout
	quit(1 if failures else 0)
