extends Node3D
## Local presentation of a replicated actor. Origin at the feet, facing -Z.
## Each wrist has an independent prop and animation. Only changed props rebuild.

const Gear = preload("res://gear.gd")
const ActorDetail = preload("res://actor_detail.gd")
const InstrumentPose = preload("res://instrument_pose.gd")
## Compress the view model around the optical center to fit within the player capsule.
const VIEW_SCALE := 0.4
const THIGH := 0.315
const CALF := 0.22
const ANKLE_HEIGHT := 0.125
const INK := Color("241922")
const BOOT := Color("40363b")
const GOLD := Color("e7ad52")
const ECRU := Color("fff1d3")
const LIP := Color("ec6960")
const SKINS := ["f0a369","b36b47","e59760","8d513c","f4b87d","df8e58"]
const HAIR := ["693e29","382424","a04126","291e21","c18838","51342b"]
const JACKETS := ["417ac0","498d88","5776ac","4882a2","568cb1","3c699d"]

var _kind := ""
var _variant := 0
var uniform := false
var mustache := false
var _skin: Color
var _hair: Color
var _shirt: Color
var _mesh: Gear
var _detail: ActorDetail
var _body: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _boots: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _palms: Array[Node3D] = []
var _ears: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _eye_whites: Array[Node3D] = []
var _mouth: Node3D
var _whistle: Node3D
var _cheeks: Node3D
var _tongue: Node3D
var _tail: Node3D
var _grip: Node3D
var _left_grip: Node3D
var _items: Array[String] = ["", ""]
var _clock := 0.0
var _stride := 0.0
var _pace := 0.0
var _alarm := 0.0
var _shock_time := 0.0
var _swing: Array[float] = [0.0, 0.0]
var _swing_phase: Array[float] = [0.0, 0.0]
var _fade_paint: StandardMaterial3D
var _fade_amount := 0.0
var _offhand: Node3D
var _emoting := false
var _instrument: InstrumentPose

func build(kind: String, variant: int, wearing:=false, whiskers:=false) -> void:
	uniform = wearing
	mustache = whiskers
	_kind = kind
	_variant = posmod(variant, SKINS.size())
	_skin = Color(SKINS[_variant])
	_hair = Color(HAIR[_variant])
	_shirt = Color("696c64") if uniform else Color(JACKETS[_variant])
	_clock = _variant * 1.18
	# Special costumes built by subclasses have their own animation channels.
	if kind in ["guard","pow","dog"] and get_script().get_base_script() == null:
		_detail = ActorDetail.new(self,kind)
		_mesh = _detail
	else:
		_mesh = Gear.new(kind == "hands")
	_body = _pivot(self, "Root", Vector3.ZERO)
	match kind:
		"dog":
			_dog()
		"hands":
			_view_model()
		_:
			if kind == "guard":
				_skin = Color("ee9d63")
				_hair = Color("4a2d23")
				_shirt = Color("696c64")
			elif kind == "civilian":
				_shirt = Color("9e5836")
			_person()
	_mesh.finish()
	if _detail:
		_mesh = Gear.new()
	if kind == "hands":
		# Share the right arm's mesh, while giving each wrist its own motion.
		_offhand = _pivot(self, "Left", Vector3.ZERO)
		_offhand.add_child(_body.get_node("Facets").duplicate())
		_left_grip = _pivot(_offhand,"Prop",Vector3.ZERO)
	animate(0.0, 0.0, false, 0.0, false, "")

func _pivot(parent: Node3D, title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	parent.add_child(node)
	node.position = at
	return node

func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, tilt := Vector3.ZERO) -> void:
	_mesh.block(parent, at, size, color, tilt)

