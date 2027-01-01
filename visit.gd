extends Node3D
## A visit is one shared itinerary. The general retraces actual waypoints
## when he discovers the loss. A stolen dossier never expires in transit.
const Gear = preload("res://gear.gd")
const NORTH := Vector3(0,0,-99)
const PARK := Vector3(0,0,-8)
const BRIEFING := 22.0
const CYCLE := 12.0
const WATCH_TIME := 5.0
const DESK := 7
const WALK := 1.8
const TOUR := [
	Vector3(1.5,0,-7),Vector3(1.5,0,-2),Vector3(7,0,-2),Vector3(12,0,-3),
	Vector3(12,0,-4.6),Vector3(10.9,0,-5.45),Vector3(9.9,0,-6.45),Vector3(9.9,0,-11.2),
	Vector3(9.9,0,-6.45),Vector3(10.9,0,-5.45),Vector3(12,0,-4.6),Vector3(12,0,-2),
	Vector3(18.9,0,-1),Vector3(11,0,1.6),Vector3(6,0,1.6),Vector3(0,0,2),
	Vector3(-5,0,1.8),Vector3(-12,0,1.5),Vector3(-18.8,0,0),Vector3(-12,0,-1.8),
	Vector3(-6,0,-1.8),Vector3(-1.7,0,-2),Vector3(-1.7,0,-7)]
var game
var _general: Officer
var _commandant: Officer
var _packet:Node3D
var _briefcase:Node3D

func _ready():
	game = get_parent().get_parent()
	_general = _officer(true)
	_commandant = _officer(false)
	_commandant.position = Vector3(12.65,0,-12.15)
	_packet = _folder(self)
	_packet.scale = Vector3.ONE*1.35
	_briefcase = _folder(_general)
	_briefcase.position = Vector3(-.39,.87,-.18)
	hide()

func _folder(parent):
	var prop := Node3D.new()
	parent.add_child(prop)
	var art := Gear.new()
	art.equipment(prop,"dossier")
	art.finish()
	return prop

func _officer(general:bool) -> Officer:
	var actor := Officer.new()
	actor.is_general = general
	actor.name = "General" if general else "Commandant"
	add_child(actor)
	actor.build("guard",0 if general else 1)
	actor.scale = Vector3.ONE*(1.08 if general else 0.95)
	return actor

static func watching(elapsed:float) -> bool:
	return elapsed>=0 and elapsed<BRIEFING and fmod(elapsed,CYCLE)<WATCH_TIME

static func until_turn(elapsed:float) -> float:
	if elapsed<0 or elapsed>=BRIEFING:
		return 0.0
	return minf(BRIEFING-elapsed,(WATCH_TIME if watching(elapsed) else CYCLE)-fmod(elapsed,CYCLE))

func state() -> Dictionary:
	return game.clock.get("inspection",{})

func start():
	if not state().is_empty():
		return
	var id:int = game.vehicles.spawn("jeep",NORTH,PI)
	game.vehicles.autopilot(id,[PARK],"general")
	game.clock.inspection = {"car":id,"start":int(game.clock.elapsed),"phase":"drive","pos":NORTH,
		"yaw":PI,"step":0,"drop":game.rng.randi_range(0,TOUR.size()-1),"packet":"carried",
		"notice":-1.0,"at":Vector3.ZERO,"brief":-1.0}
	game.tell("The general is arriving! Patrols are watching more closely.","ping")

func _leave(v:Dictionary):
	var car:Dictionary = game.vehicles.get_car(v.car)
	if car.is_empty() or car.stolen:
		var replacement:int = game.vehicles.replace("jeep")
		if not replacement:
			v.phase = "pool"
			v.retry = game.clock.elapsed+3.0
			return
		v.car = replacement
		car = game.vehicles.get_car(replacement)
		game.vehicles.autopilot(replacement,[Vector3(0,0,car.pos.z),PARK],"driver")
		v.phase = "replacement"
		game.tell("Where’s my jeep?! The motor pool is sending another.","boing")
		return
	game.vehicles.autopilot(v.car,[NORTH],"general")
	v.phase = "depart"
	if v.packet!="taken":
		v.packet = "recovered"

