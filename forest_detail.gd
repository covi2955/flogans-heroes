extends RefCounted
## Replace distant groves with one low-poly draw per grove. The trunk
## colliders remain in the original static bodies at every distance.
const SEGMENTS := 5
const UP := Vector3.UP
var _near: Array[GeometryInstance3D] = []
var _far: Array[GeometryInstance3D] = []
var _silhouette: ArrayMesh

func add_grove(grove: Node3D, trees: Array, material: Material) -> void:
	if not _silhouette:
		_silhouette = _tree()
		_silhouette.surface_set_material(0,material)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _silhouette
	batch.instance_count = trees.size()
	var bounds := AABB()
	for i in trees.size():
		var placement: Transform3D = trees[i][0]
		batch.set_instance_transform(i,placement)
		batch.set_instance_color(i,trees[i][1])
		var tree := placement*_silhouette.get_aabb()
		bounds = tree if i==0 else bounds.merge(tree)
	for child in grove.get_children():
		if child is MultiMeshInstance3D:
			bounds = bounds.merge(child.get_aabb())
	# Use one common range centre so trunks, crowns and their stand-in
	# change together, even at an uneven clearing along the edge of camp.
	for child in grove.get_children():
		if child is MultiMeshInstance3D:
			child.custom_aabb = bounds
			_near.append(child)
	var distant := MultiMeshInstance3D.new()
	distant.multimesh = batch
	distant.custom_aabb = bounds
	distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grove.add_child(distant)
	_far.append(distant)

func set_distance(meters: float) -> void:
	for part in _near:
		part.visibility_range_end = meters
	for part in _far:
		part.visibility_range_begin = meters

func _tree() -> ArrayMesh:
	# Normalized to tree height. Retain all three coloured tiers and the
	# trunk, omit caps and underside faces too small to see at this range.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in SEGMENTS:
		var a := Vector3.RIGHT.rotated(UP,-TAU*(i+0.5)/SEGMENTS)
		var b := Vector3.RIGHT.rotated(UP,-TAU*(i+1.5)/SEGMENTS)
		surface.set_color(Color("8c5262"))
		for point in [a,b,a+UP*13,a+UP*13,b,b+UP*13]:
			surface.add_vertex(point*0.025)
		for tier in 3:
			var radius := 0.245-0.047*tier
			var base := UP*(0.205+0.20*tier)
			surface.set_color([Color("83a2fb"),Color("bad6ff"),Color.WHITE][tier])
			surface.add_vertex(base+a*radius)
			surface.add_vertex(base+b*radius)
			surface.add_vertex(base+UP*0.45)
	surface.generate_normals()
	return surface.commit()