func _person() -> void:
	var guard := _kind == "guard" or uniform
	var pants := _shirt.darkened(0.15) if guard else Color("34445b")
	var buckle := Color("c0b49a") if guard else GOLD
	_body.position.y = 0.66
	_mesh.loft(_body, Vector3.ZERO, [
		Vector4(-0.065,0.53,0.38,0), Vector4(0.13,0.49,0.36,0),
		Vector4(0.455,0.56,0.35,0), Vector4(0.55,0.45,0.30,0)], _shirt)
	_mesh.loft(_body, Vector3.ZERO, [Vector4(0.041,0.535,0.382,0),Vector4(0.123,0.518,0.374,0)], BOOT)
	_box(_body, Vector3(0,0.08,-0.19), Vector3(0.108,0.081,0.022), buckle)
	_box(_body, Vector3(0,0.54,0), Vector3(0.21,0.235,0.21), _skin)
	for i in 2:
		var sign_x := 2*i-1
		_box(_body, Vector3(0.101*sign_x,0.485,-0.166), Vector3(0.133,0.085,0.042), _shirt.lightened(0.17), Vector3(0,0,-0.57*sign_x))
		if guard:
			_box(_body, Vector3(0.13*sign_x,0.338,-0.166), Vector3(0.136,0.078,0.038), _shirt.lightened(0.119))
		else:
			_box(_body,Vector3(sign_x*0.136,0.31,0.151),Vector3(0.058,0.399,0.043),Color("7b5134"), Vector3(0,0,-0.16*sign_x))
		var leg := _pivot(self, "Hip%d" % i, Vector3(0.137*sign_x,0,0))
		_legs.append(leg)
		_mesh.loft(leg, Vector3.ZERO, [Vector4(-0.349,0.196,0.217,-0.015),Vector4(-0.219,0.245,0.262,0), Vector4(0.001,0.213,0.224,0)], pants,8)
		var knee := _pivot(leg,"Knee",Vector3(0,-THIGH,0))
		_knees.append(knee)
		_mesh.loft(knee,Vector3.ZERO,[Vector4(-CALF,0.171,0.193,0),Vector4(0.005,0.167,0.179,0)],BOOT)
		var boot := _pivot(knee,"Boot",Vector3(0,-CALF,0))
		_boots.append(boot)
		_mesh.loft(boot,Vector3.ZERO,[Vector4(-ANKLE_HEIGHT,0.211,0.35,-0.055),Vector4(-0.019,0.21,0.324,-0.048),Vector4(0.056,0.171,0.193,0)],BOOT)
		_mesh.loft(boot,Vector3(0,-0.109,-0.055),[Vector4(-0.017,0.217,0.354,0),Vector4(0.017,0.217,0.354,0)],INK)
		var arm := _pivot(_body, "Arm%d" % i, Vector3(0.302*sign_x,0.417,0))
		_arms.append(arm)
		_mesh.loft(arm,Vector3.ZERO,[Vector4(-0.22,0.175,0.205,0),Vector4(0.038,0.19,0.212,0),Vector4(0.094,0.085,0.106,0)],_shirt)
		_mesh.loft(arm,Vector3.ZERO,[Vector4(-0.229,0.198,0.23,0),Vector4(-0.158,0.198,0.23,0)],_shirt.lightened(0.13))
		var elbow := _pivot(arm,"Elbow",Vector3(0,-0.226,0))
		_elbows.append(elbow)
		_mesh.loft(elbow,Vector3.ZERO,[Vector4(-0.24,0.126,0.141,0),Vector4(0.034,0.154,0.162,0)],_shirt if guard else _skin)
		var palm := _pivot(elbow,"Palm",Vector3(0,-0.259,0))
		_palms.append(palm)
		_hand(palm, sign_x, guard)
	_left_grip = _pivot(_palms[0],"Prop",Vector3(0,0,-0.078))
	_grip = _pivot(_palms[1],"Prop",Vector3(0,0,-0.078))
	_face()

func _hand(palm: Node3D, side: int, spread: bool) -> void:
	_mesh.bulb(palm,Vector3.ZERO,Vector3(0.171,0.168,0.13),_skin)
	for i in 3:
		var length := 0.108 if i == 1 else 0.087
		if spread:
			_mesh.bulb(palm,Vector3((i-1)*0.066,-0.096,0),Vector3(0.053,length+0.025,0.055),_skin,Vector3(0,0,(i-1)*0.34))
		else:
			_mesh.bulb(palm,Vector3((i-1)*0.047,-0.031,-0.052),Vector3(0.057,0.117,0.089),_skin.lightened(0.055),Vector3(-0.11,0,0))
	_mesh.bulb(palm,Vector3(-0.074*side,-0.006,-0.048),Vector3(0.063,0.115,0.079),_skin,Vector3(0.29,0,-0.52*side))

func _face() -> void:
	var guard := _kind == "guard"
	_head = _pivot(_body,"Head",Vector3(0,0.875,-0.014))
	_mesh.loft(_head, Vector3.ZERO, [
		Vector4(-0.285,0.272,0.335,-0.044),Vector4(-0.218,0.423,0.453,-0.016),
		Vector4(-0.097,0.501,0.494,-0.004),Vector4(0.107,0.488,0.496,0),
		Vector4(0.215,0.437,0.441,0),Vector4(0.265,0.36,0.375,0)], _skin, 12)
	_mesh.bulb(_head, Vector3(0,0.109,0.116),Vector3(0.47,0.38,0.34),_hair)
	_mesh.loft(_head,Vector3.ZERO,[Vector4(0.156,0.485,0.49,0),Vector4(0.252,0.466,0.464,0),Vector4(0.295,0.368,0.37,0)],_hair,12)
	for i in 2:
		var sx := 2*i-1
		_mesh.bulb(_head, Vector3(0.247*sx,0.01,-0.038),Vector3(0.119,0.131,0.119),_skin,Vector3(0.24,0,0.18*sx))
		_mesh.bulb(_head, Vector3(0.215*sx,0.132,-0.044),Vector3(0.068,0.182,0.224),_hair,Vector3(0.16,0,0))
		var eye := _pivot(_head,"Eye%d" % i,Vector3(0.097*sx,0.058,-0.184))
		_eyes.append(eye)
		var white := _pivot(eye,"White",Vector3.ZERO)
		_eye_whites.append(white)
		white.hide()
		_mesh.bulb(white,Vector3.ZERO,Vector3(0.153,0.171,0.135),ECRU)
		_mesh.bulb(eye,Vector3(0,0,-0.061), Vector3(0.048,0.079,0.036),INK)
		if guard:
			_mesh.loft(_head, Vector3(0.079*sx,-0.078,-0.252),[
				Vector4(-0.04,0.174,0.079,0),Vector4(0.041,0.129,0.089,0)],_hair,8,Vector3(0,0,-0.303*sx))
	_mesh.bulb(_head,Vector3(0,-0.008,-0.263),Vector3(0.135,0.119,0.137),_skin.darkened(0.078))
	_mouth = _pivot(_head,"Mouth",Vector3(0,-0.159 if guard else -0.131,-0.248))
	if guard:
		_mesh.bulb(_mouth,Vector3.ZERO,Vector3(0.142,0.158,0.041),INK)
		_mesh.bulb(_mouth,Vector3(0,-0.049,-0.016),Vector3(0.086,0.045,0.014),LIP)
		_guard_whistle()
	else:
		_box(_mouth,Vector3.ZERO,Vector3(0.091,0.017,0.018),INK)
		for side in [-1,1]:
			_box(_mouth,Vector3(side*0.056,0.014,0.002),Vector3(0.049,0.017,0.016),INK,Vector3(0,0,side*0.662))
	if mustache:
		preload("res://props_kit.gd").moustache(_mesh,_head,Vector3(0,-.079,-.275))
	if guard or uniform:
		var cap := _pivot(_head,"Cap",Vector3(0,0.24,0))
		cap.rotation.z = 0.082
		_mesh.loft(cap,Vector3.ZERO,[Vector4(-0.038,0.527,0.545,0),Vector4(0.062,0.553,0.576,0)], BOOT)
		_mesh.loft(cap,Vector3.ZERO,[Vector4(0.015,0.511,0.537,0),Vector4(0.119,0.678,0.657,-0.055),Vector4(0.196,0.486,0.466,-0.056)], _shirt,8,Vector3(0.19,0,0))
		_mesh.loft(cap, Vector3(0,-0.041,-0.232),[Vector4(-0.018,0.47,0.292,0),Vector4(0.017,0.48,0.301,0)], INK,8,Vector3(-0.16,0,0))
		_box(cap,Vector3(0,0.008,-0.283),Vector3(0.048,0.048,0.019),GOLD,Vector3(0,0,PI/4))
	else:
		if _kind == "civilian":
			_mesh.loft(_head,Vector3.ZERO,[Vector4(0.195,0.738,0.703,0),Vector4(0.223,0.743,0.702,0)],GOLD)
			_mesh.loft(_head,Vector3.ZERO,[Vector4(0.215,0.524,0.534,0),Vector4(0.366,0.447,0.462,0)],GOLD)
			_mesh.loft(_head,Vector3.ZERO,[Vector4(0.22,0.536,0.548,0),Vector4(0.262,0.512,0.526,0)],BOOT)
		else:
			_mesh.bulb(_head,Vector3(0.057,0.239,-0.146),Vector3(0.393,0.193,0.256),_hair,Vector3(0.15,-0.25,0.103))
			_mesh.bulb(_head,Vector3(-0.114,0.217,-0.148),Vector3(0.224,0.15,0.213),_hair.lightened(0.055),Vector3(0.33,-0.043,-0.179))

