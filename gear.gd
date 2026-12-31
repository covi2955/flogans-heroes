extends RefCounted
## Flat-shaded models batched to one mesh per moving joint.
## Units are meters. Front is -Z. Loft sections are (elevation, width, depth, z shift).

const Instruments = preload("res://instrument_models.gd")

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


func parcel(holder: Node3D, center: Vector3) -> void:
	# The same wrapped bundle shows stock in a tray, bin or in transit.
	const STRING := Color("ffdc8a")
	block(holder,center,Vector3(0.268,0.211,0.205),Color("bf7846"))
	block(holder,center,Vector3(0.021,0.219,0.213),STRING)
	block(holder,center,Vector3(0.276,0.223,0.02),STRING)
	for side in [-1,1]:
		var tag := center+Vector3(0.07,0.034,0.104*side)
		block(holder,tag,Vector3(0.083,0.071,0.006),Color("ffebca"))
		block(holder,tag+Vector3(0.014,0.011,0.004*side),Vector3(0.031,0.029,0.005),Color("b9352c"))


func perform(holder: Node3D, item: String) -> void:
	Instruments.build(self,holder,item,true,_first_person)


func equipment(holder: Node3D, what: String) -> void:
	const WOOD := Color("ad6034")
	const IRON := Color("8692a4")
	const BONE := Color("fff0c6")
	match what:
		"greatcoat","periscope","dummy","uniform","mustache":
			preload("res://props_kit.gd").equipment(self,holder,what)
		"harmonica", "guitar", "violin", "accordion", "snare":
			Instruments.build(self,holder,what,false,_first_person)
		"musicbench":
			_workshop_kit(holder,Color("b44261"),Vector3(0.36,0.185,0.174))
		"file","dossier":
			var large := what=="dossier"
			var tint := Color("ba422f") if large else Color("dfa457")
			var h := 0.33 if large else 0.27
			var d := 0.065 if large else 0.027
			block(holder,Vector3(0,0.087,0),Vector3(0.226,h,d),BONE)
			for side in [-1,1]:
				var face := float(side)*d*0.5
				block(holder,Vector3(0,0.082,face),Vector3(0.239,h,0.008),tint)
				block(holder,Vector3(0,0.082,face*1.02),Vector3(0.03,h+0.002,0.012),Color("694238"))
				block(holder,Vector3(0,0.149,face*1.08),Vector3(0.14,0.06,0.016),BONE)
				block(holder,Vector3(0,0.149,face*1.11),Vector3(0.10,0.016,0.018),Color("ad3026"))
			block(holder,Vector3(-0.066,0.094+h*0.5,-d*0.5),Vector3(0.106,0.031,0.007),tint)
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
		"coffee":
			_coffee(holder)
		"paper":
			_newspaper(holder)
		"pick":
			_pick(holder)
		"wrench":
			_wrench(holder)
		"rations":
			_rations(holder)
		"ammo":
			_ammo(holder)
		"press":
			_workshop_kit(holder, Color("358878"), Vector3(0.28,0.15,0.134))
		"kit", "still":
			_workshop_kit(holder, Color("cb5632"), Vector3(0.35,0.192,0.17))
		"mill":
			_workshop_kit(holder, Color("377cbe"), Vector3(0.43,0.232,0.20))
		"gunpress":
			_workshop_kit(holder, Color("a9313b"), Vector3(0.42,0.229,0.197))
		"spa":
			_workshop_kit(holder, Color("4bacbe"), Vector3(0.376,0.198,0.175))
		"bonepress":
			_workshop_kit(holder, Color("de952f"), Vector3(0.31,0.174,0.145))
		"chemist":
			_workshop_kit(holder, Color("8e5eb7"), Vector3(0.345,0.184,0.161))
		"boiler":
			_workshop_kit(holder, Color("b46535"), Vector3(0.46,0.251,0.216))
		"gun": _popper(holder)
		"charge": _noisemaker(holder)
		"demolition": _demo_bomb(holder)
		"component": _valve(holder)
		"nuts", "potatoes", "wheat", "fruit", "sugar": _ingredient(holder, what)
		"nutjuice", "moonshine", "beer", "wine", "rum": _drink(holder, what)


