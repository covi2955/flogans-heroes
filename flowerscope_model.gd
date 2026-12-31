extends Node3D
## The eye in the daisy follows the operator. Keep the pot and eyepiece
## stationary so friends on either side can always find the same equipment.
const Gear = preload("res://gear.gd")
const BRASS := Color("e2a545")
const INK := Color("283644")
const METAL := Color("447e80")
const GLASS := Color("73d8df")
const GREEN := Color("588941")
const EYE := 1.08

var flower := Node3D.new()
var can := Node3D.new()
var drops: Array[Node3D] = []

func build(mount:float):
	var mesh = Gear.new()
	# The telescope bends just inside the ceiling, leaving headroom in the room.
	var pipe := Node3D.new()
	add_child(pipe)
	pipe.position = Vector3.FORWARD.rotated(Vector3.UP,mount)*0.82
	pipe.rotation.y = mount
	mesh.loft(pipe,Vector3.ZERO,[Vector4(-1.5,.12,.12,0),Vector4(-.39,.12,.12,0)],METAL)
	for y in [-1.44,-1.27,-.73,-.51]:
		mesh.loft(pipe,Vector3.UP*y,[Vector4(-.04,.17,.17,0),Vector4(.04,.17,.17,0)],BRASS)
	mesh.block(pipe,Vector3(0,-1.49,0),Vector3(.21,.21,.2),INK)
	mesh.loft(pipe,Vector3(0,-1.49,0),[Vector4(.09,.15,.15,0),Vector4(.25,.15,.15,0),
		Vector4(.3,.21,.21,0)],BRASS,10,Vector3.RIGHT*PI/2)
	mesh.bulb(pipe,Vector3(0,-1.49,.31),Vector3(.16,.16,.025),GLASS)
	for side in [-1,1]:
		mesh.block(pipe,Vector3(.17*side,-1.49,0),Vector3(.2,.049,.049),BRASS)
		mesh.block(pipe,Vector3(.26*side,-1.56,0),Vector3(.075,.22,.075),INK)

	# Terracotta pot, painted rim and a telescoping green stem.
	mesh.loft(self,Vector3.ZERO,[Vector4(0,.36,.36,0),Vector4(.36,.54,.54,0)],Color("ba5239"),12)
	mesh.loft(self,Vector3.ZERO,[Vector4(.32,.61,.61,0),Vector4(.42,.61,.61,0)],Color("e58146"),12)
	mesh.loft(self,Vector3.ZERO,[Vector4(.23,.485,.485,0),Vector4(.26,.501,.501,0)],Color("ffd289"),12)
	mesh.bulb(self,Vector3.UP*.42,Vector3(.51,.08,.51),Color("593322"))
	mesh.loft(self,Vector3.ZERO,[Vector4(.44,.053,.053,0),Vector4(EYE,.043,.043,0)],GREEN)
	for side in [-1,1]:
		mesh.bulb(self,Vector3(.13*side,.68+.07*side,0),Vector3(.32,.082,.134),Color("8cb541"),Vector3.BACK*.47*side)
	add_child(flower)
	flower.position.y = EYE
	for i in 10:
		var turn := Vector3.BACK*(TAU*i/10)
		var center := (Vector3.UP*.174).rotated(Vector3.BACK,turn.z)
		mesh.bulb(flower,center,Vector3(.098,.182,.058),Color("fffae5"),turn)
	mesh.bulb(flower,Vector3.ZERO,Vector3(.26,.26,.17),Color("ffbd31"))
	mesh.bulb(flower,Vector3.FORWARD*.079,Vector3(.15,.15,.065),INK)
	mesh.bulb(flower,Vector3.FORWARD*.105,Vector3(.099,.099,.029),GLASS)
	mesh.bulb(flower,Vector3(-.018,.02,-.121),Vector3(.028,.028,.011),Color.WHITE)

	# A tin can tipped over the blossom. Drops are recycled on every pour.
	add_child(can)
	can.position.y = EYE+.38
	var tin := Node3D.new()
	can.add_child(tin)
	tin.position.z = .43
	tin.rotation.x = -.98
	mesh.loft(tin,Vector3.ZERO,[Vector4(-.146,.29,.29,0),Vector4(.146,.29,.29,0)],METAL,12)
	for y in [.13,-.13]:
		mesh.loft(tin,Vector3.UP*y,[Vector4(-.013,.31,.31,0),Vector4(.013,.31,.31,0)],BRASS,12)
	mesh.loft(tin,Vector3(0,-.018,-.26),[Vector4(-.17,.098,.098,0),Vector4(.17,.06,.06,0),
		Vector4(.21,.13,.13,0)],METAL,8,-Vector3.RIGHT*.97)
	for side in [-1,1]:
		mesh.block(tin,Vector3(0,.09*side,.19),Vector3(.035,.035,.16),INK)
	mesh.block(tin,Vector3(0,0,.26),Vector3(.035,.21,.035),INK)
	for i in 14:
		var drop := Node3D.new()
		can.add_child(drop)
		mesh.bulb(drop,Vector3.ZERO,Vector3(.033,.068,.033),GLASS)
		drops.append(drop)
	mesh.finish()

func animate(dt:float,site:Dictionary,age:float,looking:bool):
	flower.visible = not looking
	flower.rotation.y = lerp_angle(flower.rotation.y,site.yaw,minf(1,dt*14))
	flower.rotation.x = site.pitch
	can.visible = age>=0 and age<1.1
	if can.visible:
		can.rotation.y = site.pour_yaw
		for i in drops.size():
			var t := fposmod(age*1.9+i*0.17,1.0)
			drops[i].position = Vector3(.11*sin(i*7.3)*t,-.3-.72*t*t,.12*(1-t)+.10*cos(i)*t)