func _guard_whistle() -> void:
	# Keep the mouthpiece fixed even when the guard's jaw drops in surprise.
	_whistle = _pivot(_head,"Whistle",_mouth.position)
	_whistle.visible = false
	_box(_whistle,Vector3(0,0,-0.067),Vector3(0.087,0.058,0.145),GOLD)
	_mesh.loft(_whistle,Vector3(0,-0.03,-0.153),[
		Vector4(-0.063,0.117,0.117,0),Vector4(-0.051,0.143,0.143,0),
		Vector4(0.051,0.143,0.143,0),Vector4(0.063,0.117,0.117,0)],GOLD,10,Vector3(0,0,PI/2))
	_box(_whistle,Vector3(0,0.04,-0.154),Vector3(0.065,0.006,0.032),INK)
	_cheeks = _pivot(_whistle,"Cheeks",Vector3(0,0.025,0.063))
	for side in [-1,1]:
		_mesh.bulb(_cheeks,Vector3(side*0.166,0,0),Vector3(0.18,0.175,0.16),_skin)

func _dog() -> void:
	const COAT := Color("b96329")
	const PATCH := Color("693626")
	const TAN := Color("edaa5c")
	_mesh.bulb(_body, Vector3.ZERO, Vector3(0.405,0.424,0.681), COAT)
	_mesh.bulb(_body, Vector3(0,0.11,0.03), Vector3(0.339,0.278,0.494), PATCH)
	_mesh.bulb(_body, Vector3(0,0.025,-0.193), Vector3(0.332,0.402,0.293), TAN)
	_head = _pivot(_body, "Head", Vector3(0,0.27,-0.334))
	_mesh.bulb(_head, Vector3.ZERO, Vector3(0.463,0.45,0.454), COAT)
	_mesh.bulb(_head, Vector3(0,-0.074,-0.172), Vector3(0.321,0.169,0.341), TAN)
	_mesh.bulb(_head, Vector3(0,-0.021,-0.301), Vector3(0.143,0.115,0.086), INK)
	_mesh.bulb(_head, Vector3(0.025,0.003,-0.342), Vector3(0.04,0.019,0.012), ECRU)
	_mesh.loft(_head,Vector3(0,-0.214,0.051),[Vector4(-0.035,0.324,0.361,0),Vector4(0.042,0.353,0.366,0)], Color("b93721"),8,Vector3(-0.51,0,0))
	_mesh.bulb(_head,Vector3(0,-0.279,-0.099),Vector3(0.077,0.086,0.041), GOLD)
	_tongue = _pivot(_head,"Tongue",Vector3(0,-0.14,-0.266))
	_mesh.bulb(_tongue,Vector3(0,-0.067,-0.036),Vector3(0.102,0.171,0.051),LIP,Vector3(0.61,0,0))
	for i in 2:
		var sx := 2*i-1
		var ear := _pivot(_head,"Ear%d" % i,Vector3(sx*0.138,0.149,0))
		_ears.append(ear)
		_mesh.loft(ear,Vector3.ZERO,[Vector4(-0.039,0.173,0.111,0),Vector4(0.168,0.027,0.021,-0.043)],PATCH,6)
		_mesh.loft(ear,Vector3.ZERO,[Vector4(0.006,0.092,0.043,-0.039),Vector4(0.124,0.018,0.013,-0.051)],Color("de8957"),6)
		var eye := _pivot(_head,"Eye%d" % i,Vector3(sx*0.09,0.043,-0.196))
		_eyes.append(eye)
		_mesh.bulb(eye,Vector3.ZERO,Vector3(0.076,0.098,0.061),INK)
		_mesh.bulb(eye,Vector3(0.012,0.016,-0.025),Vector3(0.018,0.023,0.012),ECRU)
		for j in 2:
			var leg := _pivot(_body,"Paw%d%d" % [i,j],Vector3(0.132*sx,-0.036,0.198*(2*j-1)))
			_legs.append(leg)
			_mesh.loft(leg,Vector3.ZERO,[Vector4(-0.278,0.091,0.109,0),Vector4(-0.068,0.159,0.182,0), Vector4(0.066,0.129,0.163,0)],COAT)
			_mesh.bulb(leg, Vector3(0,-0.27,-0.034), Vector3(0.137,0.111,0.182), TAN)
	_tail = _pivot(_body,"Tail", Vector3(0,0.038,0.286))
	_mesh.loft(_tail,Vector3.ZERO,[Vector4(0,0.084,0.08,0),Vector4(0.211,0.113,0.115,0.153),Vector4(0.353,0.032,0.041,0.17)],PATCH)
	_grip = _pivot(_head,"Treat",Vector3(0,-0.133,-0.275))
	_grip.rotation.z = PI/2
	_grip.scale = Vector3.ONE*1.2

