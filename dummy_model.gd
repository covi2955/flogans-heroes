extends Node3D
## Painted potato-sack head, buttons, broom straw and a string-operated arm.
const Gear = preload("res://gear.gd")
const CLOTH := Color("447ba8")
const SACK := Color("ebb77e")
const TWINE := Color("f7df9c")
const INK := Color("3d2830")
const BOOT := Color("623b32")
const SHOULDER := Vector3(.34,1.11,0)
var arm := Node3D.new()
var string := Node3D.new()

func build():
	var m := Gear.new()
	m.block(self,Vector3(0,.67,.105),Vector3(.086,1.34,.09),BOOT)
	m.loft(self,Vector3.ZERO,[Vector4(.58,.53,.38,0),Vector4(.91,.58,.43,0),Vector4(1.14,.62,.39,0),Vector4(1.24,.39,.3,0)],CLOTH)
	m.block(self,Vector3(0,.68,0),Vector3(.52,.081,.431),BOOT)
	for i in 3:
		m.bulb(self,Vector3(0,.82+.12*i,-.219),Vector3.ONE*.037,TWINE)
	for side in [-1,1]:
		var x:float = side*.132
		m.block(self,Vector3(x,.365,0),Vector3(.19,.55,.205),Color("324660"))
		m.block(self,Vector3(x,.094,-.06),Vector3(.226,.155,.36),BOOT)
		for i in 4:
			m.block(self,Vector3(x+.035*i-.05,.20,-.09),Vector3(.021,.14,.02),TWINE,Vector3(0,0,.32*i-.5))
	m.loft(self,Vector3(0,1.52,0),[Vector4(-.287,.29,.26,0),Vector4(-.186,.49,.43,0),Vector4(.12,.51,.52,0),Vector4(.26,.39,.36,0)],SACK,10)
	m.bulb(self,Vector3(0,1.73,.015),Vector3(.58,.21,.56),CLOTH,Vector3(0,0,.13))
	m.block(self,Vector3(-.04,1.681,-.185),Vector3(.43,.05,.31),CLOTH.darkened(.2),Vector3(.1,0,.13))
	for side in [-1,1]:
		for cross in [-1,1]:
			m.block(self,Vector3(side*.105,1.54,-.244),Vector3(.023,.099,.028),INK,Vector3(0,0,cross*.70))
	m.block(self,Vector3(0,1.41,-.216),Vector3(.245,.027,.034),INK,Vector3(0,0,-.08))
	for i in 4:
		m.block(self,Vector3(.052*i-.078,1.41,-.23),Vector3(.014,.063,.02),INK,Vector3(0,0,.23))
	add_child(arm)
	add_child(string)
	for side in [-1,1]:
		var sleeve := arm if side==1 else Node3D.new()
		if sleeve!=arm:
			add_child(sleeve)
		sleeve.position = Vector3(side*.34,1.11,0)
		sleeve.rotation.z = side*.15
		m.block(sleeve,Vector3(0,-.22,0),Vector3(.165,.51,.19),CLOTH)
		m.block(sleeve,Vector3(0,-.463,0),Vector3(.188,.078,.215),CLOTH.lightened(.24))
		m.bulb(sleeve,Vector3(0,-.563,0),Vector3(.16,.215,.142),SACK)
		for i in 4:
			m.block(sleeve,Vector3(.034*i-.05,-.70,0),Vector3(.026,.15,.018),TWINE,Vector3(0,0,.15*i-.24))
	m.block(string,Vector3.ZERO,Vector3(.012,.012,1.0),TWINE)
	m.finish()

func pose(data:Dictionary,now:float,operator_p,raised:float):
	var held:float = maxf(0,now-data.get("start",now))
	var waving:float = now-data.get("wave",-10.0)
	arm.position = SHOULDER
	arm.rotation.z = .15+2.66*minf(1,held/raised)
	if data.has("broken"):
		var t := minf(.81,now-data.broken)
		arm.position += Vector3(.83*t,maxf(-1.0,1.6*t-4.9*t*t),.13*t)
		arm.rotation.z = 2.81+t*6.2
	elif waving<1.6:
		arm.rotation.z = (.15+2.5+.28*sin(waving*16))*(1.0-smoothstep(1.2,1.6,waving))+.15
	elif held>raised:
		arm.rotation.z += .075*sin(held*47)
	string.visible = operator_p!=null
	if string.visible:
		var wrist := arm.position+arm.basis*Vector3(0,-.475,0)
		var grip := to_local(operator_p.position+Vector3(.23,1.02,-.32).rotated(Vector3.UP,operator_p.yaw))
		string.position = (grip+wrist)*.5
		var delta := grip-wrist
		if delta.length()>.01:
			string.basis = Basis.looking_at(delta,Vector3.RIGHT if absf(delta.normalized().y)>.99 else Vector3.UP).scaled_local(Vector3(1,1,delta.length()))