func _popper(holder: Node3D) -> void:
	const RED := Color("db4035")
	const DARK := Color("30394c")
	const BRASS := Color("ffc353")
	const BLUE := Color("308a93")
	const MUZZLE := Vector3(0,0.119,-0.077)
	const AXIS := Vector3(-PI/2,0,0)
	block(holder, Vector3.ZERO, Vector3(0.064,0.226,0.086), BLUE, Vector3(-0.19,0,0))
	block(holder, Vector3(0,-0.102,0.021), Vector3(0.072,0.031,0.104), DARK)
	block(holder, MUZZLE, Vector3(0.092,0.113,0.287), RED)
	block(holder, MUZZLE + Vector3.UP*0.053, Vector3(0.093,0.029,0.276), DARK)
	block(holder, Vector3(0,0.197,0.022), Vector3(0.022,0.033,0.04), BRASS)
	for side in [-1,1]:
		loft(holder, MUZZLE, [Vector4(0.046,0.07,0.07,0), Vector4(0.052,0.07,0.07,0)],
			BRASS, 8, Vector3(0,0,side*PI/2))
	# A comically large cork protrudes from the flared muzzle.
	loft(holder, MUZZLE, [Vector4(0.141,0.107,0.107,0), Vector4(0.206,0.13,0.13,0)], BLUE, 12, AXIS)
	loft(holder, MUZZLE, [Vector4(0.189,0.14,0.14,0), Vector4(0.217,0.14,0.14,0)], BRASS, 12, AXIS)
	loft(holder, MUZZLE, [Vector4(0.216,0.094,0.094,0), Vector4(0.291,0.121,0.121,0)], Color("d78745"), 10, AXIS)


func _demo_bomb(holder: Node3D) -> void:
	# Oversized cartoon sticks bundled behind the same twin-bell clock.
	const STRAP := Color("252e42")
	const BRASS := Color("ffbb42")
	const PAPER := Color("ffda91")
	const AT := Vector3(0,0.139,-0.05)
	const AXIS := Vector3(0,0,-PI/2)
	for row in [-1,0,1]:
		for column in [-1,1]:
			var stick := AT + Vector3(0,0.09*row,0.046*column)
			var length := 0.232 if row==0 else 0.224
			var red := Color("de3223") if row==0 else Color("f0472b")
			loft(holder, stick, [Vector4(-length,0.084,0.084,0),Vector4(-length+0.008,0.09,0.09,0),
				Vector4(length-0.008,0.09,0.09,0),Vector4(length,0.084,0.084,0)],red,10,AXIS)
			for side in [-1,1]:
				var tip: Vector3 = stick + Vector3.RIGHT*(length*side)
				loft(holder, tip, [Vector4(-0.002,0.068,0.068,0),Vector4(0.002,0.068,0.068,0)],PAPER,10,AXIS)
				loft(holder, tip, [Vector4(-0.004,0.033,0.033,0),Vector4(0.004,0.033,0.033,0)],STRAP,8,AXIS)
	for side in [-1,1]:
		var band := AT + Vector3(0.141*side,0,0)
		block(holder, band, Vector3(0.04,0.277,0.196), STRAP)
		block(holder, band + Vector3.BACK*0.099, Vector3(0.048,0.063,0.011), BRASS)
		block(holder, band + Vector3.BACK*0.106, Vector3(0.034,0.036,0.007), STRAP)
	_noisemaker(holder, AT + Vector3.BACK*0.145, true)