func _view_model() -> void:
	## Small real dimensions keep the prop between the camera and walls.
	_mesh.bulb(_body,Vector3(0.093,-0.13,0.241),Vector3(0.184,0.19,0.649),_skin,Vector3(0.47,0.32,0))
	_mesh.bulb(_body,Vector3(0.144,-0.211,0.388),Vector3(0.256,0.256,0.272),_shirt,Vector3(0.47,0.32,0))
	_mesh.bulb(_body,Vector3(0.122,-0.179,0.336),Vector3(0.267,0.264,0.144),_shirt.lightened(0.15),Vector3(0.47,0.32,0))
	_mesh.bulb(_body,Vector3(0.042,0.002,0.005),Vector3(0.173,0.174,0.175),_skin)
	for i in 3:
		_mesh.bulb(_body,Vector3(-0.039,0.048*(i-1),-0.031),Vector3(0.119,0.063,0.104),_skin.lightened(0.035*i))
	_mesh.bulb(_body,Vector3(-0.029,0.027,0.048),Vector3(0.136,0.077,0.071),_skin,Vector3(0,0,-0.4))
	_grip = _pivot(_body,"Prop",Vector3.ZERO)

func _equip(slot: int, holding: String) -> void:
	if holding == _items[slot]:
		return
	_items[slot] = holding
	var grip := _grip if slot == 1 else _left_grip
	for part in grip.get_children():
		part.free()
	_mesh.equipment(grip, holding)
	_mesh.finish()
	if _fade_paint and _fade_amount > 0:
		for part in grip.get_children():
			part.material_override = _fade_paint
	if _tongue:
		_tongue.visible = holding != "bone"

func animate(dt: float, speed: float, shocked: bool, drunk: float, action: bool, holding: String) -> void:
	_animate(dt, speed, shocked, drunk, "", holding, 1 if action else -1)

func animate_hands(dt: float, speed: float, drunk: float, hands: Array, active_slot: int, emote: String) -> void:
	# Performance props temporarily cover inventory. Neither view mutates the slots.
	if emote != "":
		_animate(dt, speed, false, drunk, "", emote if emote in ["coffee", "paper"] else "", -1)
	else:
		_animate(dt, speed, false, drunk, hands[0], hands[1], active_slot)

func _hand_swing(slot: int, active: int, dt: float) -> float:
	if active != slot and _swing[slot] == 0:
		return 0.0
	if active == slot:
		if _swing[slot] <= 0:
			_swing_phase[slot] = 0
		_swing_phase[slot] += dt * 11.8
	_swing[slot] = move_toward(_swing[slot], 1.0 if active == slot else 0.0, dt * 8.0)
	return (0.42 - 0.58 * cos(_swing_phase[slot])) * _swing[slot]

func _view_hand(slot: int, swing: float, step: float, sway: float) -> void:
	var grip := _grip if slot == 1 else _left_grip
	var item := _items[slot]
	var y := -0.224 if item == "" else -0.179
	var at := Vector3(0.242+step*0.012-sway*0.02-swing*0.075,
		y+absf(step)*0.011+sin(_clock*2.6)*0.005-swing*0.012, -0.338-0.045*swing)
	# Pivot mostly at the wrist so the sleeve stays below the camera mid-strike.
	var tilt := Vector3(-0.33-swing*0.5, 0.18, 0.093+sway*0.33-step*0.083)
	var pose := Transform3D(Basis.from_euler(tilt).scaled(Vector3.ONE * 0.46 * VIEW_SCALE), at * VIEW_SCALE)
	if slot == 1:
		_body.transform = pose
	else:
		_offhand.transform = pose.scaled(Vector3(-1,1,1))
	var pitch := -0.43 if item in ["shovel", "pick", "plank"] else (0.40 if item=="gun" else 0.0)
	var turn := -0.28 if item=="demolition" else (-0.50 if item=="charge" else 0.0)
	grip.rotation = Vector3(pitch-swing*0.52, turn, -swing*0.27)