func _lose(v:Dictionary):
	v.packet = "loose"
	v.at = v.pos+Vector3.UP*.18
	v.notice = game.clock.elapsed+game.rng.randf_range(10.0,26.0)
	if v.drop==0:
		v.at = PARK+Vector3.UP*1.37
		v.folder_car = v.car
	game.tell("The general misplaced his dossier! Check the route on O.","dispatch")

func _step(v:Dictionary):
	if v.packet=="carried" and v.drop==v.step:
		_lose(v)
	if v.phase=="search":
		if v.step>v.drop:
			v.step -= 1
			return
		# Let everyone see him search even when he notices the loss
		# while still standing at the desk or beside the parked jeep.
		if not v.has("look_until"):
			v.look_until = game.clock.elapsed+3.0
		if game.clock.elapsed<v.look_until:
			v.yaw = sin((v.look_until-game.clock.elapsed)*3.3)*1.7
			return
		if v.packet=="loose" and packet_at().distance_to(v.pos)<3.5:
			v.packet = "recovered"
			game.tell("The general found his missing dossier.","error")
		elif v.packet=="loose":
			game.tell("The dossier is in the stolen jeep. Retrieve it before he leaves!","ping")
		v.phase = "tour"
	if v.step==DESK and v.brief<0:
		v.brief = game.clock.elapsed
		v.phase = "brief"
		return
	if v.step==TOUR.size()-1:
		if v.notice>0:
			v.phase = "waiting"
		else:
			_leave(v)
		return
	v.step += 1

func tick(dt:float):
	var v := state()
	if v.is_empty():
		return
	var car:Dictionary = game.vehicles.get_car(v.car)
	if v.phase=="pool":
		if game.clock.elapsed>=v.retry:
			_leave(v)
		return
	if v.phase in ["drive","depart","replacement"]:
		if not car.is_empty() and not car.route.is_empty():
			return
		match v.phase:
			"depart":
				game.vehicles.despawn(v.car)
				game.clock.erase("inspection")
			"drive":
				v.phase = "tour"
				v.pos = TOUR[0]
				_step(v)
			"replacement": _leave(v)
		return
	if v.notice>0 and game.clock.elapsed>=v.notice:
		v.notice = -1.0
		v.step = maxi(v.drop,v.step-1)
		v.phase = "search"
		game.tell("My papers! The general is retracing his steps.","boing")
	if v.phase=="waiting":
		return
	if v.phase=="brief":
		if game.clock.elapsed-v.brief<BRIEFING:
			return
		v.phase = "tour"
		v.step += 1
	var goal:Vector3 = TOUR[v.step]
	var delta:Vector3 = goal-v.pos
	if delta.length()>.01:
		v.yaw = atan2(-delta.x,-delta.z)
	v.pos = v.pos.move_toward(goal,dt*(2.45 if v.phase=="search" else WALK))
	if v.pos==goal:
		_step(v)

func packet_at() -> Vector3:
	var v := state()
	if v.get("packet")!="loose":
		return Vector3.INF
	if v.drop==0:
		var car:Dictionary = game.vehicles.get_car(v.folder_car)
		if not car.is_empty():
			return car.pos+Vector3.UP*1.37
	return v.at

func targeted(p) -> bool:
	var point := packet_at()
	if not point.is_finite():
		return false
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var forward := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	return eye.distance_to(point)<3.05 and forward.dot(eye.direction_to(point))>.78 and game.clear_line(eye,point)

func take(id:int,p):
	var problem:String = game.intel.pickup_problem(p)
	if problem!="":
		game.tell(problem,"error",id)
	elif not game.patrol.stop_theft(p,"Taking the dossier") and game.inventory.give(p,"dossier"):
		state().packet = "taken"
		game.intel.data.claimed = state().start
		game.tell("Dossier secured! Deliver to the spy or radio for 400 intel.","wood")