func _noisemaker(holder: Node3D, at := Vector3(0,0.08,0), mounted := false) -> void:
	const BRASS := Color("ffbb42")
	const INK := Color("32394b")
	const AXIS := Vector3(PI/2,0,0)
	loft(holder, at, [Vector4(-0.069,0.232,0.232,0), Vector4(0.069,0.232,0.232,0)], INK if mounted else Color("cf4432"), 12, AXIS)
	loft(holder, at, [Vector4(-0.073,0.199,0.199,0), Vector4(0.073,0.199,0.199,0)], BRASS, 12, AXIS)
	loft(holder, at, [Vector4(-0.076,0.177,0.177,0), Vector4(0.076,0.177,0.177,0)], Color("fff1cf"), 12, AXIS)
	for side in [-1,1]:
		var tilt := Vector3(0,0,-0.57*side)
		var bell := at + Vector3(0.077*side,0.117,0)
		loft(holder, bell, [Vector4(-0.014,0.111,0.111,0),Vector4(0.019,0.079,0.079,0),
			Vector4(0.029,0.029,0.029,0)], BRASS, 10, tilt)
		if not mounted:
			block(holder, at + Vector3(0.07*side,-0.107,0), Vector3(0.025,0.077,0.034), INK, -tilt)
		elif side==-1:
			continue
		var face: Vector3 = at + Vector3.BACK * side * 0.079
		for end in [-1,1]:
			block(holder, face + Vector3(0.078*end,0,0), Vector3(0.012,0.006,0.006), INK)
			block(holder, face + Vector3(0,0.078*end,0), Vector3(0.006,0.012,0.006), INK)
		block(holder, face + Vector3(0.015,0.026,0), Vector3(0.012,0.074,0.006), INK, Vector3(0,0,-0.53))
		block(holder, face + Vector3(-0.02,0.011,0), Vector3(0.051,0.012,0.006), INK, Vector3(0,0,-0.48))
		bulb(holder, face, Vector3(0.029,0.029,0.012), INK)
	block(holder, at + Vector3(0,0.133,0), Vector3(0.014,0.042,0.014), INK)
	block(holder, at + Vector3(0,0.154,0), Vector3(0.057,0.026,0.026), INK)


func _valve(holder: Node3D) -> void:
	const GOLD := Color("ffbd49")
	const STEEL := Color("445163")
	const GLASS := Color("87d9ed")
	loft(holder, Vector3.ZERO, [Vector4(-0.045,0.151,0.151,0), Vector4(0.045,0.151,0.151,0)], STEEL)
	loft(holder, Vector3.ZERO, [Vector4(0.056,0.123,0.123,0), Vector4(0.191,0.123,0.123,0),
		Vector4(0.216,0.08,0.08,0), Vector4(0.221,0.022,0.022,0)], GLASS, 10)
	loft(holder, Vector3.ZERO, [Vector4(0.032,0.158,0.158,0), Vector4(0.058,0.158,0.158,0)], GOLD)
	for i in 6:
		var pin := Vector3(sin(i*TAU/6)*0.05,-0.072,cos(i*TAU/6)*0.05)
		block(holder, pin, Vector3(0.02,0.054,0.02), GOLD)