func _animate(dt: float, speed: float, shocked: bool, drunk: float, left: String, right: String, active: int) -> void:
	if _instrument and _instrument.visible:
		_instrument.hide()
		_left_grip.show()
		_grip.show()
	if _emoting:
		# Normal locomotion only drives the hinge axes of these joints.
		_emoting = false
		_body.position.z = 0.0
		for leg in _legs:
			leg.position.z = 0.0
		for joints in [_legs, _boots, _elbows, _palms]:
			for joint in joints:
				joint.rotation = Vector3.ZERO
	_equip(0, left)
	_equip(1, right)
	_clock += dt
	_pace = move_toward(_pace, clampf(speed / 3.9,0,1.2), dt*7.0)
	var travel := minf(6.5, speed)
	var cadence: float = 6.35 + 2.6 * pow(maxf(0.0,travel), 0.85)
	_stride += dt * cadence
	var left_swing := _hand_swing(0, active, dt)
	var right_swing := _hand_swing(1, active, dt)
	var swing := left_swing + right_swing
	var stride_cos := cos(_stride)
	var step := stride_cos*_pace
	var sway := sin(_clock*3.4)*drunk
	if _kind == "hands":
		_view_hand(0,left_swing,-step,-sway)
		_view_hand(1,right_swing,step,sway)
		return
	var reacting := _alarm > 0.0 or shocked
	_shock_time = _shock_time+dt if shocked else 0.0
	_alarm = move_toward(_alarm,1.0 if shocked else 0.0,dt*(11 if shocked else 4))
	if _detail and is_inside_tree():
		_detail.update(reacting)
	var pop := _alarm*(1.0+sin(27*_shock_time)*exp(-6*_shock_time)*0.53) if reacting else 0.0
	var blink := 1.0-clampf(1.0-absf(fmod(_clock,3.1)-1.56)*13.0,0.0,0.95)*(1.0-_alarm)
	if _kind == "dog":
		_body.position.y = 0.36+absf(step)*0.047
		_head.rotation = Vector3(0.083*sin(_clock*6.0)-0.15*_alarm,-0.1*step,0.243*sin(_clock*1.2)+_alarm*0.32)
		_tail.rotation.z = sin(_clock*(14 if right == "bone" else 8))*0.89
		_tongue.rotation.x = 0.17*sin(_clock*12.0)
		for i in 2:
			_ears[i].rotation.z = (1-2*i)*(0.443+0.185*step-_alarm*0.392)
			_eyes[i].scale = Vector3(1,blink,1)*(1.0+pop*0.36)
		for i in 4:
			_legs[i].rotation.x = (1 if i==0 or i==3 else -1)*step*0.84
		return
	_walk(travel, cadence, swing, stride_cos * stride_cos)
	_body.rotation = Vector3(_alarm*0.17-_pace*0.083-0.26*swing,0.083*step,0.038*step+0.21*sway)
	_head.rotation = Vector3(0.043*sin(_clock*2.15)+drunk*0.135,0.067*sin(_clock*1.92)-0.086*step,-sway*0.46-_alarm*0.087)
	_mouth.scale.y = 0.12+0.88*pop if _kind == "guard" else 1.0+0.48*drunk
	for i in 2:
		var sx := 2*i-1
		_eyes[i].scale = Vector3(1.0+0.45*pop,blink*(1.0+0.54*pop),1.0+1.01*pop)
		if reacting:
			_eye_whites[i].visible = pop > 0.08
			_eye_whites[i].scale = Vector3.ONE*minf(1,0.6+pop*0.5)
			_eyes[i].position = Vector3(sx*(0.097+0.024*pop),0.058,-0.184-0.136*pop)
		var carrying := _items[i]!=""
		var lift := 0.66 if carrying else 0.0
		var bend := 0.88 if carrying else 0.18
		var stroke := left_swing if i==0 else right_swing
		var reach := stroke if carrying else stroke-(swing-stroke)*0.47
		_arms[i].rotation = Vector3(lift+0.96*_alarm-step*sx*(0.16 if carrying else 0.67)*(1.0-_alarm)-reach*0.34,0,sx*(0.143+_alarm*0.659+drunk*0.29))
		_elbows[i].rotation.x = bend+1.16*_alarm+drunk*0.306-reach*0.42
		_palms[i].rotation = Vector3(0.75*_alarm,-sx*0.71*_alarm,0.0)
		if not carrying and _detail:
			continue
		var wrist := Basis.from_euler(Vector3(-1.57-0.48*stroke,0,-0.18))
		if i==0:
			_left_grip.basis = wrist.scaled(Vector3(-1,1,1))
		else:
			_grip.basis = wrist

func carry_palm(slot := 1) -> Node3D:
	return _palms[slot]

