extends RefCounted
## All pieces are batched with Gear. Only performers need separate moving
## parts, so carried props and floor loot keep their single, flat mesh.

const EBONY := Color("302133")
const ROSEWOOD := Color("78362b")
const SPRUCE := Color("ffb354")
const CHERRY := Color("ca3431")
const CREAM := Color("ffe9b5")
const GOLD := Color("ffbe39")
const STEEL := Color("bed8e4")
const INK := Color("273349")
const GRILL := Color("318c91")

static func build(mesh, holder: Node3D, item: String, playing: bool, view := false) -> void:
	match item:
		"guitar", "violin":
			# Carry upright. In the playing pose the neck extends to the left.
			var body := holder
			if playing:
				body = _joint(holder,"Body")
				body.rotation.z = PI/2
			_strings(mesh,body,item=="violin",playing,view)
			if playing and item=="violin":
				var bow := _joint(holder,"Bow")
				mesh.block(bow,Vector3(0,0.225,0),Vector3(0.016,0.59,0.016),ROSEWOOD)
				mesh.block(bow,Vector3(0,0.28,0.026),Vector3(0.011,0.48,0.008),CREAM)
				mesh.block(bow,Vector3(0,0.013,0.01),Vector3(0.028,0.085,0.042),EBONY)
				mesh.block(bow,Vector3(0,0.511,0.011),Vector3(0.017,0.019,0.039),SPRUCE)
				mesh.block(bow,Vector3(0,-0.06,0),Vector3(0.025,0.021,0.026),GOLD)
		"accordion": _accordion(mesh,holder,playing,view)
		"snare":
			_snare(mesh,holder,playing)
			if playing and not view:
				_sling(mesh,holder)
		"harmonica": _harmonica(mesh,holder,playing)


static func _joint(parent: Node3D, title: String) -> Node3D:
	var joint := Node3D.new()
	joint.name = title
	parent.add_child(joint)
	return joint


static func _harmonica(mesh, n: Node3D, playing: bool) -> void:
	var at := Vector3.ZERO if playing else Vector3(-0.085,0.064,0)
	mesh.block(n,at,Vector3(0.285,0.034,0.076),INK)
	for side: int in [-1,1]:
		mesh.block(n,at+Vector3(side*0.134,0,0),Vector3(0.018,0.052,0.081),GRILL)
		mesh.block(n,at+Vector3(0,0.017*side,0),Vector3(0.284,0.007,0.082),GOLD)
		mesh.block(n,at+Vector3(0,0.027*side,0),Vector3(0.267,0.014,0.078),STEEL)
		mesh.block(n,at+Vector3(0.117*side,0.034,0),Vector3(0.011,0.004,0.011),INK)
	# Ten reed chambers and a stamped brass diamond on the polished cover.
	for i in 11:
		mesh.block(n,at+Vector3((i-5)*0.024,0,0),Vector3(0.006,0.03,0.081),CREAM)
	mesh.block(n,at+Vector3.UP*0.034,Vector3(0.042,0.003,0.042),GRILL,Vector3.UP*PI/4)
	mesh.block(n,at+Vector3.UP*0.036,Vector3(0.024,0.003,0.024),GOLD,Vector3.UP*PI/4)


static func _snare(mesh, n: Node3D, playing: bool) -> void:
	var at := Vector3.ZERO if playing else Vector3(-0.092,0.122,0)
	mesh.loft(n,at,[Vector4(-0.088,0.361,0.361,0),Vector4(0.088,0.361,0.361,0)],CHERRY,12)
	for side: int in [-1,1]:
		var end := at+Vector3.UP*(0.084*side)
		mesh.loft(n,end,[Vector4(-0.019,0.4,0.4,0),Vector4(0.019,0.4,0.4,0)],INK,12)
		mesh.loft(n,end,[Vector4(-0.021,0.363,0.363,0),Vector4(0.021,0.363,0.363,0)],CREAM,12)
		mesh.loft(n,end,[Vector4(-0.005,0.404,0.404,0),Vector4(0.005,0.404,0.404,0)],GOLD,12)
		if playing:
			var stick := _joint(n,"StickL" if side<0 else "StickR")
			mesh.loft(stick,Vector3.ZERO,[Vector4(-0.065,0.023,0.023,0), Vector4(0.17,0.023,0.023,0),
				Vector4(0.27,0.012,0.012,0)],SPRUCE,8,Vector3.LEFT*PI/2)
			mesh.bulb(stick,Vector3.FORWARD*0.271,Vector3(0.022,0.022,0.028),CREAM)
	# Rope tensioning wraps around the red shell, caught under brass tabs.
	for i in 12:
		var turn := Basis(Vector3.UP,i*TAU/12)
		var side := 1 if i%2 else -1
		mesh.block(n,at+turn*Vector3(0,0,-0.184),Vector3(0.014,0.19,0.015),CREAM,
			(turn*Basis(Vector3.BACK,side*0.59)).get_euler())
		mesh.block(n,at+turn*Vector3(-0.052,0.075*side,-0.196),Vector3(0.025,0.038,0.024),GOLD,
			Vector3.UP*(i+0.5)*TAU/12)


