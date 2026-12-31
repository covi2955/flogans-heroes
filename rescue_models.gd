extends Node3D
## The burnt aircraft is real cover. The smoke is visual only.
const Gear = preload("res://gear.gd")
const Survivor = preload("res://rescue_actor.gd")
const OLIVE := Color("64704e")
const GOLD := Color("fcba43")
const IRON := Color("3e3d42")
const IVORY := Color("f8eed6")
var site:Vector3
var survivor = Survivor.new()
var squad := []
var smoke := []
var badge := Label3D.new()

func build(game,r:Dictionary):
	site = r.site
	add_child(survivor)
	survivor.build(r.kind,2 if r.kind=="pilot" else 1)
	survivor.position = r.pos
	add_child(badge)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.font_size = 34
	badge.pixel_size = .005
	badge.modulate = Color("ffe28a")
	badge.visibility_range_end = 14
	for guard in r.hunters:
		squad.append(game.character(self,"guard",0,guard.pos))
	if r.kind=="pilot":
		_wreck(game)

func _wreck(game):
	var wreck := Node3D.new()
	add_child(wreck)
	wreck.position = site
	var m = Gear.new()
	var axis := Vector3(PI/2,0,0)
	# Nose buried, broken right wing tipped into the soil, tail still aloft.
	m.bulb(wreck,Vector3(0,.01,0),Vector3(4,.18,8),Color("563f38"))
	m.loft(wreck,Vector3(0,.87,0),[Vector4(-2.45,1.37,1.36,.53),Vector4(-.75,1.55,1.57,.13),
		Vector4(.31,1.51,1.42,0),Vector4(3.42,.51,.66,-.64)],OLIVE,10,axis)
	m.bulb(wreck,Vector3(0,1.47,0),Vector3(1.05,.84,1.88),Color("466578"))
	m.block(wreck,Vector3(0,1.89,0),Vector3(.075,.055,1.06),IRON)
	m.block(wreck,Vector3(0,1.517,3),Vector3(3.41,.161,.87),OLIVE)
	m.block(wreck,Vector3(0,2.05,3.13),Vector3(.211,1.41,.81),OLIVE,Vector3(.41,0,0))
	m.block(wreck,Vector3(0,2.48,3.31),Vector3(.224,.23,.846),GOLD,Vector3(.41,0,0))
	m.bulb(wreck,Vector3(0,.37,-2.49),Vector3(1.35,1.27,.88),IRON)
	m.bulb(wreck,Vector3(0,.368,-2.98),Vector3(.53,.53,.4),GOLD)
	m.block(wreck,Vector3(-.18,.53,-2.95),Vector3(2.116,.197,.118),IRON,Vector3(0,0,-.38))
	for side in [-1,1]:
		m.block(wreck,Vector3(side*1.67,.52,-.74),Vector3(2.5,.24,1.6),OLIVE)
		m.block(wreck,Vector3(side*2.35,.52,-.74),Vector3(.286,.265,1.62),IVORY)
		m.block(wreck,Vector3(side*2.66,.52,-.74),Vector3(.25,.265,1.62),IRON)
		m.block(wreck,Vector3(side*.68,.62,-2),Vector3(.177,.31,.67),IRON)
	m.block(wreck,Vector3(-4,.52,-.74),Vector3(2.3,.22,1.36),OLIVE)
	m.block(wreck,Vector3(4.13,.28,-.14),Vector3(2.3,.22,1.36),OLIVE,Vector3(.14,-.44,-.2))
	for ring in [[1.0,Color("2d4867")],[.66,IVORY],[.36,Color("c64c3b")]]:
		m.bulb(wreck,Vector3(-4,.639, -.74),Vector3(ring[0],.103-.084*ring[0],ring[0]),ring[1])
	game.world._solid(wreck,Vector3(0,.758,-.31),Vector3(1.48,1.516,5.0))
	game.world._solid(wreck,Vector3(-1,.31,-.74),Vector3(7.98,.62,1.53))
	for i in 8:
		var puff := Node3D.new()
		wreck.add_child(puff)
		m.bulb(puff,Vector3.ZERO,Vector3.ONE,Color("696163").lightened(.043*i))
		smoke.append(puff)
	m.finish()

func _step(actor,state:Dictionary,dt:float,patrol=null):
	var weight := minf(1.0,dt*16) if actor.position.distance_to(state.pos)<3 else 1.0
	actor.position = actor.position.lerp(state.pos,weight)
	if patrol and patrol.animate_blast(actor,state,dt):
		return
	actor.rotation.y = lerp_angle(actor.rotation.y,state.yaw,minf(1,dt*10))
	actor.animate(dt,state.speed,state.get("shock",0)>0,0,false,"")

func pose(game,r:Dictionary,dt:float):
	_step(survivor,r,dt)
	survivor.duck(dt,r.hidden)
	badge.position = survivor.position+Vector3.UP*(2.27-.38*survivor.crouch)
	badge.text = r.name+("  •  Hiding" if r.leader=="" else "  •  Following "+r.leader)
	for i in squad.size():
		_step(squad[i],r.hunters[i],dt,game.patrol)
		game.patrol.fx.pose(squad[i],r.hunters[i],dt,game.patrol.STUN_TIME)
	for i in smoke.size():
		var t := fposmod(game.clock.elapsed*.22+i*.125,1)
		smoke[i].position = Vector3(.25*sin(i+t*7)+2*t*t,1+7*t,-2.4+t*.64)
		smoke[i].scale = Vector3.ONE*(.55+1.3*t)*smoothstep(0,.1,t)*(1-smoothstep(.7,1,t))