## Override both wrists after normal locomotion. The instrument is attached
## to the torso, so neither the bow nor a strum can drag it out of place.
func play_pose(item: String, beat: float) -> void:
	if item == "" or _kind not in ["pow", "hands"]:
		return
	var view := _kind == "hands"
	if not _instrument or _instrument.item != item:
		if _instrument:
			_instrument.free()
		_instrument = InstrumentPose.new()
		var mount := self if view else _body
		mount.add_child(_instrument)
		_instrument.build(_mesh, item, view)
		if _fade_amount > 0:
			for part in _instrument.find_children("Facets","MeshInstance3D",true,false):
				part.material_override = _fade_paint
	_instrument.show()
	_left_grip.hide()
	_grip.hide()
	if view:
		_instrument.play(beat, Vector3.ZERO)
		_instrument.transform = _instrument.transform.scaled(Vector3.ONE * VIEW_SCALE)
		for i in 2:
			var hand := _body if i else _offhand
			var side := 2*i-1
			hand.position = _instrument.transform * _instrument.wrists[i]
			hand.basis = Basis.from_euler(Vector3(-0.14,side * 0.34,0.08*side)).scaled_local(
				Vector3(side,1,1) * 0.46 * VIEW_SCALE)
	else:
		_emoting = true
		_body.rotation.z += sin(PI * beat) * 0.047
		_head.rotation = Vector3(-0.11 - cos(TAU * beat)*0.06,0.0,-0.052*sin(PI * beat))
		_instrument.play(beat, _head.transform * _mouth.position)
		for i in 2:
			_reach(i, _instrument.transform * _instrument.wrists[i], Vector3(2*i-1,-1,0.25))
			_palms[i].basis *= _instrument.palms[i]

## The normal shock animation supplies the popping eyes and dropped jaw.
## Reach relative to the head so both palms stay planted as it tips back.
func worried_pose(age: float, duration: float) -> void:
	_emoting = true
	_whistle.hide()
	var startle := sin(23.0 * age) * exp(-4.5 * age)
	var weight := smoothstep(0.02, 0.25, age) * smoothstep(0.0, 0.34, duration - age)
	_body.rotation.x += weight * (0.12 * startle + 0.027 * sin(age * 9.0))
	_head.rotation.x += weight * (0.15 + 0.058 * sin(age * 3.0))
	_head.rotation.z += weight * (0.05 * sin(age * 16.0) + 0.16 * startle)
	for i in 2:
		var side := 2*i-1
		var upper := _arms[i].basis
		var lower := _elbows[i].basis
		var wrist := _palms[i].basis
		var cheek := _head.transform * Vector3(side * 0.252, -0.104, -0.183)
		_reach(i, cheek, Vector3(side, -0.7, -0.45))
		_palms[i].basis *= _head.basis * Basis.from_euler(Vector3(PI - 0.22, -side * 0.81, 0.0))
		_arms[i].basis = upper.slerp(_arms[i].basis, weight)
		_elbows[i].basis = lower.slerp(_elbows[i].basis, weight)
		_palms[i].basis = wrist.slerp(_palms[i].basis, weight)

## Touch palms exactly on the shared beat and spread the fingers between hits.
func clap_pose(beat: float) -> void:
	if _kind != "guard":
		return
	_emoting = true
	var open := absf(sin(PI * beat))
	_body.rotation.z += sin(PI * beat) * 0.075
	_head.rotation.x += 0.05 - cos(TAU * beat) * 0.12
	_mouth.scale.y = 0.18 + 0.16 * open
	for i in 2:
		var side := 2*i-1
		var point := Vector3(side * (0.065 + 0.285 * open),0.435 - 0.072*open,-0.347)
		_reach(i, point, Vector3(side,-1,0.3))
		_palms[i].basis *= Basis.from_euler(Vector3(PI+0.30,-side * PI/2,0.0))

# Apply after animate(). Derive the gesture from replicated elapsed time so
# the first-person view and a teammate's view agree even on a late join.
func emote_pose(kind: String, elapsed: float) -> void:
	_emoting = true
	var phase := fmod(elapsed, 4.4)
	var sip := smoothstep(0.48, 1.25, phase) - smoothstep(1.89, 2.82, phase)
	var spread := 0.5 - 0.5 * cos(elapsed * TAU / 1.24)
	var lift := smoothstep(0.0, 0.28, elapsed)
	var bob := sin(elapsed * 2.9)
	if _kind == "hands":
		_view_emote(kind, sip, spread, lift, bob)
		return
	match kind:
		"jacks":
			var angle := 0.55 * spread
			var height := ANKLE_HEIGHT + (THIGH + CALF) * cos(angle) + 0.13 * sin(PI * spread)
			_body.position.y = height
			for i in 2:
				var side := 2 * i - 1
				_legs[i].position.y = height
				_legs[i].rotation = Vector3(0, 0, side * angle)
				_knees[i].rotation = Vector3.ZERO
				_boots[i].rotation = Vector3(0, 0, -side * angle)
				_arms[i].rotation = Vector3(0.16, 0, side * lerpf(0.16, 2.94, spread))
		"paper":
			_head.rotation += Vector3(-0.32 + bob * 0.045, sin(elapsed * 2.1) * 0.21, 0)
			for i in 2:
				var side := 2 * i - 1
				_reach(i, Vector3(side * 0.31, 0.45 + bob * 0.012, -0.33), Vector3(side,-1,0))
			_grip.rotation = Vector3(-0.28, 0, 0)
		"coffee":
			_head.rotation.x += -0.13 + 0.26 * sip
			_reach(1, Vector3(0.33, 0.30, -0.27).lerp(Vector3(0.15, 0.68, -0.31), sip), Vector3(1,-1,0))
			_grip.rotation = Vector3(0.53 * sip, 0, 0)
		"salute":
			_head.rotation.x += 0.11 * lift
			_reach(1, Vector3(0.44, -0.01, -0.08).lerp(Vector3(0.29, 0.87, -0.165), lift), Vector3.RIGHT)

