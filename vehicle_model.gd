extends Node3D
## Local presentation only. Wheels roll by distance, riders use the same
## skeletons and uniforms as the walking characters.
const Gear = preload("res://gear.gd")
const Actor = preload("res://actor.gd")
const Visit = preload("res://visit.gd")
const TIRE := Color("302e36")
const RIM := Color("60635c")
const METAL := Color("a7b4ab")
const OLIVE := Color("707b53")
const TRIM := Color("9a9d63")
const STEEL := Color("3e565e")
const LEATHER := Color("763f2b")
const SEAT := Color("514035")
const LIGHT := Color("fff1ad")
const TAIL := Color("ff593f")
const BRASS := Color("d7a454")
const AXLE := Vector3(0,0,PI/2)
const FACE := Vector3(PI/2,0,0)
var _mesh := Gear.new()
var _chassis := Node3D.new()
var _bags := Node3D.new()
var _board := Node3D.new()
var _wheels:Array[Node3D] = []
var _driver
var _seated := []
var _bike := false
var _phase := 0.0
var _motor := AudioStreamPlayer3D.new()
static var _rumble:AudioStreamWAV

static func _engine() -> AudioStreamWAV:
	# A seamless half-second loop. Uneven exhaust pulses give the lighter
	# bike a sputter at idle without needing a second stream.
	if _rumble:
		return _rumble
	var pcm := PackedByteArray()
	pcm.resize(22050)
	for i in 11025:
		var t := TAU*i/11025.0
		var pulse := pow(0.5+0.5*cos(12*t+0.18*sin(6*t)),4.0)
		var sound := (0.24+0.76*pulse)*(sin(27*t)+0.62*sin(53*t)+0.19*sin(81*t))
		pcm.encode_s16(2*i,int(14400*sound))
	_rumble = AudioStreamWAV.new()
	_rumble.format = AudioStreamWAV.FORMAT_16_BITS
	_rumble.mix_rate = 22050
	_rumble.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_rumble.loop_end = 11025
	_rumble.data = pcm
	return _rumble

func _box(at:Vector3,size:Vector3,tint:Color,angle:=0.0):
	_mesh.block(_chassis,at,size,tint,Vector3.RIGHT*angle)

func _disc(parent:Node3D,at:Vector3,r:float,w:float,tint:Color,angle:=AXLE):
	_mesh.loft(parent,at,[Vector4(-w/2,r*2,r*2,0),Vector4(w/2,r*2,r*2,0)],tint,12,angle)

func _wheel(at:Vector3):
	var axle := Node3D.new()
	axle.position = at
	_chassis.add_child(axle)
	_wheels.append(axle)
	var r := 0.33 if _bike else 0.39
	var w := 0.15 if _bike else 0.24
	_disc(axle,Vector3.ZERO,r,w,TIRE)
	_disc(axle,Vector3.ZERO,0.68*r,w+0.016,METAL)
	_disc(axle,Vector3.ZERO,0.58*r,w+0.025,RIM)
	for i in 4:
		_mesh.block(axle,Vector3.ZERO,Vector3(w+0.04,0.029,1.14*r),METAL if _bike else OLIVE,Vector3.RIGHT*i*PI/4)
	_disc(axle,Vector3.ZERO,0.22*r,w+0.071,STEEL if _bike else TRIM)

func _lamp(at:Vector3,r:float):
	_disc(_chassis,at,r,0.087,RIM,FACE)
	_disc(_chassis,at+Vector3.FORWARD*0.046,r*0.77,0.035,LIGHT,FACE)

