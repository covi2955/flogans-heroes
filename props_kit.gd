extends RefCounted
## Hand-sized versions also used for pickups, bins and conveyor loads.
const BRASS := Color("ffbf52")
const LEATHER := Color("562e28")
const DRAB := Color("696c64")
const TEAL := Color("324c4a")
const CANVAS := Color("ffe4af")
const STRAW := Color("f3b24c")

static func moustache(mesh,joint,at:Vector3):
	for side in [-1,1]:
		mesh.bulb(joint,at+Vector3(side*0.066,0,0),Vector3(0.153,0.072,0.073),LEATHER,Vector3(0,0,-side*0.22))
		mesh.bulb(joint,at+Vector3(side*0.139,0.004,0),Vector3(0.045,0.07,0.04),LEATHER,Vector3(0,0,-side*0.55))

static func shirt(mesh,joint,at:Vector3,general:bool):
	var tint := TEAL if general else DRAB
	mesh.block(joint,at,Vector3(0.29,0.35,0.133),tint)
	for side in [-1,1]:
		mesh.block(joint,at+Vector3(0.068*side,0.131,-0.071),Vector3(0.117,0.059,0.02),tint.lightened(0.24),Vector3(0,0,side*.61))
		mesh.block(joint,at+Vector3(.15*side,0.048,0),Vector3(.063,.236,.09),tint.lightened(.08),Vector3(0,0,side*.17))
		if general:
			mesh.block(joint,at+Vector3(0.138*side,.163,0),Vector3(.111,.04,.14),BRASS)
	for i in 3:
		mesh.bulb(joint,at+Vector3(0,0.043-.05*i,-.07),Vector3.ONE*.022,BRASS)
	mesh.block(joint,at+Vector3(0,-.106,0),Vector3(.31,.05,.15),LEATHER)
	mesh.block(joint,at+Vector3(0,-.106,-.08),Vector3(.064,.049,.02),BRASS)

static func equipment(mesh,holder,item:String):
	match item:
		"uniform","greatcoat":
			shirt(mesh,holder,Vector3(0,.135,0),item=="greatcoat")
		"mustache":
			mesh.block(holder,Vector3(0,.103,0),Vector3(.021,.25,.022),BRASS)
			moustache(mesh,holder,Vector3(0,.237,-.01))
		"dummy":
			mesh.block(holder,Vector3(0,.04,0),Vector3(.056,.4,.06),LEATHER)
			mesh.bulb(holder,Vector3(0,.2,0),Vector3(.25,.27,.23),CANVAS)
			for side in [-1,1]:
				mesh.bulb(holder,Vector3(.054*side,.208,-.104),Vector3(.03,.038,.02),LEATHER)
				mesh.bulb(holder,Vector3(.054*side,.208,.104),Vector3(.03,.038,.02),LEATHER)
			mesh.block(holder,Vector3(0,.31,0),Vector3(.253,.07,.22),Color("4b78a3"))
			mesh.block(holder,Vector3(0,.092,0),Vector3(.225,.033,.188),STRAW)
		"periscope":
			mesh.block(holder,Vector3(0,.05,0),Vector3(.071,.46,.071),TEAL)
			mesh.loft(holder,Vector3.ZERO,[Vector4(.20,.145,.145,0),Vector4(.33,.215,.215,0),Vector4(.33,.24,.24,0),Vector4(.36,.24,.24,0)],Color("cc6842"))
			mesh.block(holder,Vector3(0,.377,0),Vector3(.02,.12,.02),Color("488d4b"))
			for i in 6:
				var theta := i*TAU/6
				mesh.bulb(holder,Vector3(.05*cos(theta),.446+.05*sin(theta),0),Vector3(.061,.061,.048),Color.WHITE)
			mesh.bulb(holder,Vector3(0,.446,0),Vector3(.07,.07,.062),BRASS)