# Two-bone reach in torso space. Keep both wrists level so a folded paper
# stays between the palms while the elbows bend independently.
func _reach(i: int, point: Vector3, pole: Vector3) -> void:
	var delta := point - _arms[i].position
	var direction := delta.normalized()
	var upper := _elbows[i].position.length()
	var lower := _palms[i].position.length()
	var length := clampf(delta.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var along := (length * length + upper * upper - lower * lower) / (2.0 * length)
	var bend := pole.slide(direction).normalized() * sqrt(maxf(0, upper * upper - along * along))
	var elbow := direction * along + bend
	var arm := Basis(Quaternion(Vector3.DOWN, elbow.normalized()))
	var forearm := Basis(Quaternion(Vector3.DOWN, (direction * length - elbow).normalized()))
	_arms[i].basis = arm
	_elbows[i].basis = arm.transposed() * forearm
	_palms[i].basis = forearm.transposed()

func _view_emote(kind: String, sip: float, spread: float, lift: float, bob: float) -> void:
	match kind:
		"jacks":
			var reach := 0.22 + 0.17 * sin(PI * spread)
			_body.position = Vector3(reach, -0.24 + 0.46 * spread, -0.346) * VIEW_SCALE
			_body.rotation = Vector3(-0.32 + 0.36 * spread, 0.23, -0.45 * spread)
		"paper":
			_body.position = Vector3(0.31 * 0.46, -0.16 + bob * 0.006, -0.42) * VIEW_SCALE
			_body.rotation = Vector3(-0.17, 0, 0)
		"coffee":
			_body.position = Vector3(0.24 - 0.15 * sip, -0.17 + 0.09 * sip, -0.4 + 0.21 * sip) * VIEW_SCALE
			_body.rotation = Vector3(-0.27 - 0.21 * sip, 0.11, 0)
			_grip.rotation = Vector3(0.27 + 0.74 * sip, -0.11, 0)
		"salute":
			_body.position = _body.position.lerp(Vector3(0.25, 0.126, -0.255) * VIEW_SCALE, lift)
			_body.rotation = Vector3(-0.33 + 0.79 * lift, 0.12, 0)
	if kind in ["jacks", "paper"]:
		_offhand.transform = _body.transform.scaled(Vector3(-1,1,1))

func climb_pose(progress: float, up: bool) -> void:
	if _kind == "pow":
		_climb(progress,up)

## Apply after the empty-handed animation. Use traversal progress so the
## hands follow the same rail on the host, on guests and after a late join.
func fence_pose(lift: float, crossing: float) -> void:
	var grip := smoothstep(0.0,0.18,lift)
	var duck := smoothstep(0.82,1.0,lift)
	var stand := smoothstep(0.77,1.0,crossing)
	var effort := sin(lift*TAU*6.0)*grip*(1.0-duck)
	var weight := grip*(1.0-stand)
	var step := sin(crossing*TAU*2.0)
	if _kind == "hands":
		var under := duck*(1.0-stand)
		var reach := Vector3(0.186,lerpf(-0.235,0.165,lift)+0.009*effort,-0.405)
		reach = reach.lerp(Vector3(0.248,-0.184+0.018*step,-0.353),under)
		_body.position = _body.position.lerp(reach*VIEW_SCALE,weight)
		_body.rotation = _body.rotation.lerp(Vector3(0.67*lift-0.21,0.17,-0.37),weight)
		_offhand.transform = _body.transform.scaled(Vector3(-1,1,1))
		_offhand.position.y -= 0.036*VIEW_SCALE*under*step
		return
	if _kind != "pow":
		return
	_emoting = true
	# Squat, push the timber up, then sit back to tuck the head underneath.
	var height := lerpf(0.32,0.605,lift)+0.009*effort
	var crouch := lerpf(height,0.31+0.022*step*step,smoothstep(0.82,0.92,lift))
	_body.position.y = lerpf(_body.position.y,crouch,weight)
	_body.position.z = (0.28*sin(duck*PI)+0.21*duck)*weight
	var pitch := lerpf(-0.218,-0.94,duck)
	_body.rotation = Vector3(pitch,0.0,0.035*step)*weight
	_head.rotation = Vector3(-pitch-0.12,0.14*sin(PI*lift*2.0),-0.046*step)*weight
	var to_torso := _body.transform.affine_inverse()
	for i in 2:
		var side := 2*i-1
		_legs[i].position.z = _body.position.z
		var stride := fposmod(crossing*2.0+0.5*i,1.0)
		var planted := stride<=0.5
		var forward := 0.2-0.8*stride if planted else 0.8*stride-0.6
		var rise := 0.0 if planted else -0.09*sin(stride*TAU)
		_pose_leg(i,_body.position.z+forward*duck,rise,-rise*2.0,weight)
		var rail := Vector3(side*0.38,lerpf(0.45,1.34,lift),-0.537)
		var tuck := Vector3(side*0.4,0.52+0.07*side*step,-0.52)
		var rest := Vector3(side*0.37,0.16,0.0)
		var target := to_torso*rail.lerp(tuck,duck)
		_reach(i,rest.lerp(target,weight),Vector3(side,-1,0.4))

# Compatibility mode does not support per-instance transparency. Give each
# fading prisoner a temporary material, leaving every other actor opaque.
func fade_model(amount: float) -> void:
	amount = clampf(amount,0.0,1.0)
	if amount == _fade_amount:
		return
	visible = amount < 1.0
	if not _fade_paint:
		_fade_paint = Gear._paint.duplicate()
		_fade_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if amount == 0 or _fade_amount == 0:
		for part in find_children("Facets","MeshInstance3D",true,false):
			part.material_override = _fade_paint if amount > 0 else Gear._paint
	_fade_paint.albedo_color.a = 1.0 - amount
	_fade_amount = amount

## Apply after animate() so a canceled raid returns to the normal pose immediately.
func raid_pose(phase: String, progress: float) -> void:
	if _kind != "guard":
		return
	_whistle.visible = phase == "whistle"
	match phase:
		"descend", "retreat":
			_climb(progress, phase == "retreat")
		"whistle":
			# The two short blasts start at the beginning and midpoint of the warning.
			var breath := progress if progress < 0.5 else progress-0.5
			var puff := 1.0-smoothstep(0.05,0.14,breath)
			var wave := 0.5 + 0.5*sin(progress*TAU*4)
			_cheeks.scale = Vector3.ONE*(0.87 + 0.23*puff)
			_mouth.scale.y = 0.53
			_body.rotation = Vector3(0.08 + 0.09*puff,0,0.04)
			_head.rotation = Vector3(0.08*puff,0,-0.055)
			# Cup the whistle with one hand and flag down the others with the free arm.
			_arms[1].rotation = Vector3(1.62+0.063*puff,0.56,0)
			_elbows[1].rotation.x = 0.83
			_palms[1].rotation = Vector3(-1.22,0,0)
			_arms[0].rotation = Vector3(0.17,0,-1.34-0.82*wave)
			_elbows[0].rotation.x = 0.34
			_palms[0].rotation = Vector3(0.48,0.68,0)

func _climb(progress: float, up: bool) -> void:
	# Match the shaft geometry in terrain.gd, starting at the top edge of rung one.
	const RUNG_SPACING := 0.33
	const FIRST_RUNG := 0.12
	const SHAFT_DEPTH := 3.0
	var weight := smoothstep(0,0.085,minf(progress,1.0-progress))
	var depth := (1.0-progress if up else progress)*SHAFT_DEPTH
	var rungs := (depth-FIRST_RUNG)/RUNG_SPACING
	var sway := cos(rungs*PI)
	_body.position.y = lerpf(_body.position.y,0.59 + 0.014*sway*sway,weight)
	_body.rotation = _body.rotation.lerp(Vector3(-0.06,0,0.061*sway),weight)
	_head.rotation = _head.rotation.lerp(Vector3(0.34 if up else -0.32,0,-0.09*sway),weight)
	for i in 2:
		# Each boot stays planted for one rung, then swings free to skip the next.
		var step := fposmod(rungs + i,2.0)
		var height := step if step < 1.0 else 1.0-smoothstep(1.0,2.0,step)
		var lift := sin(PI*maxf(0,step-1.0))
		_pose_leg(i,0.206-0.125*lift,height*RUNG_SPACING,-0.32*lift,weight)
		var reach := 1.0-height
		var release := sin(PI*minf(step,1.0))
		var arm := Vector3(0.63 + 1.15*reach-0.27*release,0,0.04*(2*i-1))
		_arms[i].rotation = _arms[i].rotation.lerp(arm,weight)
		_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x,1.43-0.6*reach+0.55*release,weight)
		_palms[i].rotation = _palms[i].rotation.lerp(Vector3(-1.8,0,0),weight)

