extends Node3D
## A searchlight pivots independently of the timber tower. The cone, the
## shader's shadow map and the guard sight check share one lamp transform.
const ROOF_MASK := 1 << 8
const COVER_MASK := 1 | ROOF_MASK
const ANGLE := 8.0
const RANGE := 36.0
const RIM_SAMPLES := 32
const RIM_RADIUS := 0.295
const FORWARD := Vector3.FORWARD
const UP := Vector3.UP
const WARM := Color("fff1be")

var _spot := SpotLight3D.new()
var _mesh: ImmediateMesh
var _rays := PhysicsRayQueryParameters3D.new()
var _inward: Vector3
var _phase: float
var _last_draw := -1.0
var _drawing := false

func build(world,corner:Vector3,index:int):
	name = "Searchlight"
	_inward = -corner.normalized()
	_phase = index * 1.75
	var turn := Basis(Vector3.RIGHT,PI/2)
	world._shape(self,"pole",Vector3.ZERO,Vector3(0.87,0.94,0.87),world.IRON,turn)
	world._shape(self,"pole",FORWARD*0.35,Vector3(0.94,0.14,0.94),world.GOLD,turn)
	world._shape(self,"pole",FORWARD*0.46,Vector3(0.92,0.09,0.92),world.INK,turn)
	world._shape(self,"pole",FORWARD*0.51,Vector3(0.73,0.04,0.73),world.CANVAS,turn)
	for side in [-1,1]:
		world._shape(self,"pole",Vector3.RIGHT*0.452*side,Vector3(0.26,0.1,0.26),world.GOLD,Basis(Vector3.BACK,PI/2))
	add_child(_spot)
	_spot.position = FORWARD*0.535
	_spot.light_color = WARM
	_spot.light_energy = 5.0
	_spot.spot_angle = ANGLE
	_spot.spot_range = RANGE
	_spot.spot_attenuation = 0.58
	_spot.shadow_enabled = true
	_spot.shadow_bias = 0.06
	_spot.hide()
	_rays.collision_mask = COVER_MASK
	_drawing = DisplayServer.get_name()!="headless"
	if _drawing:
		_make_beam()
	update(0.0,false)

func _make_beam():
	_mesh = ImmediateMesh.new()
	var shaft := MeshInstance3D.new()
	var glass_disk := MeshInstance3D.new()
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = WARM
	var lens := CylinderMesh.new()
	lens.radial_segments = 16
	lens.top_radius = 0.365
	lens.bottom_radius = 0.365
	lens.height = 0.02
	lens.material = glass
	_spot.add_child(glass_disk)
	glass_disk.mesh = lens
	glass_disk.rotation.x = PI/2
	glass_disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var haze := StandardMaterial3D.new()
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.vertex_color_use_as_albedo = true
	_spot.add_child(shaft)
	shaft.mesh = _mesh
	shaft.material_override = haze
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update(elapsed:float,active:bool):
	if _spot.visible!=active:
		_spot.visible = active
		_last_draw = -1.0
	if not active and _last_draw>=0:
		return
	# Sweep from the perimeter lane across the roofs to the opposite lane.
	# Deriving the direction from camp time keeps remote clients in step.
	var yaw := sin(elapsed*0.36+_phase)*0.80
	var reach := 21.0+sin(elapsed*0.52+_phase)*4.0
	var target := global_position+_inward.rotated(UP,yaw)*reach
	target.y = 0
	look_at(target,UP)
	if not active:
		_last_draw = elapsed
	elif _drawing and (_last_draw<0 or absf(elapsed-_last_draw)>=1.0/24.0):
		_clip_beam()
		_last_draw = elapsed

func reaches(point:Vector3) -> bool:
	if point.y<0 or not _spot.is_visible_in_tree():
		return false
	var delta := point-_spot.global_position
	if delta.length_squared()>RANGE*RANGE or delta.normalized().dot(-_spot.global_basis.z)<cos(deg_to_rad(ANGLE)):
		return false
	_rays.from = _spot.global_position
	_rays.to = point
	return get_world_3d().direct_space_state.intersect_ray(_rays).is_empty()

func _clip_beam():
	# End the visible shaft independently around its rim. A single center
	# sample would make the whole beam pop when it crosses a roof edge.
	var space := get_world_3d().direct_space_state
	_rays.from = _spot.global_position
	var radius := tan(deg_to_rad(ANGLE))*RANGE
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in RIM_SAMPLES+1:
		var angle := i*TAU/RIM_SAMPLES
		var spoke := Vector3(cos(angle),sin(angle),0)
		var far := (FORWARD*RANGE+spoke*radius).normalized()*RANGE
		_rays.to = _spot.to_global(far)
		var hit := space.intersect_ray(_rays)
		if not hit.is_empty():
			far = _spot.to_local(hit.position)
		_mesh.surface_set_color(Color(WARM,0.15))
		_mesh.surface_add_vertex(spoke*RIM_RADIUS)
		_mesh.surface_set_color(Color(WARM,0.045))
		_mesh.surface_add_vertex(far)
	_mesh.surface_end()
