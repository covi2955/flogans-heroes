extends SceneTree
## Run with godot --headless --script tests/bulkhead.gd

const Bulkhead = preload("res://bulkhead.gd")
const Pawn = preload("res://pawn.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(transform: Transform3D, x: float, blocked: bool, label: String) -> void:
	var query := PhysicsRayQueryParameters3D.create(
		transform * Vector3(x, 1.2, -1.0), transform * Vector3(x, 1.2, 1.0), 1
	)
	var hit := root.world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty() == blocked:
		failures += 1
		push_error(label)


func _run() -> void:
	var pawn := Pawn.new()
	pawn.build(1, "Tester", true)
	root.add_child(pawn)
	for closed in [true, false]:
		var door := Bulkhead.new()
		door.position = Vector3(-1.5, -9.0, 3.0)
		door.rotation.y = PI / 2.0 if closed else 0.0
		door.build(closed)
		root.add_child(door)
		await physics_frame
		var pose := door.global_transform
		_expect(pose, 0.0, closed, "Initial collision state")
		for state in [false, true, false]:
			door.set_closed(state)
			for direction in [Vector3.FORWARD, Vector3.BACK]:
				var start := pose.translated_local(direction)
				if pawn.test_move(start, pose.basis * (-2.0 * direction)) != state:
					failures += 1
					push_error("Prisoner movement disagrees with door state")
			for x in [-0.9, 0.0, 0.9]:
				_expect(pose, x, state, "Passage did not toggle immediately")
			for x in [-1.2, 1.2]:
				_expect(pose, x, true, "Missing jamb")
			door.animate(0.1)
		door.animate(1.0)
		for child in door.get_children():
			if child is MeshInstance3D and absf(child.position.x) < 1.24:
				failures += 1
				push_error("Open leaf obstructs passage")
		door.set_closed(true)
		door.free()
		_expect(pose, 0.0, false, "Stale collision after removal")
	pawn.free()
	print("Bulkhead failures: ", failures)
	quit(1 if failures else 0)