## Feet travel at ground speed during the stance portion of the stride. Shorten
## stance when running so the legs can still reach. Solve the knee and ankle
## separately to keep the boot sole flat during a drunk or startled lean.
func _walk(speed: float, cadence: float, swing: float, bounce: float) -> void:
	var stride_length := speed * TAU / cadence
	var stance := minf(0.5,0.59/maxf(stride_length,0.001))
	var reach := stride_length*stance*0.5
	var run := clampf((speed-2.6)/2.4,0.0,1.0)
	_body.position.y = 0.653 + sin(_clock*3.0)*0.005 - reach*reach*bounce*(1.0-run*0.49) - 0.048*swing
	for i in 2:
		var phase := fposmod(_stride/TAU + 0.5*(1-i),1.0)
		var forward := reach*(1.0-2.0*phase/stance)
		var rise := 0.0
		var roll := 0.0
		if phase > stance:
			var t := (phase-stance)/(1.0-stance)
			var arc := sin(PI*t)
			forward = -reach*cos(PI*t)
			rise = arc*arc*_pace*0.182
			roll = -arc*(1.0-t)*_pace*1.17
		_pose_leg(i,forward,rise,roll)

func _pose_leg(i: int, forward: float, rise: float, roll: float, weight := 1.0) -> void:
	_legs[i].position.y = _body.position.y
	var down := _body.position.y-ANKLE_HEIGHT-rise
	var cosine := (forward*forward+down*down-THIGH*THIGH-CALF*CALF)/(2.0*THIGH*CALF)
	var knee := -acos(clampf(cosine,-1.0,1.0))
	var hip := atan2(forward,down)-atan2(CALF*sin(knee),THIGH+CALF*cos(knee))
	var boot := roll-hip-knee
	if weight != 1.0:
		hip = lerpf(_legs[i].rotation.x,hip,weight)
		knee = lerpf(_knees[i].rotation.x,knee,weight)
		boot = lerpf(_boots[i].rotation.x,boot,weight)
	_legs[i].rotation.x = hip
	_knees[i].rotation.x = knee
	_boots[i].rotation.x = boot
