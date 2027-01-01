extends SceneTree
## Exercise the real camera, render layers and terrain edits. No writes to
## the player's preferences, no timing thresholds and no GPU required.
const Graphics = preload("res://graphics.gd")
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func run():
	check(Graphics.recommended("virgl (Mesa Intel)",false)=="performance","virtual GPU takes priority")
	check(Graphics.recommended("llvmpipe",false)=="performance","software rendering")
	check(Graphics.recommended("Intel UHD",false)=="balanced","integrated adapter")
	check(Graphics.recommended("discrete",false)=="quality","desktop default")
	var game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var graphics = game.graphics
	var terrain = game.terrain
	var camera: Camera3D = game.cam
	var original_mask := camera.cull_mask
	graphics.apply("quality")
	check(game.sun.shadow_enabled and root.msaa_3d==Viewport.MSAA_4X and root.scaling_3d_scale==1.0,"full resolution")
	graphics.apply("performance")
	check(not game.sun.shadow_enabled and root.msaa_3d==Viewport.MSAA_DISABLED and root.scaling_3d_scale<=0.75,"reduced cost")
	check(game.backdrop[0].get_node("Contact").visible,"title contact shadows")
	graphics.apply("balanced")
	check(game.sun.shadow_enabled and not game.backdrop[0].get_node("Contact").visible,"shadows restored")
	graphics.apply("invalid")
	check(graphics.mode=="balanced","invalid preset ignored")
	var entrance := Vector3i(0,-1,0)
	terrain.dig(entrance,true)
	var open = terrain.cells.duplicate(true)
	var ground = terrain._chunks[terrain._section_for(entrance+Vector3i.UP)]
	var cave = terrain._chunks[terrain._section_for(entrance)]
	check(ground[0].layers==Graphics.SURFACE_MASK and cave[0].layers==1,"terrain layers independent")
	camera.position = Vector3(5,-1.6,4)
	graphics.update_visibility()
	check(camera.cull_mask==original_mask,"view through shaft")
	terrain.cover(entrance,true)
	graphics.update_visibility()
	check(camera.cull_mask==(original_mask & ~Graphics.SURFACE_MASK),"sealed tunnel")
	check(ground[0].is_visible_in_tree() and not ground[1].disabled,"camera-only culling")
	camera.position.y = 1.4
	graphics.update_visibility()
	check(camera.cull_mask==original_mask,"periscope restores scenery")
	terrain.sync(open)
	check(terrain.can_see_surface(Vector3(1,-1,1)),"replicated opening")
	check(not terrain.can_see_surface(Vector3(15,-1.5,0)),"distant ladder outside sight line")
	check(terrain.can_see_surface(Vector3(15,-6,0)),"steep sight line from a lower tunnel")
	terrain.collapse(entrance)
	check(not terrain.can_see_surface(Vector3(0,-1,0)),"removed shaft")
	print("%d graphics checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