func _jeep():
	_box(Vector3(0,0.48,0),Vector3(1.36,0.25,3.15),OLIVE)
	_box(Vector3(0,0.77,-1.03),Vector3(1.2,0.55,1.11),OLIVE)
	_box(Vector3(0,1.06,-1.04),Vector3(1.24,0.09,1.16),TRIM)
	_box(Vector3(0,0.89,1.13),Vector3(1.54,0.61,0.91),OLIVE)
	_box(Vector3(0,1.2,1.13),Vector3(1.58,0.055,0.92),TRIM)
	# Split windscreen and low dashboard.
	_box(Vector3(0,0.87,-0.41),Vector3(1.54,0.58,0.15),OLIVE)
	for x in [-0.74,0.0,0.74]:
		_box(Vector3(x,1.56,-0.328),Vector3(0.046,0.936,0.057),RIM,0.16)
	_box(Vector3(0,2.021,-0.258),Vector3(1.54,0.054,0.065),OLIVE)
	for side in [-1,1]:
		for end in [-1,1]:
			_wheel(Vector3(side*0.767,0.39,end*1.04))
			_box(Vector3(side*0.75,0.83,end*1.04),Vector3(0.342,0.081,0.94),OLIVE)
		_box(Vector3(side*0.774,0.49,0),Vector3(0.23,0.064,1.12),RIM)
		_box(Vector3(side*0.394,0.711,0.18),Vector3(0.62,0.21,0.59),SEAT)
		_box(Vector3(side*0.394,0.951,0.492),Vector3(0.62,0.56,0.16),SEAT,0.12)
		_lamp(Vector3(0.47*side,0.826,-1.6),0.12)
		_box(Vector3(0.637*side,0.88,1.601),Vector3(0.143,0.101,0.058),TAIL)
		_box(Vector3(0,0.413,1.656*side),Vector3(1.84,0.172,0.165),RIM)
	for i in 7:
		_box(Vector3((i-3)*0.098,0.816,-1.59),Vector3(0.052,0.384,0.031),TIRE)
	_disc(_chassis,Vector3(-0.17,1.04,1.66),0.372,0.212,TIRE,FACE)
	_disc(_chassis,Vector3(-0.17,1.04,1.778),0.223,0.062,OLIVE,FACE)
	_disc(_chassis,Vector3(-0.17,1.04,1.82),0.083,0.065,RIM,FACE)
	# Steering wheel with open rim.
	for i in 12:
		var angle := i*TAU/12
		var offset := Vector3.RIGHT.rotated(Vector3.BACK,angle)*0.207
		_mesh.block(_chassis,Vector3(-0.39,1.15,-0.206)+offset,Vector3(0.031,0.114,0.043),TIRE,Vector3.BACK*angle)
	_box(Vector3(-0.39,1.15,-0.206),Vector3(0.413,0.04,0.04),RIM)

func _motorbike():
	_clipboard()
	for side in [-1,1]:
		_wheel(Vector3(0,0.33,0.733*side))
		_box(Vector3(0,0.692,0.731*side),Vector3(0.192,0.066,0.36),STEEL)
		_box(Vector3(0.115*side,0.666,-0.602),Vector3(0.044,0.835,0.046),METAL,0.38)
		_box(Vector3(0.146*side,0.463,0.416),Vector3(0.058,0.09,0.791),STEEL,0.32)
		_box(Vector3(0.236*side,0.305,0.395),Vector3(0.112,0.113,0.77),RIM,-0.12)
		_box(Vector3(0.323*side,1.126,-0.33),Vector3(0.204,0.071,0.063),TIRE)
		var pouch := Vector3(side*0.239,0.694,0.513)
		_mesh.block(_bags,pouch,Vector3(0.213,0.402,0.486),LEATHER)
		_mesh.block(_bags,pouch+Vector3.UP*0.131,Vector3(0.234,0.156,0.513),Color("b76938"))
		_mesh.block(_bags,pouch+Vector3.RIGHT*side*0.117,Vector3(0.022,0.126,0.096),BRASS)
	_disc(_chassis,Vector3(0,0.483,-0.08),0.205,0.386,RIM)
	_disc(_chassis,Vector3(0,0.483,-0.08),0.13,0.411,METAL)
	_box(Vector3(0,1.126,-0.33),Vector3(0.786,0.043,0.04),METAL)
	_box(Vector3(0,1.04,-0.4),Vector3(0.076,0.224,0.071),STEEL,0.61)
	_box(Vector3(0,0.66,0),Vector3(0.163,0.155,0.876),STEEL)
	_mesh.bulb(_chassis,Vector3(0,0.813,-0.202),Vector3(0.404,0.318,0.57),STEEL)
	_box(Vector3(0,0.942,-0.208),Vector3(0.079,0.064,0.31),BRASS)
	_mesh.bulb(_chassis,Vector3(0,0.808,0.255),Vector3(0.39,0.173,0.586),LEATHER)
	_box(Vector3(0,0.767,0.677),Vector3(0.385,0.056,0.37),RIM)
	_box(Vector3(0,0.748,0.882),Vector3(0.14,0.114,0.07),TAIL)
	_lamp(Vector3(0,0.941,-0.629),0.155)

