extends Node3D
## Local origin is the shared face's floor midpoint. Three sliding leaves
## telescope into each jamb, so opening never clips through adjacent tunnels.

const Ground = preload("res://terrain.gd")
const HEIGHT := Ground.DEPTH + Ground.ROOF
const LEAF := Ground.CELL / 6.0
const CLEARANCE := Ground.CELL - 2.0 * LEAF
const THICKNESS := 0.21
const SECONDS := 0.34

var _leaves: Array[MeshInstance3D] = []
var _gate: StaticBody3D
var _opened := 0.0


func build(closed: bool) -> void:
	_gate = _barrier(0.0, CLEARANCE)
	for side in [-1, 1]:
		_barrier(side * (Ground.HALF - LEAF / 2.0), LEAF)

	var earth := StandardMaterial3D.new()
	earth.vertex_color_use_as_albedo = true
	earth.vertex_color_is_srgb = true
	earth.roughness = 0.95
	for i in 6:
		var leaf := MeshInstance3D.new()
		leaf.mesh = _panel(i)
		leaf.material_override = earth
		add_child(leaf)
		_leaves.append(leaf)
	set_closed(closed)
	_opened = 0.0 if closed else 1.0
	_slide()


func _barrier(x: float, width: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(width, HEIGHT, THICKNESS)
	var barrier := CollisionShape3D.new()
	barrier.shape = box
	barrier.position = Vector3(x, HEIGHT / 2.0, 0.0)
	body.add_child(barrier)
	return body


func set_closed(closed: bool) -> void:
	# A replicated toggle takes effect immediately, independent of frame rate.
	_gate.collision_layer = 1 if closed else 0


func animate(dt: float) -> void:
	var target := 1.0 if _gate.collision_layer == 0 else 0.0
	if _opened != target:
		_opened = move_toward(_opened, target, dt / SECONDS)
		_slide()


func _slide() -> void:
	var travel := smoothstep(0.0, 1.0, _opened)
	for i in _leaves.size():
		var x := (i + 0.5) * LEAF - Ground.HALF
		var jamb := signf(x) * (Ground.HALF - LEAF / 2.0)
		_leaves[i].position.x = lerpf(x, jamb, travel)


func _panel(index: int) -> ArrayMesh:
	var batch := Ground.Batch.new()
	# The inner leaves are thickest so that they nest over the others.
	var rank := mini(index, 5 - index)
	var depth := 0.022 + rank * 0.022
	batch.box(Vector3.UP * HEIGHT / 2.0, Vector3(LEAF, HEIGHT, depth * 2.0), Ground.DARK)
	for side in [-1, 1]:
		_facing(batch, index, depth, side)
		if rank == 2:
			_grip(batch, 0.12 if index == 2 else -0.12, side)
	return batch.mesh()


func _facing(batch: Ground.Batch, index: int, depth: float, side: int) -> void:
	# Seed each edge separately to continue the same strata across seams.
	var levels := [HEIGHT, 2.06, 1.81, 0.86, 0.61, 0.0]
	var tones := [Ground.EARTH, Ground.SAND, Ground.SOIL, Ground.EARTH, Ground.SOIL.darkened(0.15)]
	var rng := RandomNumberGenerator.new()
	var previous := PackedVector3Array()
	for edge in 2:
		rng.seed = 90 + index + edge if side > 0 else 190 + index - edge
		var column := PackedVector3Array()
		for j in levels.size():
			var y: float = levels[j]
			if j > 0 and j < levels.size() - 1:
				y += rng.randf_range(-0.1, 0.1)
			var z := depth + rng.randf_range(0.002, 0.020)
			column.append(Vector3((edge - 0.5) * LEAF * side, y, z * side))
		if edge > 0:
			for j in tones.size():
				var tint: Color = tones[j].darkened(rng.randf_range(-0.09, 0.1))
				batch.tri(previous[j], column[j], column[j + 1], tint)
				batch.tri(previous[j], column[j + 1], previous[j + 1], tint.darkened(0.04))
		previous = column


func _grip(batch: Ground.Batch, x: float, side: int) -> void:
	var metal := Ground.METAL
	for y in [1.04, 1.24]:
		batch.box(Vector3(x, y, 0.078 * side), Vector3(0.092, 0.067, 0.046), metal)
		batch.box(Vector3(x, y, 0.102 * side), Vector3(0.026, 0.026, 0.006), Color("ffbf50"))
	batch.box(Vector3(x, 1.14, 0.089 * side), Vector3(0.037, 0.15, 0.031), metal.lightened(0.3))
