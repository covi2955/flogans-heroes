extends SceneTree
## Exercise both sides of the map through real collision, aim and stockpile state.
const FIELD := {
	"wheat": Vector2(58, -59.8),
	"potatoes": Vector2(62.5, -59.8),
	"fruit_farm": Vector2(67, -59.8),
	"nuts": Vector2(31, -12),
	"fruit": Vector2(31, -17),
	"forest_bones": Vector2(31, -7),
}
var game
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func stand(id: String, at: Vector2) -> void:
	var p = game.me
	p.warp(Vector3(at.x, 0.02, at.y))
	var delta: Vector3 = game.world.props[id].pos - p.position - Vector3.UP * 1.48
	p.yaw = atan2(-delta.x, -delta.z)
	p.tilt = asin(delta.normalized().y)
	check(game.focus(p) == id, "Reach " + id + " from open ground")
	var query := PhysicsShapeQueryParameters3D.new()
	var body: CollisionShape3D = p.get_child(0)
	query.shape = body.shape
	query.transform = body.global_transform
	query.collision_mask = 1
	check(game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(), "Clear footing near " + id)
	gather(id)

func press_f() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	game.yaw = game.me.yaw
	game.tilt = game.me.tilt
	game.me.state.busy = 0.0
	game._input(key)

func gather(id: String) -> void:
	var s = game.me.state
	var item: String = game.world.props[id].kind
	var expected := item
	if item == "scavenge":
		# Cover the unsuccessful search as well as both ways of finding a bone.
		expected = "" if id.ends_with("_west") else "bone"
		var rng = game.economy.forage
		rng.seed = 151
		for i in 100:
			var state: int = rng.state
			if (rng.randf() < game.economy.BONE_CHANCE) == (expected == "bone"):
				rng.state = state
				break
	s.hands = ["spoon", "shovel"]
	press_f()
	check(game.stock.loot_at.get(id, 0) == 0 and s.hands == ["spoon", "shovel"], "Full hands preserve " + id)
	s.hands[1] = ""
	press_f()
	check(s.hands == ["spoon", expected], "Pickup outcome at " + id)
	var due: float = game.stock.loot_at.get(id, 0)
	check(due == game.clock.elapsed + game.economy.SOURCES[item], "Restock timer at " + id)
	s.hands[1] = ""
	press_f()
	check(s.hands[1] == "" and game.stock.loot_at.get(id, 0) == due, "No repeat pickup at " + id)

func run() -> void:
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	stand("sugar", Vector2(16.8, -10.45))
	check(game.office_restricted(game.me.position), "Sugar is in the restricted part of the office")
	stand("trash", Vector2(-12, -16.8))
	var world = game.world
	for id in FIELD:
		var west: String = id + "_west"
		stand(id, FIELD[id])
		var mirror := 55 if FIELD[id].y < -50 else 0
		stand(west, Vector2(2 * mirror - FIELD[id].x, FIELD[id].y))
		check(world.props[id].kind == world.props[west].kind, "Source kind matches on both sides for " + id)
		world.update_harvest({id: 4.0}, 3.5)
		check(not world._loot[id].visible and world._loot[west].visible, "Independent cooldown for " + id)
		world.update_harvest({id: 4.0}, 4.0)
		check(world._loot[id].visible, "Ripe on time for " + id)
	world.update_harvest({"sugar": 5.0, "trash": 12.0}, 2.0)
	check(not world._loot.trash.visible and not world._loot.sugar.visible, "Hide depleted sources")
	world.update_harvest({}, 2.0)
	check(world._loot.trash.visible and world._loot.sugar.visible, "Earlier maps without timers start stocked")
	print("%d harvest map checks, %d failures" % [checks, failures])
	game.queue_free()
	await create_timer(0.5).timeout
	quit(1 if failures else 0)