# Anchor the drum at the shoulders, leaving the performer both hands for sticks.
static func _sling(mesh, n: Node3D) -> void:
	for side: int in [-1,1]:
		var x := 0.152*side
		var loop := Vector3(x,0.091,0.135)
		var chest := Vector3(x,0.374,0.212)
		var shoulder := Vector3(x,0.451,0.379)
		for leg in [[loop,chest],[chest,shoulder]]:
			var a: Vector3 = leg[0]
			var b: Vector3 = leg[1]
			mesh.block(n,(a+b)*0.5,Vector3(0.047,a.distance_to(b)+0.018,0.021),ROSEWOOD,
				Quaternion(Vector3.UP,a.direction_to(b)).get_euler())
		mesh.block(n,loop,Vector3(0.064,0.049,0.038),GOLD)


static func _accordion(mesh, n: Node3D, playing: bool, view: bool) -> void:
	var at := Vector3.ZERO if playing else Vector3(-0.078 if view else -0.016,0.192,0)
	var face := 1.0 if view and not playing else -1.0
	var bellows := _joint(n,"Bellows") if playing else n
	mesh.block(bellows,at,Vector3(0.28,0.26,0.125),Color("742534"))
	for i in 10:
		var fold := at+Vector3((i-4.5)*0.028,0,0)
		mesh.block(bellows,fold,Vector3(0.014,0.304,0.16),EBONY)
		mesh.block(bellows,fold,Vector3(0.006,0.306,0.162),CHERRY)
	for side: int in [-1,1]:
		var panel := _joint(n,"Bass" if side<0 else "Keys") if playing else n
		var pos := at+Vector3.RIGHT*(side*0.21)
		if playing:
			panel.position = pos
			pos = Vector3.ZERO
		mesh.block(panel,pos,Vector3(0.14,0.33,0.17),CHERRY)
		for end in [-1,1]:
			mesh.block(panel,pos+Vector3.UP*end*0.158,Vector3(0.143,0.019,0.175),GOLD)
		mesh.block(panel,pos+Vector3.LEFT*side*0.059,Vector3(0.019,0.324,0.176),ROSEWOOD)
		if side<0:
			for i in 14:
				var button := Vector3((i%2-0.5)*0.034,(i-6.5)*0.019,0.089*face)
				mesh.bulb(panel,pos+button,Vector3(0.023,0.023,0.018),CREAM)
		else:
			mesh.block(panel,pos+Vector3(0,0,0.086*face),Vector3(0.108,0.291,0.01),INK)
			for i in 11:
				var key := pos+Vector3(0,(i-5)*0.026,0.094*face)
				mesh.block(panel,key,Vector3(0.103,0.024,0.014),CREAM)
				if i in [0,1,3,4,5,7,8]:
					mesh.block(panel,key+Vector3(-0.018,0.013,0.011*face),Vector3(0.068,0.014,0.014),EBONY)


