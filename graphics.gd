extends RefCounted
## Per-device presentation. The host's lights, collision checks, AI and
## simulation clock must never depend on a player's graphics preference.
# Only the player camera uses this mask. Keep physics and light masks intact.
const SURFACE_LAYER := 2
const SURFACE_MASK := 1 << (SURFACE_LAYER - 1)
const MODES := ["performance", "balanced", "quality"]
var mode := ""
var _game
var _contact: PlaneMesh

func _init(game):
	_game = game

static func recommended(adapter: String, low_power: bool) -> String:
	var gpu := adapter.to_lower()
	# In ChromeOS the Linux guest frequently sees a virtual or software GPU.
	for token in ["llvmpipe", "softpipe", "swiftshader", "virgl", "virtio", "gfxstream", "venus", "lavapipe"]:
		if gpu.contains(token):
			return "performance"
	if low_power:
		return "performance"
	if gpu.contains("intel") or gpu.contains("integrated"):
		return "balanced"
	return "quality"

func setup(settings: ConfigFile):
	# Some ChromeOS Linux guests expose the physical GPU name.
	var chromeos := OS.has_feature("linux") and DirAccess.dir_exists_absolute("/mnt/chromeos")
	var default_mode := recommended(RenderingServer.get_video_adapter_name(), chromeos or OS.has_feature("mobile"))
	var saved = settings.get_value("video", "preset", default_mode)
	apply(saved if saved is String and saved in MODES else default_mode)
	_game.get_viewport().size_changed.connect(_scale)

func apply(preset: String):
	if preset not in MODES or preset==mode:
		return
	mode = preset
	var light: DirectionalLight3D = _game.sun
	var viewport: Viewport = _game.get_viewport()
	var full := mode=="quality"
	var fast := mode=="performance"
	# A slow graphics frame should not slow the player down. Allow up to
	# 250 ms of catch-up on Performance without changing the fixed tick.
	var budget: int = ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame",8)
	Engine.max_physics_steps_per_frame = maxi(budget,ceili(Engine.physics_ticks_per_second*0.25)) if fast else budget
	viewport.msaa_3d = Viewport.MSAA_4X if full else Viewport.MSAA_DISABLED
	viewport.mesh_lod_threshold = 1.65 if fast else (1.25 if not full else 1.0)
	# Keep the searchlights shadowed even at the lowest setting. Light
	# leaking through a roof would give players the wrong stealth cue.
	viewport.positional_shadow_atlas_size = 512 if fast else (2048 if full else 1024)
	light.shadow_enabled = not fast
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if full else DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 52.0 if full else 27.0
	light.directional_shadow_blend_splits = full
	RenderingServer.directional_shadow_atlas_set_size(2048 if full else 1024, true)
	for actor in _game.backdrop:
		_menu_shadow(actor,fast)
	_game.world.set_render_detail(mode)
	_scale()

# A small shared contact patch anchors the three title characters to
# the flat parade ground when the directional shadow pass is off.
func _menu_shadow(actor: Node3D, enabled: bool):
	var patch: MeshInstance3D = actor.get_node_or_null("Contact")
	if patch:
		patch.visible = enabled
		return
	if not enabled:
		return
	if not _contact:
		var texture := GradientTexture2D.new()
		texture.gradient = Gradient.new()
		texture.gradient.colors = PackedColorArray([Color("281d22a0"),Color("281d2200")])
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5,0.5)
		texture.fill_to = Vector2(1.0,0.5)
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_texture = texture
		_contact = PlaneMesh.new()
		_contact.size = Vector2(1.34,1.08)
		_contact.material = material
	patch = MeshInstance3D.new()
	patch.name = "Contact"
	patch.mesh = _contact
	patch.position.y = 0.018
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(patch)

func update_visibility():
	var camera: Camera3D = _game.cam
	var show_surface: bool = _game.terrain.can_see_surface(camera.global_position)
	if camera.get_cull_mask_value(SURFACE_LAYER) != show_surface:
		camera.set_cull_mask_value(SURFACE_LAYER,show_surface)

func _scale():
	# Scale just the 3D buffer. Text, mouse picking and UI retain native
	# resolution. Bound the pixel count when a small GPU drives a large panel.
	var viewport: Viewport = _game.get_viewport()
	var height := maxf(1.0, viewport.get_visible_rect().size.y * viewport.get_final_transform().y.length())
	match mode:
		"performance":
			viewport.scaling_3d_scale = clampf(405.0 / height, 0.25, 0.75)
		"balanced":
			viewport.scaling_3d_scale = clampf(810.0 / height, 0.5, 1.0)
		"quality":
			viewport.scaling_3d_scale = 1.0
