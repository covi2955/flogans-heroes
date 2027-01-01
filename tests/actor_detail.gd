extends SceneTree
## Run with godot --headless --script tests/actor_detail.gd.
const Actor = preload("res://actor.gd")
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		push_error(message)
		failures += 1

func model(kind: String, distance: float, variant := 0) -> Node3D:
	var actor := Actor.new()
	actor.position.z = -distance
	root.add_child(actor)
	actor.build(kind,variant)
	return actor

func budget(actor: Node3D) -> Vector2i:
	var costs := Vector2i.ZERO
	for mesh: MeshInstance3D in actor.find_children("Facets","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree():
			costs.x += 1
			costs.y += mesh.mesh.surface_get_array_len(0)
	return costs

func run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	for kind in ["guard","dog","pow"]:
		var actor = model(kind,3.)
		var full := budget(actor)
		actor.position.z = -35.
		actor.animate(0.1,2.,false,0.,false,"")
		var reduced := budget(actor)
		check(reduced.x < full.x and reduced.y * 3 < full.y * 2,kind+" reduces draw calls and vertices")
		actor.position.z = -20.
		actor.animate(0.1,2.,false,0.,false,"")
		check(budget(actor)==reduced,kind+" holds detail in the transition zone")
		actor.position.z = -3.
		actor.animate(0.1,2.,false,0.,false,"")
		check(budget(actor)==full,kind+" restores close-up meshes")
		actor.free()

	var near_guard = model("guard",3.)
	var far_guard = model("guard",40.,2)
	var torso: MeshInstance3D = near_guard.get_node("Root/Facets")
	var other: MeshInstance3D = far_guard.get_node("Root/Facets")
	check(torso.mesh!=other.mesh,"identical costumes can have independent detail levels")
	far_guard.animate(.12,0.,true,0.,false,"")
	check(torso.mesh==other.mesh and torso!=other,"guards reuse mesh resources and keep separate pivots")
	check(far_guard.get_node("Root/Head/Eye0/White/Facets").is_visible_in_tree(),"distant guard shock is visible")
	check(not near_guard.get_node("Root/Head/Eye0/White/Facets").is_visible_in_tree(),"a reaction never changes other guards")
	far_guard.raid_pose("whistle",.1)
	check(far_guard.get_node("Root/Head/Whistle/Facets").is_visible_in_tree(),"whistle survives a detail switch")
	var prisoner = model("pow",38.)
	prisoner.animate_hands(.1,0.,0.,["spoon","pick"],-1,"")
	prisoner.fade_model(.3)
	prisoner.position.z = -3.
	prisoner.animate_hands(.1,0.,0.,["spoon","pick"],-1,"")
	for grip in [prisoner._left_grip,prisoner._grip]:
		var item: MeshInstance3D = grip.get_node("Facets")
		check(item.is_visible_in_tree() and item.material_override==prisoner._fade_paint,"equipped item keeps its grip and fade")
	check(prisoner.get_node("Root/Facets").material_override==prisoner._fade_paint,"body keeps its fade")
	check(model("hands",35.).get("_detail")==null,"first-person geometry never gets simplified")
	print("%d actor detail checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
