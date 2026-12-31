extends Node3D
## Client presentation only. Cart steering and collisions are resolved by the
## host. A change of rider animates the sheets, never the remote inventory.
const Gear = preload("res://gear.gd")
const CREAM := Color("fff0cd")
const LINEN := Color("f6fcfb")
const BLUE := Color("4a90bc")
const RED := Color("de5640")
const IRON := Color("384856")
const NICKEL := Color("869a9b")
const OAK := Color("ac633e")
const INK := Color("282831")
var body := Node3D.new()
var sheets := Node3D.new()
var casters:Array[Node3D] = []
var clothes:Array[Node3D] = []
var initialized := false
var _falling := []

func build(index:int):
	var gear := Gear.new()
	var trim := RED if index else BLUE
	add_child(body)
	body.add_child(sheets)
	for side in [-1,1]:
		for end in [-1,1]:
			var pivot := Vector3(side*0.45,0.155,end*0.52)
			var wheel := Node3D.new()
			wheel.position = pivot
			add_child(wheel)
			casters.append(wheel)
			var axle := Vector3.BACK*PI/2
			gear.loft(wheel,Vector3.ZERO,[Vector4(-0.056,0.31,0.31,0),Vector4(0.056,0.31,0.31,0)],INK,10,axle)
			gear.loft(wheel,Vector3.ZERO,[Vector4(-0.062,0.217,0.217,0),Vector4(0.062,0.217,0.217,0)],NICKEL,10,axle)
			for spoke in 3:
				gear.block(wheel,Vector3.ZERO,Vector3(0.13,0.025,0.205),IRON,Vector3.RIGHT*spoke*PI/3)
			gear.bulb(wheel,Vector3.ZERO,Vector3(0.19,0.082,0.082),trim)
			gear.block(body,pivot+Vector3(-side*0.08,0.09,0),Vector3(0.046,0.21,0.12),IRON)
			gear.block(body,Vector3(side*0.50,0.72,end*0.63),Vector3(0.057,0.89,0.057),IRON)
			gear.block(body,Vector3(side*0.497,1.06,end*0.616),Vector3(0.08,0.154,0.1),NICKEL)
		# Deep canvas sling with a painted stripe, rivets and a folded sheet.
		for h in [0.41,0.95]:
			gear.block(body,Vector3(side*0.50,h,0),Vector3(0.024,0.079,1.27),trim)
			gear.block(body,Vector3(0,h,side*0.626),Vector3(1.027,0.079,0.023),trim)
		for z in [-0.58,0.58]:
			gear.bulb(body,Vector3(side*0.515,1.063,z),Vector3.ONE*0.058,CREAM)
		gear.block(body,Vector3(side*0.46,0.94,0.69),Vector3(0.052,0.40,0.052),IRON,Vector3.RIGHT*0.37)
	gear.block(body,Vector3(0,0.32,0),Vector3(1.077,0.115,1.33),OAK)
	gear.block(body,Vector3(0,0.74,0),Vector3(0.996,0.734,1.24),CREAM)
	gear.block(body,Vector3(0,1.1,0),Vector3(1.09,0.086,1.345),IRON)
	gear.block(body,Vector3(0,1.125,0.756),Vector3(0.99,0.078,0.079),OAK)
	gear.block(body,Vector3(0,1.145,0),Vector3(1.02,0.062,1.28),LINEN)
	for i in 7:
		var offset := Vector3(0.214*sin(2.4*i),1.146+(i%3)*0.023,0.36*cos(1.51*i))
		gear.bulb(sheets,offset,Vector3(0.56,0.244,0.514),[LINEN,Color("c2dfe9"),CREAM][i%3],Vector3(0,i,0.12*sin(i)))
	for side in [-1,1]:
		gear.block(sheets,Vector3(side*0.535,0.965,0.22),Vector3(0.052,0.47,0.50),LINEN,Vector3(0.13,0,0.025*side))
		for h in [0.79,0.849]:
			gear.block(sheets,Vector3(side*0.565,h,0.20),Vector3(0.013,0.028,0.493),trim,Vector3.RIGHT*0.13)
		# A sock with a contrasting toe draped over the front rim.
		gear.block(sheets,Vector3(0.16*side,1.058,-0.683),Vector3(0.14,0.27,0.045),LINEN,Vector3.BACK*side*0.09)
		gear.block(sheets,Vector3(0.194*side,0.92,-0.69),Vector3(0.222,0.126,0.061),LINEN)
		gear.block(sheets,Vector3(0.28*side,0.92,-0.696),Vector3(0.079,0.129,0.075),trim)
	for i in 7:
		var wash := Node3D.new()
		add_child(wash)
		clothes.append(wash)
		wash.hide()
		if i%2==0:
			gear.block(wash,Vector3.ZERO,Vector3(0.30,0.21,0.076),LINEN)
			gear.block(wash,Vector3.UP*0.084,Vector3(0.31,0.042,0.084),trim)
			for side in [-1,1]:
				gear.block(wash,Vector3(side*0.092,-0.116,0),Vector3(0.132,0.091,0.071),LINEN)
		else:
			gear.block(wash,Vector3.ZERO,Vector3(0.126,0.32,0.081),CREAM)
			gear.block(wash,Vector3(0.066,-0.16,0),Vector3(0.231,0.118,0.087),trim)
	gear.finish()

