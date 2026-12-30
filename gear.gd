extends RefCounted
## Flat-shaded models batched to one mesh per moving joint.
## Units are meters. Front is -Z. Loft sections are (elevation, width, depth, z shift).

var _parts := {}
var _first_person := false
static var _paint: StandardMaterial3D

func _init(first_person := false) -> void:
	_first_person = first_person
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.86

func finish() -> void:
	for joint: Node3D in _parts:
		var visual := MeshInstance3D.new()
		visual.name = "Facets"
		visual.mesh = _parts[joint].commit()
		visual.material_override = _paint
		if _first_person:
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joint.add_child(visual)
	_parts.clear()

func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((c-a).cross(b-a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func loft(joint: Node3D, center: Vector3, rings: Array, color: Color, sides := 8, tilt := Vector3.ZERO) -> void:
	if not _parts.has(joint):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[joint] = surface
	var st: SurfaceTool = _parts[joint]
	st.set_color(color)
	var basis := Basis.from_euler(tilt)
	var last := PackedVector3Array()
	for section: Vector4 in rings:
		var row := PackedVector3Array()
		var axis := center + basis * Vector3(0, section.x, section.w)
		for i in sides:
			var t := (i-0.5) * TAU / sides
			var radius := 0.5 / cos(PI / sides)
			row.append(axis + basis * Vector3(sin(t) * radius * section.y, 0, -cos(t) * radius * section.z))
		for i in sides:
			var j := (i+1) % sides
			if last.is_empty():
				_triangle(st, axis, row[j], row[i])
			else:
				_triangle(st, last[i], last[j], row[j])
				_triangle(st, last[i], row[j], row[i])
		last = row
	var top: Vector4 = rings.back()
	var end := center + basis * Vector3(0, top.x, top.w)
	for i in sides:
		_triangle(st, end, last[i], last[(i+1) % sides])

func block(joint: Node3D, center: Vector3, size: Vector3, color: Color, tilt := Vector3.ZERO) -> void:
	loft(joint, center, [Vector4(-size.y/2,size.x,size.z,0), Vector4(size.y/2,size.x,size.z,0)], color, 4, tilt)

func bulb(joint: Node3D, center: Vector3, size: Vector3, color: Color, tilt := Vector3.ZERO) -> void:
	var rings := []
	for height: float in [-0.98, -0.75, -0.33, 0.33, 0.75, 0.98]:
		var r := sqrt(1.0 - height*height)
		rings.append(Vector4(height * size.y / 2, r*size.x, r*size.z, 0))
	loft(joint, center, rings, color, 8, tilt)

func equipment(holder: Node3D, what: String) -> void:
	const WOOD := Color("ad6034")
	const IRON := Color("8692a4")
	const BONE := Color("fff0c6")
	match what:
		"shovel":
			block(holder, Vector3(0,0.06,0), Vector3(0.044,0.64,0.044), WOOD)
			block(holder, Vector3(0,0.34,0), Vector3(0.075,0.12,0.065), IRON.darkened(0.28))
			loft(holder, Vector3.ZERO, [Vector4(0.36,0.23,0.055,0), Vector4(0.55,0.21,0.045,0.025), Vector4(0.63,0.065,0.03,0.04)], IRON, 4)
			block(holder, Vector3(0,-0.25,0), Vector3(0.16,0.045,0.045), WOOD)
		"spoon":
			block(holder, Vector3(0,0.03,0), Vector3(0.028,0.26,0.013), IRON)
			bulb(holder, Vector3(0,0.21,0), Vector3(0.10,0.145,0.043), Color("d1dce4"))
			bulb(holder, Vector3(0,0.215,0.01), Vector3(0.077,0.105,0.032), IRON)
		"plank":
			block(holder, Vector3(0,0.08,0), Vector3(0.13,0.74,0.059), WOOD)
			for side in [-1,1]:
				block(holder, Vector3(0.03*side,0.08,0.0299), Vector3(0.009,0.65,0.003), WOOD.lightened(0.25), Vector3(0,0,0.031*side))
			block(holder, Vector3(-0.02,0.38,0.03), Vector3(0.02,0.02,0.012), IRON.darkened(0.35))
		"bone":
			block(holder, Vector3.ZERO, Vector3(0.056,0.31,0.056), BONE)
			for end in [-1,1]:
				for side in [-1,1]:
					bulb(holder, Vector3(0.032*side,0.137*end,0), Vector3(0.081,0.09,0.073), BONE)
		"bottle":
			loft(holder, Vector3.ZERO, [Vector4(-0.09,0.105,0.105,0),Vector4(0.12,0.105,0.105,0),Vector4(0.16,0.046,0.046,0),Vector4(0.24,0.046,0.046,0)], Color("32684d"))
			loft(holder, Vector3.ZERO, [Vector4(-0.04,0.107,0.107,0),Vector4(0.09,0.107,0.107,0)], Color("fee4a5"))
			block(holder, Vector3(0,0.057,0.054), Vector3(0.035,0.035,0.007), Color("ba4732"),Vector3(0,0,PI*0.25))
			block(holder, Vector3(0,0.236,0), Vector3(0.05,0.034,0.05), Color("e9b058"))
		"crate":
			block(holder, Vector3(0,0.08,0), Vector3(0.31,0.25,0.21), WOOD)
			for end in [-1,1]:
				block(holder, Vector3(0,0.08 + end*0.103,0), Vector3(0.32,0.04,0.23), WOOD.lightened(0.23))
			block(holder, Vector3(0,0.08,0.115), Vector3(0.305,0.04,0.015), WOOD.lightened(0.17), Vector3(0,0,0.5))
		"dirt":
			loft(holder, Vector3.ZERO, [Vector4(-0.08,0.18,0.18,0),Vector4(0.01,0.23,0.23,0),Vector4(0.10,0.17,0.17,0),Vector4(0.14,0.075,0.075,-0.026)], Color("905332"), 6)
			for i in 3:
				block(holder, Vector3(0.057*i-0.06,0.103,0.049), Vector3(0.066,0.059,0.073), Color("b6754c"), Vector3(i,0.3*i,0.24*i))
