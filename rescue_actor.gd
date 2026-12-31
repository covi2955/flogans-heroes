extends "res://actor.gd"
## Two costumes share the camp rig, including its jointed knees and ankles.
const HIDE := Color("663823")
const TEAL := Color("245d61")
var crouch := 0.0

func _person() -> void:
	_shirt = HIDE if _kind=="pilot" else TEAL
	super._person()
	if _kind=="pilot":
		# Shearling collar and life vest.
		_mesh.loft(_body,Vector3.ZERO,[Vector4(.49,.42,.38,0),Vector4(.58,.5,.42,0)],ECRU)
		for side in [-1,1]:
			_mesh.bulb(_body,Vector3(.116*side,.345,-.188),Vector3(.155,.355,.121),GOLD,Vector3(0,0,-side*.185))
	else:
		_box(_body,Vector3(0,.324,-.19),Vector3(.09,.61,.032),HIDE,Vector3(0,0,.66))
		_box(_body,Vector3(.218,.105,-.128),Vector3(.241,.19,.172),Color("ac6039"))
		_box(_body,Vector3(.217,.108,-.218),Vector3(.04,.045,.021),GOLD)

func _face() -> void:
	super._face()
	if _kind=="pilot":
		_mesh.bulb(_head,Vector3(0,.22,.02),Vector3(.567,.315,.582),HIDE)
		for side in [-1,1]:
			_mesh.bulb(_head,Vector3(.27*side,.071,.0),Vector3(.1,.244,.201),HIDE)
			_mesh.bulb(_head,Vector3(.113*side,.226,-.261),Vector3(.228,.162,.1),GOLD)
			_mesh.bulb(_head,Vector3(.113*side,.226,-.28),Vector3(.186,.131,.092),Color("426680"))
			_box(_head,Vector3(.113*side,.245,-.333),Vector3(.07,.018,.012),ECRU,Vector3(0,0,.37))
		_box(_head,Vector3(0,.227,-.278),Vector3(.08,.051,.032),INK)
	else:
		_mesh.bulb(_head,Vector3(-.04,.287,-.013),Vector3(.68,.246,.61),TEAL,Vector3(0,0,.23))
		_box(_head,Vector3(-.04,.416,0),Vector3(.047,.066,.047),TEAL)
		_box(_head,Vector3(.139,.266,-.287),Vector3(.06,.06,.018),GOLD,Vector3(0,0,.76))

func duck(dt:float,hidden:bool):
	crouch = move_toward(crouch,1.0 if hidden else 0.0,dt*4)
	if crouch<=0:
		return
	_body.position.y -= crouch*.24
	_body.rotation.x -= crouch*.53
	_head.rotation.x += crouch*.43
	for i in 2:
		_pose_leg(i,.1+.14*sin(_stride+i*PI)*_pace,.06*maxf(0,cos(_stride+i*PI))*_pace,0,crouch)