func _ingredient(holder: Node3D, item: String) -> void:
	const LEAF := Color("699740")
	const PAPER := Color("ffebbf")
	const STEM := Color("834128")
	match item:
		"wheat":
			for i in range(-2,3):
				var tilt := Vector3(0,0,i*0.155)
				var stalk := Basis.from_euler(tilt)
				var root := Vector3(0,i % 2 * 0.029,i*0.004)
				block(holder, root + stalk.y*0.048, Vector3(0.013,0.296,0.013), Color("daa541"), tilt)
				for j in 5:
					var side := 2*(j%2)-1
					var tip := root + stalk * Vector3(side*0.011,0.165+j*0.019,side*0.001)
					block(holder, tip, Vector3(0.022,0.042,0.03), Color("ffca4b") if side==1 else Color("f79b26"),
						tilt+Vector3(0,0,-0.56*side))
			block(holder, Vector3.UP*0.072, Vector3(0.083,0.032,0.045), Color("c6482c"))
		"nuts", "potatoes":
			var nuts := item=="nuts"
			var sack := Color("8d5033") if nuts else Color("cb8e58")
			loft(holder, Vector3.ZERO, [Vector4(-0.048,0.137,0.124,0),Vector4(0.052,0.2,0.181,0),
				Vector4(0.116,0.188,0.17,0)], sack, 10)
			loft(holder, Vector3.ZERO, [Vector4(0.1,0.21,0.19,0),Vector4(0.128,0.21,0.19,0)], PAPER, 10)
			for i in 4:
				var angle := i*PI/2 + 0.25
				var center := Vector3(0.051*sin(angle),0.143+0.011*(i%2),0.048*cos(angle))
				if nuts:
					bulb(holder, center, Vector3(0.071,0.092,0.072), Color("db8939"))
					bulb(holder, center+Vector3.UP*0.035, Vector3(0.08,0.043,0.081), STEM)
					block(holder, center+Vector3.UP*0.057, Vector3(0.014,0.021,0.014), STEM)
				else:
					bulb(holder, center, Vector3(0.102,0.152,0.091), Color("dc9f4e"), Vector3(0.22,angle,0.46))
		"fruit":
			for side in [-1,1]:
				bulb(holder, Vector3(0.033*side,0.081,0), Vector3(0.152,0.19,0.201), Color("d83227"))
			block(holder, Vector3(0,0.19,0), Vector3(0.014,0.059,0.015), STEM, Vector3(0,0,0.23))
			bulb(holder, Vector3(0.04,0.207,0), Vector3(0.106,0.035,0.057), LEAF, Vector3(0,0,0.36))
		"sugar":
			const BLUE := Color("408ec0")
			loft(holder, Vector3.ZERO, [Vector4(-0.054,0.194,0.134,0), Vector4(0.191,0.194,0.134,0),
				Vector4(0.236,0.194,0.016,0)], PAPER, 4)
			for h in [-0.033,0.18]:
				block(holder, Vector3.UP*h, Vector3(0.197,0.032,0.138), BLUE)
			block(holder, Vector3.UP*0.238, Vector3(0.197,0.027,0.02), BLUE)
			for side in [-1,1]:
				var face := Vector3(0,0.079,side*0.068)
				for cube in [Vector3(-0.034,-0.025,0), Vector3(0.034,-0.025,0), Vector3(0,0.035,0)]:
					block(holder, face+cube, Vector3(0.058,0.055,0.006), BLUE)
					block(holder, face+cube, Vector3(0.047,0.044,0.009), Color.WHITE)


func _drink(holder: Node3D, item: String) -> void:
	# Glass color, shoulder height, silhouette and label identify each drink.
	const CREAM := Color("ffedbe")
	const INK := Color("402f36")
	const RED := Color("ba3431")
	const BRASS := Color("ffbc3c")
	const STYLES := {
		"nutjuice": [Color("edb568"),Color("427b49"),0.126,0.124,0.204],
		"moonshine": [Color("d3e9e7"),Color("5484a7"),0.161,0.136,0.219],
		"beer": [Color("ab5920"),Color("e69c26"),0.121,0.131,0.242],
		"wine": [Color("385542"),Color("8f2e50"),0.112,0.17,0.301],
		"rum": [Color("633327"),RED,0.147,0.132,0.245]
	}
	var style: Array = STYLES[item]
	var glass: Color = style[0]
	var tint: Color = style[1]
	var width: float = style[2]
	var shoulder: float = style[3]
	var top: float = style[4]
	var neck := 0.064 if item=="moonshine" else 0.046
	var sides := 4 if item=="rum" else 10
	loft(holder, Vector3.ZERO, [Vector4(-0.083,width-0.013,width-0.013,0),
		Vector4(-0.069,width,width,0),Vector4(shoulder,width,width,0),
		Vector4(shoulder+0.047,neck,neck,0), Vector4(top,neck,neck,0)], glass, sides)
	loft(holder, Vector3.ZERO, [Vector4(top-0.024,neck+0.009,neck+0.009,0),
		Vector4(top+0.006,neck+0.009,neck+0.009,0)], BRASS if item=="rum" else tint, 10)
	loft(holder, Vector3.ZERO, [Vector4(top+0.006,neck-0.006,neck-0.006,0),
		Vector4(top+0.026,neck-0.006,neck-0.006,0)], Color("c68747"), 8)
	loft(holder, Vector3.ZERO, [Vector4(0.021,width+0.004,width+0.004,0),
		Vector4(0.119,width+0.004,width+0.004,0)], tint, sides)
	if item=="moonshine":
		for h in [0.112,0.178]:
			block(holder, Vector3(0.074,h,0), Vector3(0.095,0.021,0.021), glass)
		block(holder, Vector3(0.113,0.145,0), Vector3(0.021,0.078,0.021), glass)
	for side in [-1,1]:
		var at := Vector3(0,0.074,side*(width*0.5+0.003))
		match item:
			"rum":
				bulb(holder, at+Vector3.UP*0.011, Vector3(0.065,0.052,0.014), CREAM)
				block(holder, at+Vector3.DOWN*0.016, Vector3(0.039,0.026,0.009), CREAM)
				for x in [-0.014,0.014]:
					block(holder, at+Vector3(x,0.01,0), Vector3(0.015,0.016,0.017), INK)
			"moonshine":
				for tilt in [-0.7,0.7]:
					block(holder, at, Vector3(0.013,0.081,0.006), CREAM, Vector3(0,0,tilt))
			"wine":
				for berry in [Vector3(-0.014,0.015,0),Vector3(0.014,0.015,0),Vector3(0,-0.012,0)]:
					bulb(holder, at+berry, Vector3(0.029,0.029,0.008), CREAM)
			"beer":
				for tilt in [-0.45,0.0,0.45]:
					block(holder, at+Vector3(-tilt*0.038,0,0), Vector3(0.011,0.061,0.006), CREAM, Vector3(0,0,tilt))
			"nutjuice":
				bulb(holder, at, Vector3(0.046,0.053,0.008), CREAM)
				block(holder, at+Vector3.UP*0.023, Vector3(0.057,0.019,0.01), BRASS)


