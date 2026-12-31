extends "res://visit.gd".Officer
## Wear the same dress uniform as the visiting general. A separate skirt
## below the belt telescopes when both prisoners stoop.
const RISE := 1.02
const DROP := 0.75
var _driver := 0
var _skirt:Node3D
var _squint:Node3D
var _down := 0.0

func dress(driver:int,rider:int):
	is_general = true
	_driver = posmod(driver,SKINS.size())
	build("guard",rider)
	_grip.hide()

func _person():
	_skin = Color(SKINS[_variant])
	super._person()
	_skirt = _pivot(_body,"Skirt",Vector3.ZERO)
	_mesh.loft(_skirt,Vector3.ZERO,[
		Vector4(-1.36,0.71,0.55,0.022),Vector4(-0.91,0.62,0.49,0.01),
		Vector4(-0.3,0.61,0.45,0),Vector4(0.048,0.531,0.375,0)],_shirt,10)
	_mesh.loft(_skirt,Vector3.ZERO,[Vector4(-1.35,0.72,0.56,0.022),
		Vector4(-1.32,0.717,0.557,0.022)],_shirt.lightened(0.15),10)
	for side in [-1,1]:
		for row in 3:
			_mesh.bulb(_skirt,Vector3(0.089*side,-0.54-row*0.232,-0.235-row*0.004),Vector3(0.041,0.041,0.018),BRAID)
		_box(_skirt,Vector3(0.285*side,-0.64,-0.12),Vector3(0.072,0.22,0.05),_shirt.darkened(0.26),Vector3(0.34,0.4*side,0))
		_box(_body,Vector3(0.093*side,0.475,-0.185),Vector3(0.095,0.16,0.02),TRIM,Vector3(0,0,-0.49*side))
	_squint = _pivot(_skirt,"Buttonhole",Vector3(0,-0.314,-0.224))
	_box(_squint,Vector3.ZERO,Vector3(0.297,0.104,0.025),INK)
	_box(_squint,Vector3(0,0,-0.012),Vector3(0.253,0.087,0.016),Color(SKINS[_driver]))
	for side in [-1,1]:
		_mesh.bulb(_squint,Vector3(0.073*side,0,-0.021),Vector3(0.043,0.076,0.015),INK)

func strut(dt:float,speed:float,duck:bool,turn:float,salute:float):
	animate(dt,speed,false,0,false,"")
	_down = move_toward(_down,float(duck),dt*9.0)
	_body.position.y += RISE-DROP*_down
	_skirt.scale.y = 1.0-DROP*_down/1.36
	_squint.scale.y = clampf(absf(fmod(_clock,3.8)-2.25)*11.0,0.08,1.0)
	_body.rotation.z += 0.045*sin(_stride)*_pace
	_head.rotation.y += clampf(wrapf(turn,-PI,PI),-1.15,1.15)
	if salute<1.45:
		emote_pose("salute",salute)

static func tailor_view(brim:Node3D,slot:Node3D) -> Node3D:
	var gear := Gear.new(true)
	var fabric := Color("314653")
	# The cap peak and lapels hug the edges of the top player's view.
	gear.loft(brim,Vector3(0,0.119,-0.142),[
		Vector4(-0.018,0.39,0.064,0),Vector4(0.005,0.41,0.069,0)],INK,12)
	gear.block(brim,Vector3(0,0.102,-0.168),Vector3(0.27,0.006,0.006),BRAID)
	for side in [-1,1]:
		gear.block(brim,Vector3(side*0.138,-0.097,-0.124),
			Vector3(0.113,0.059,0.028),fabric,Vector3(0,0,side*0.54))
		gear.block(brim,Vector3(side*0.132,-0.081,-0.121),
			Vector3(0.09,0.025,0.04),TRIM,Vector3(0,0,side*0.54))
		gear.bulb(brim,Vector3(side*0.139,-0.072,-0.096),Vector3.ONE*0.012,BRAID)
		# In a confined space the driver looks through the brass buttonhole.
		gear.block(slot,Vector3(0,side*0.149,-0.175),Vector3(0.57,0.14,0.014),fabric)
		gear.block(slot,Vector3(0,side*0.079,-0.166),Vector3(0.53,0.012,0.014),fabric.darkened(0.46))
		gear.bulb(slot,Vector3(side*0.105,side*0.094,-0.166),Vector3(0.021,0.021,0.015),BRAID)
	var sleeve := Node3D.new()
	brim.add_child(sleeve)
	sleeve.position = Vector3(0.238,-0.158,-0.209)
	gear.loft(sleeve,Vector3.ZERO,[Vector4(-0.048,0.087,0.09,0),
		Vector4(0.19,0.069,0.071,0)],fabric)
	for y in [0.15,0.17]:
		gear.loft(sleeve,Vector3.ZERO,[Vector4(y,0.074,0.077,0),Vector4(y+0.009,0.073,0.076,0)],BRAID)
	gear.bulb(sleeve,Vector3(0,0.213,0),Vector3(0.061,0.087,0.044),ECRU)
	for index in 4:
		gear.bulb(sleeve,Vector3(-0.02+index*0.013,0.255,0),Vector3(0.014,0.067,0.027),ECRU)
	gear.bulb(sleeve,Vector3(-0.027,0.217,0.011),Vector3(0.024,0.056,0.025),ECRU,Vector3(0,0,-0.16))
	gear.finish()
	return sleeve