func display(c:Dictionary,game,dt:float):
	var ease := 1.0 if not initialized or game.link.host else 1.0-exp(-dt*24.0)
	initialized = true
	position = position.lerp(c.pos,ease)
	rotation.y = lerp_angle(rotation.y,c.yaw,ease)
	var energy := clampf(absf(c.speed)/12.0,0,1)
	for wheel in casters:
		wheel.rotation.x = lerp_angle(wheel.rotation.x,c.spin,ease)
	var rock := sin(c.spin*2.0)*energy
	body.rotation.z = -0.11*c.lean+rock*0.007
	body.position.y = absf(rock)*0.019
	sheets.position.y = (0.094 if c.rider else 0.0)+rock*0.037
	var age:float = c.get("burst",{}).get("age",1.2)
	var thump := exp(-5.0*age)*sin(17.0*age) if age<1.15 else 0.0
	body.rotation.x = -0.36*thump
	for i in clothes.size():
		var piece := clothes[i]
		piece.visible = age<1.08
		if piece.visible:
			var t := age/1.08
			var dir := Vector3.FORWARD.rotated(Vector3.UP,i*2.4)
			piece.position = dir*t*(1.22+0.39*(i%4))+Vector3.UP*((1.16+9*t)*(1.0-t))
			piece.rotation = Vector3(t*10+i,i*4,t*(8-i))
			piece.scale = Vector3.ONE*(1.0-smoothstep(0.81,1.0,t))
	if c.has("burst"):
		_falling = c.burst.drops
		_spill(c.burst,game)
	elif not _falling.is_empty():
		# A slow render frame or a lost snapshot can skip the end of a spill.
		_spill({"drops":_falling,"age":1.15},game)
		_falling = []

func _spill(burst:Dictionary,game):
	for i in burst.drops.size():
		var key:int = burst.drops[i]
		var prop = game.inventory.drop_model(key)
		if not is_instance_valid(prop) or not game.inventory.drops.has(key):
			continue
		var landing:Dictionary = game.inventory.drops[key]
		var t := clampf(burst.age/(0.54+i*0.054),0,1)
		prop.position = (position+Vector3.UP).lerp(landing.pos,t)+Vector3.UP*(1.1+0.22*(i%3))*4*t*(1-t)
		prop.rotation = Vector3(TAU*t,landing.yaw,0) if t<1.0 else Vector3(0,landing.yaw,0)

func pose(game,p,seat:Dictionary):
	match seat.role:
		"rider":
			if p.local:
				game.hands.hide()
				game.cam.position = position+Vector3.UP*1.63
				game.cam.rotation.z += body.rotation.z
			else:
				p.model.hide()
				p.tag.hide()
		"pusher":
			if p.local:
				# Keep a hand on the rail. An item held in the other hand
				# remains visible both to players and to the perception system.
				for i in 2:
					if p.state.hands[i]=="":
						var hand = game.hands.get_node("Left" if i==0 else "Root")
						hand.position = game.cam.to_local(body.to_global(Vector3((2*i-1)*0.265,1.144,0.756)))
						hand.scale /= game.hands.VIEW_SCALE
			else:
				p.model.rotation.y = rotation.y
				p.model._emoting = true
				var torso:Node3D = p.model.get_node("Root")
				for i in 2:
					if p.state.hands[i]=="":
						var side := 2*i-1
						var grip := torso.to_local(body.to_global(Vector3(side*0.265,1.126,0.756)))
						p.model._reach(i,grip,Vector3(side,-1,0.2))
		"toss":
			if p.local:
				game.cam.rotation.z += sin(PI*seat.progress)*0.16
			else:
				# The legs and shirt have separate pivots at waist height.
				# Spin all three together, then let normal gait take over.
				for joint in ["Root","Hip0","Hip1"]:
					p.model.get_node(joint).rotation.x += TAU*seat.progress