func _workshop_kit(holder: Node3D, tint: Color, size: Vector3) -> void:
	const IRON := Color("394657")
	const BRASS := Color("fbc454")
	const STENCIL := Color("ffefcf")
	var center := Vector3(-0.048,size.y/2+0.02,0)
	block(holder, center, size, tint)
	block(holder, center + Vector3.DOWN * (size.y/2-0.005), Vector3(size.x+0.01,0.022,size.z+0.008), IRON)
	loft(holder, center, [Vector4(size.y/2-0.019,size.x+0.014,size.z+0.014,0),
		Vector4(size.y/2,size.x+0.014,size.z+0.014,0), Vector4(size.y/2+0.035,size.x-0.034,size.z-0.038,0)], tint.darkened(0.2), 4)
	block(holder, center + Vector3.UP * (size.y/2+0.079), Vector3(0.136,0.024,0.026), IRON)
	for side in [-1, 1]:
		block(holder, center + Vector3(0.056*side,size.y/2+0.055,0), Vector3(0.024,0.051,0.026), IRON)
		for x in [-1, 1]:
			block(holder, center + Vector3(x*(size.x/2-0.046),size.y/2-0.033,(size.z/2+0.007)*side), Vector3(0.031,0.058,0.01), BRASS)
		# Open-ended wrench on both faces of the toolbox.
		var face := center + Vector3(0,0,(size.z/2+0.001)*side)
		block(holder, face, Vector3(0.104,0.021,0.005), STENCIL)
		bulb(holder, face + Vector3.LEFT * 0.056, Vector3(0.045,0.045,0.008), STENCIL)
		block(holder, face + Vector3.RIGHT * 0.045, Vector3(0.016,0.052,0.005), STENCIL)
		for y in [-1, 1]:
			block(holder, face + Vector3(0.064,0.026*y,0), Vector3(0.045,0.015,0.005), STENCIL)