static func _strings(mesh, n: Node3D, violin: bool, playing: bool, view: bool) -> void:
	var face := 1.0 if view and not playing else -1.0
	var depth := 0.037 if violin else 0.06
	var at := Vector3.ZERO if playing else Vector3(0,-0.213 if violin else -0.295,-face*depth*0.7)
	var height := 0.38 if violin else 0.63
	var width := 0.039 if violin else 0.064
	var nut := 0.034 if violin else 0.052
	var front := (depth+0.005)*face
	var board := (depth+0.01)*face
	var outline := [
		Vector2(-0.17,0.071),Vector2(-0.148,0.16),Vector2(-0.105,0.21),Vector2(-0.064,0.206),
		Vector2(-0.045,0.219),Vector2(-0.025,0.133),Vector2(0.022,0.132),Vector2(0.044,0.195),
		Vector2(0.058,0.177),Vector2(0.108,0.18),Vector2(0.15,0.133),Vector2(0.17,0.055)
	] if violin else [
		Vector2(-0.23,0.097),Vector2(-0.211,0.245),Vector2(-0.174,0.324),Vector2(-0.113,0.37),
		Vector2(-0.07,0.369),Vector2(0.0,0.291),Vector2(0.045,0.257),Vector2(0.124,0.305),
		Vector2(0.164,0.29),Vector2(0.214,0.2),Vector2(0.23,0.098)
	]
	# Dark sides under a bound spruce soundboard. The section rows keep the
	# soundboard flat through the narrow waist on both instruments.
	var ribs := []
	var top := []
	for row: Vector2 in outline:
		ribs.append(Vector4(row.x,row.y,2*depth,0))
		top.append(Vector4(row.x*0.974,row.y*0.962,0.009,depth*face))
	mesh.loft(n,at,ribs,ROSEWOOD,4)
	mesh.loft(n,at,top,Color("e6792c") if violin else SPRUCE,4)
	mesh.block(n,at+Vector3(0,height*0.6,depth*face*0.66),Vector3(width*0.93,height*0.87,0.046),ROSEWOOD)
	mesh.loft(n,at+Vector3.BACK*board,[Vector4(0.058,width,0.013,0),Vector4(height,nut,0.013,0)],EBONY,4)
	if violin:
		mesh.bulb(n,at+Vector3(0,0.424,0.016*face),Vector3(0.06,0.067,0.063),ROSEWOOD)
		mesh.block(n,at+Vector3(0,-0.028,front+face*0.012),Vector3(0.063,0.012,0.026),CREAM)
		mesh.loft(n,at+Vector3.BACK*(front+0.012*face),[
			Vector4(-0.168,0.019,0.016,0),Vector4(-0.092,0.039,0.02,0)],EBONY,4)
		mesh.bulb(n,at+Vector3(-0.046,-0.127,front),Vector3(0.078,0.057,0.029),EBONY)
		for side: int in [-1,1]:
			var hole := at+Vector3(side*0.049,-0.009,front)
			mesh.block(n,hole,Vector3(0.009,0.074,0.004),EBONY,Vector3.BACK*side*0.21)
			for tip in [-1,1]:
				mesh.bulb(n,hole+Vector3(-0.011*side*tip,0.034*tip,0),Vector3(0.019,0.018,0.006),EBONY)
	else:
		mesh.block(n,at+Vector3(0,0.689,0.028*face),Vector3(0.078,0.139,0.061),ROSEWOOD)
		mesh.block(n,at+Vector3(0,-0.105,board),Vector3(0.142,0.032,0.019),EBONY)
		mesh.block(n,at+Vector3(0,-0.105,board+0.011*face),Vector3(0.089,0.009,0.008),CREAM)
		# Inlaid rosette and frets.
		for i in 3:
			var diameter := 0.139-i*0.016
			mesh.loft(n,at+Vector3(0,0.052,front+face*i*0.002),[
				Vector4(-0.002,diameter,diameter,0),Vector4(0.002,diameter,diameter,0)],
				[ROSEWOOD,CREAM,EBONY][i],16,Vector3.RIGHT*PI/2)
		for i in 14:
			var y := height-0.056*i+0.00145*i*i
			mesh.block(n,at+Vector3(0,y,board+0.007*face),Vector3(0.054,0.004,0.003),STEEL)
	# Brass tuning pins with contrasting keys.
	for i in (4 if violin else 6):
		var sign_x := 1 if i%2 else -1
		var pin := at+Vector3((0.031 if violin else 0.049)*sign_x,
			height+(i*0.012 if violin else 0.019+floorf(i*0.5)*0.039),face*0.028)
		mesh.block(n,pin,Vector3(0.046,0.011,0.011),GOLD)
		mesh.bulb(n,pin+Vector3.RIGHT*sign_x*0.021,Vector3(0.021,0.025,0.022),EBONY if violin else CREAM)
	var count := 4 if violin else 6
	for i in count:
		var x := (i-(count-1)*0.5)*0.008
		var mid := (height-0.103)*0.5
		mesh.block(n,at+Vector3(x,mid,board+0.012*face),Vector3(0.0025,height+0.103,0.0025),CREAM)