func _clipboard():
	# The courier wedges the route sheet between the two saddlebags.
	_board.position = Vector3(0,1.029,0.687)
	_board.rotation = Vector3(-0.89,0,-0.09)
	_mesh.block(_board,Vector3.ZERO,Vector3(0.383,0.44,0.033),SEAT)
	_mesh.block(_board,Vector3(0,0,0.022),Vector3(0.343,0.397,0.018),Color("fff1ce"))
	_mesh.block(_board,Vector3(0,0.194,0.04),Vector3(0.149,0.074,0.026),METAL)
	_mesh.block(_board,Vector3(0,0.205,0.06),Vector3(0.091,0.029,0.022),RIM)
	_mesh.block(_board,Vector3(0,0.117,0.033),Vector3(0.289,0.032,0.007),STEEL)
	for i in 6:
		var y := 0.069-0.042*i
		_mesh.block(_board,Vector3(-0.12,y,0.033),Vector3(0.025,0.023,0.007),TAIL)
		_mesh.block(_board,Vector3(-0.019,y,0.033),Vector3(0.135,0.009,0.007),RIM)
		_mesh.block(_board,Vector3(0.112,y,0.033),Vector3(0.051,0.009,0.007),RIM)

func build(c:Dictionary):
	_bike = c.kind=="bike"
	position = c.pos
	rotation.y = c.yaw
	add_child(_chassis)
	_chassis.add_child(_bags)
	_chassis.add_child(_board)
	if _bike:
		_motorbike()
	else:
		_jeep()
	_mesh.finish()
	add_child(_motor)
	_motor.stream = _engine()
	_motor.max_distance = 29.0
	_motor.unit_size = 5.0
	_motor.volume_db = -14.0

func _seat(c:Dictionary,p):
	var look := [c.driver,c.pilot,p and p.state.get("uniform",false),p and p.state.get("mustache",false)]
	if _seated==look:
		return
	_seated = look
	if _driver:
		_driver.free()
		_driver = null
	if not p and c.driver=="":
		return
	if c.driver=="general":
		_driver = Visit.Officer.new()
		_driver.is_general = true
		_driver.build("guard",0)
		_driver._grip.hide()
	else:
		_driver = Actor.new()
		_driver.build("pow" if p else "guard",c.pilot,look[2],look[3])
	_chassis.add_child(_driver)
	_driver.position = Vector3(0,0.308,0.115) if _bike else Vector3(-0.39,0.229,0.195)

func display(c:Dictionary,p,dt:float):
	var ease := 1.0-exp(-dt*26)
	position = position.lerp(c.pos,ease)
	rotation.y = lerp_angle(rotation.y,c.yaw,ease)
	var energy := clampf(absf(c.speed)/16.0,0,1)
	if c.pilot or c.driver!="":
		if not _motor.playing:
			_motor.play()
		_motor.pitch_scale = (1.62 if _bike else 1.0)+energy*1.18
	elif _motor.playing:
		_motor.stop()
	_phase = fposmod(_phase-c.speed*dt/(0.33 if _bike else 0.39),TAU)
	_chassis.rotation.z = -0.26*energy*c.steer if _bike else 0.02*energy*c.steer
	_chassis.position.y = 0.011*energy*sin(2*_phase)
	for wheel in _wheels:
		wheel.rotation = Vector3(_phase,-c.steer*0.36 if wheel.position.z<0 else 0,0)
	_bags.visible = c.cargo
	_board.visible = _bike and c.driver=="courier"
	_seat(c,p)
	if _driver:
		_driver.animate(dt,0,false,0,false,"")
		_driver._body.rotation.x = -0.17 if _bike else 0.0
		_driver._head.rotation.y = -0.33*c.steer
		for i in 2:
			var side := 2*i-1
			_driver._legs[i].position.x = side*(0.222 if _bike else 0.137)
			_driver._pose_leg(i,0.144 if _bike else 0.31,0.16 if _bike else 0.28,0)
			var grip := Vector3(side*0.316,0.235,-0.394) if _bike else Vector3(side*0.209,0.29,-0.4)
			_driver._reach(i,grip,Vector3(side,-1,0.12))