func _wrench(holder: Node3D) -> void:
	const IRON := Color("566177")
	const CHROME := Color("c2dce3")
	const GRIP := Color("d8492b")
	const BRASS := Color("ffc151")
	loft(holder,Vector3.ZERO,[Vector4(-0.155,0.051,0.04,0),
		Vector4(0.093,0.047,0.031,0),Vector4(0.244,0.069,0.042,0)],IRON,6)
	loft(holder,Vector3.ZERO,[Vector4(-0.171,0.078,0.064,0),
		Vector4(-0.152,0.071,0.057,0),Vector4(0.081,0.058,0.053,0),
		Vector4(0.094,0.071,0.059,0)],GRIP)
	for y in [-0.132,-0.108,0.073]:
		loft(holder,Vector3(0,y,0),[Vector4(-0.005,0.074,0.059,0),
			Vector4(0.005,0.074,0.059,0)],GRIP.darkened(0.35))
	# Offset jaws and a striped brass thumb screw, visible in either hand.
	var head := Vector3(0,0.244,0)
	var tilt := Vector3(0,0,-0.31)
	var axis := Basis.from_euler(tilt)
	loft(holder,head,[Vector4(-0.046,0.07,0.043,0),Vector4(-0.004,0.158,0.059,0),
		Vector4(0.045,0.165,0.062,0)],CHROME,6,tilt)
	for side in [-1,1]:
		var jaw := head+axis*Vector3(side*0.062,0,0)
		loft(holder,jaw,[Vector4(0.028,0.047,0.058,0),Vector4(0.077,0.047,0.056,0),
			Vector4(0.117+0.013*side,0.03,0.042,0)],CHROME if side==1 else IRON,4,tilt)
	block(holder,head,Vector3(0.087,0.039,0.065),IRON.darkened(0.4),tilt)
	for i in 5:
		block(holder,head+axis*Vector3(0.015*(i-2),0,0),Vector3(0.011,0.028,0.077),BRASS,tilt)


func _pick(holder: Node3D) -> void:
	const STEEL := Color("555e72")
	const EDGE := Color("bfd1da")
	const HEAD := Vector3(0, 0.45, 0)
	loft(holder, Vector3.ZERO, [Vector4(-0.26,0.055,0.055,0),
		Vector4(0.51,0.049,0.049,0)], Color("b9713b"))
	block(holder, HEAD, Vector3(0.109,0.093,0.095), STEEL.darkened(0.23))
	for side in [-1, 1]:
		# Bend the two arms down from the socket. One ends in a broad chisel.
		var tilt := Vector3(PI/2, side * PI/2, 0)
		var bevel := Vector4(0.226,0.072 if side == 1 else 0.041,0.046,0.055)
		loft(holder, HEAD, [Vector4(0.05,0.075,0.078,0),
			Vector4(0.14,0.059,0.065,0.013), bevel], STEEL, 6, tilt)
		loft(holder, HEAD, [bevel,
			Vector4(0.303,0.106 if side == 1 else 0.006,0.007,0.126)], EDGE, 6, tilt)
	for y in [0.326, 0.356, 0.386]:
		loft(holder, Vector3(0,y,0), [Vector4(-0.014,0.064,0.064,0),
			Vector4(0.014,0.064,0.064,0)], Color("ac412d"))


func _rations(holder: Node3D) -> void:
	const PAPER := Color("dda052")
	const LABEL := Color("b33d26")
	const CREAM := Color("ffeece")
	var center := Vector3(-0.048, 0.105, 0)
	block(holder, center, Vector3(0.275,0.178,0.133), PAPER)
	block(holder, center, Vector3(0.145,0.182,0.136), LABEL)
	for side in [-1, 1]:
		block(holder, center + Vector3(0.105*side,0,0), Vector3(0.012,0.185,0.14), CREAM)
		# Stencil a fork and spoon on both sides of the paper sleeve.
		var spoon := center + Vector3(-0.03,0,0.069 * side)
		var fork := spoon + Vector3.RIGHT * 0.06
		for utensil in [spoon, fork]:
			block(holder, utensil, Vector3(0.012,0.097,0.004), CREAM)
		bulb(holder, spoon + Vector3.UP * 0.033, Vector3(0.041,0.056,0.008), CREAM)
		block(holder, fork + Vector3.UP * 0.022, Vector3(0.04,0.022,0.004), CREAM)
		for x in [-0.016, 0.0, 0.016]:
			block(holder, fork + Vector3(x,0.045,0), Vector3(0.008,0.03,0.004), CREAM)