func display(dt:float):
	var v := state()
	visible = not v.is_empty()
	if not visible:
		return
	_general.visible = v.phase not in ["drive","depart"]
	_commandant.visible = v.phase=="brief"
	_packet.visible = v.packet=="loose"
	_briefcase.visible = v.packet=="carried"
	if _packet.visible:
		_packet.position = packet_at()+Vector3.UP*(.055*sin(game.clock.elapsed*3))
		_packet.rotation = Vector3(-1.25,game.clock.elapsed*.75,0)
	if not _general.visible:
		return
	_general.position = v.pos
	if v.phase=="brief":
		var t:float = game.clock.elapsed-v.brief
		var desk := 1.0 if watching(t) else 0.0
		_general.rotation.y = lerp_angle(_general.rotation.y,-.08-2.86*desk,minf(1,dt*6))
		_commandant.rotation.y = .08+2.86*desk
		_general.brief(dt,t,desk,1)
		_commandant.brief(dt,t,desk,1)
	else:
		_general.rotation.y = lerp_angle(_general.rotation.y,v.yaw,minf(1,dt*9))
		var walking:bool = v.phase in ["tour","search"]
		_general.animate(dt,WALK if walking else 0,v.phase=="search",0,false,"")

# Use the existing guard skeleton and stride. Keep officer-specific tailoring
# and gestures here so ordinary patrols don't carry the extra geometry.
class Officer extends "res://actor.gd":
	const BRAID := Color("ffcf53")
	const TRIM := Color("bc4134")
	var is_general := false

	func _person() -> void:
		_shirt = Color("314653") if is_general else Color("536956")
		_hair = Color("e4d3b9") if is_general else Color("572d1c")
		super._person()
		var cap := _head.get_node("Cap")
		for side in [-1, 1]:
			# Shoulder boards and cuff braid.
			_box(_body, Vector3(side * 0.284, 0.51, 0), Vector3(0.224, 0.044, 0.19), BRAID)
			var elbow := _elbows[(side + 1) >> 1]
			_mesh.loft(elbow, Vector3.ZERO, [Vector4(-0.235,0.143,0.164,0),
				Vector4(-0.208,0.145,0.166,0)], BRAID)
			if is_general:
				for k in 4:
					_box(_body, Vector3(side * 0.39, 0.454, k * 0.049 - 0.075),
						Vector3(0.039, 0.106, 0.031), GOLD)
		if is_general:
			_mesh.loft(cap, Vector3.ZERO, [Vector4(-0.03,0.539,0.56,0),
				Vector4(0.028,0.555,0.581,0)], TRIM)
			_mesh.loft(cap, Vector3.ZERO, [Vector4(0.023,0.559,0.585,0),
				Vector4(0.042,0.569,0.594,0)], BRAID)
			_box(cap, Vector3(0,0.082,-0.364), Vector3(0.086,0.086,0.028), BRAID, Vector3(0,0,PI/4))
			# The long red-tipped pointer makes the safe window visible from the door.
			_box(_grip, Vector3(0,-0.209,0), Vector3(0.023,0.67,0.023), Color("80532f"))
			_mesh.bulb(_grip, Vector3(0,-0.54,0), Vector3.ONE * 0.066, TRIM)
		for i in (3 if is_general else 1):
			var x := 0.067 + i * 0.059
			_box(_body, Vector3(x,0.354,-0.196), Vector3(0.05,0.082,0.023), [TRIM,ECRU,TRIM][i])
			_mesh.bulb(_body, Vector3(x,0.299,-0.213), Vector3(0.057,0.057,0.025), BRAID)

	func brief(dt: float, t: float, desk: float, planted: float) -> void:
		animate(dt, (1.0 - planted) * 3.0, false, 0.0, false, "")
		var map := (1.0 - desk) * planted
		var nod := sin(t * 4.5) * 0.055
		_head.rotation.x += (0.16 - 0.39 * desk + nod) * planted
		_mouth.scale.y += maxf(0, sin(t * 12)) * (map if is_general else desk) * 0.4
		if is_general:
			_grip.rotation = Vector3.ZERO
			_arms[1].rotation.x += map * (1.67 + 0.12 * sin(t * 2))
			_arms[1].rotation.y = -0.28 * map * sin(t * 1.7)
			_elbows[1].rotation.x += 0.31 * map
		else:
			# Stroke his moustache as he studies the map.
			_arms[0].rotation = Vector3(0.69 * map, -0.45 * map, -0.15)
			_elbows[0].rotation.x += 2.0 * map