func _ammo(holder: Node3D) -> void:
	const OLIVE := Color("53623f")
	const METAL := Color("343d39")
	const BRASS := Color("ffcb5f")
	var center := Vector3(-0.048, 0.102, 0)
	block(holder, center, Vector3(0.292,0.165,0.137), OLIVE)
	block(holder, center + Vector3.UP * 0.086, Vector3(0.301,0.033,0.149), METAL)
	block(holder, center + Vector3.UP * 0.142, Vector3(0.137,0.018,0.02), METAL)
	for side in [-1, 1]:
		block(holder, center + Vector3(0.058*side,0.12,0), Vector3(0.02,0.05,0.02), METAL)
		block(holder, center + Vector3(0.15*side,0.05,0), Vector3(0.018,0.088,0.064), BRASS)
		for i in [-1, 0, 1]:
			var face := center + Vector3(i*0.042,0,0.069*side)
			loft(holder, face, [Vector4(-0.041,0.026,0.005,0),
				Vector4(0.017,0.026,0.005,0), Vector4(0.046,0.004,0.005,0)], BRASS, 4)
			block(holder, face - Vector3.UP * 0.05, Vector3(0.029,0.009,0.005), BRASS)


func _coffee(holder: Node3D) -> void:
	const ENAMEL := Color("ffefcf")
	const BLUE := Color("325475")
	var center := Vector3(-0.144, 0, 0)
	loft(holder, center, [Vector4(-0.093,0.157,0.157,0),
		Vector4(-0.082,0.175,0.175,0), Vector4(0.088,0.188,0.188,0)], ENAMEL, 12)
	loft(holder, center, [Vector4(0.08,0.196,0.196,0), Vector4(0.096,0.196,0.196,0)], BLUE, 12)
	loft(holder, center, [Vector4(0.096,0.167,0.167,0), Vector4(0.097,0.167,0.167,0)], Color("552918"), 12)
	block(holder, Vector3.ZERO, Vector3(0.028,0.138,0.028), BLUE)
	for side in [-1, 1]:
		block(holder, Vector3(-0.04,side * 0.056,0), Vector3(0.086,0.028,0.028), BLUE)
		block(holder, center + Vector3(0,0,side * 0.092), Vector3(0.051,0.051,0.005),
			BLUE, Vector3(0,0,PI/4))


func _newspaper(holder: Node3D) -> void:
	const PAGE := Color("f7e6bc")
	const PRINT := Color("484455")
	const RULE := Color("bf4e35")
	var center := Vector3(-0.31, 0.024, 0)
	block(holder, center, Vector3(0.658,0.452,0.012), PAGE)
	# Only the reader sees the inside. The squad sees the front page.
	var side := 1 if _first_person else -1
	var face := center + Vector3(0,0,0.008 * side)
	var title := Label3D.new()
	title.text = "THE CAMP BUGLE"
	title.modulate = PRINT
	title.font_size = 54
	title.outline_size = 0
	title.pixel_size = 0.00135
	title.rotation.y = 0.0 if _first_person else PI
	title.position = face + Vector3.UP * 0.17
	holder.add_child(title)
	block(holder, face + Vector3.UP * 0.126, Vector3(0.616,0.013,0.002), RULE)
	block(holder, face - Vector3.UP * 0.055, Vector3(0.007,0.307,0.002), PAGE.darkened(0.23))
	for column in 4:
		var x := (column - 1.5) * 0.156
		for row in 14:
			if column < 2 and row < 7:
				continue
			var width := 0.091 if (row + column) % 5 == 0 else 0.135
			var pos := face + Vector3(x, 0.098 - row * 0.022, 0)
			block(holder, pos, Vector3(width,0.013 if row == 0 else 0.008,0.002), PRINT)
	# A tiny illustration of the camp at sunrise.
	var inset := face + Vector3(-0.156,0.035,0)
	block(holder, inset, Vector3(0.293,0.141,0.002), Color("9faeb0"))
	block(holder, inset + Vector3(0,-0.048,0.002 * side), Vector3(0.293,0.045,0.002), PRINT)
	bulb(holder, inset + Vector3(0.091,0.025,0.004 * side), Vector3(0.056,0.056,0.004), RULE)
	for tree in [-1,0,1]:
		loft(holder, inset + Vector3(-0.053 + tree * 0.066,0,0.005 * side),
			[Vector4(-0.032,0.065,0.003,0), Vector4(0.049-abs(tree)*0.023,0.002,0.003,0)], PRINT, 4)
