extends Node3D
## The officers turn at the same points on the host's visit clock, including
## after joining a game mid-briefing. Only the walk out is local to the viewer.

const DURATION := 60.0
const CYCLE := 12.0
const WATCH_TIME := 5.0
const TURN := 0.34
const WALK := 3.65

var _general: Officer
var _commandant: Officer
var _route := Curve3D.new()
var _last := -1.0


static func watching(elapsed: float) -> bool:
	return elapsed >= 0 and elapsed < DURATION and fmod(elapsed, CYCLE) < WATCH_TIME


static func until_turn(elapsed: float) -> float:
	if elapsed < 0 or elapsed >= DURATION:
		return 0.0
	return (WATCH_TIME if watching(elapsed) else CYCLE) - fmod(elapsed, CYCLE)


func _ready() -> void:
	hide()
	# From the office door, round the west side of both desks to the map.
	_waypoint(12, -3.1, Vector3.FORWARD * 0.37)
	_waypoint(12, -4.5, Vector3.FORWARD * 0.55)
	_waypoint(10.9, -5.45, Vector3.LEFT * 0.56)
	_waypoint(9.9, -6.45, Vector3.FORWARD * 0.55)
	_waypoint(9.9, -11.2, Vector3.FORWARD * 0.55)
	_waypoint(10.85, -12.15, Vector3.RIGHT * 0.55)
	_waypoint(11.45, -12.15, Vector3.RIGHT * 0.17)


func _waypoint(x: float, z: float, tangent: Vector3) -> void:
	_route.add_point(Vector3(x, 0, z), -tangent, tangent)


func _officer(general: bool) -> Officer:
	var actor := Officer.new()
	actor.is_general = general
	actor.name = "General" if general else "Commandant"
	add_child(actor)
	actor.build("guard", 0 if general else 1)
	actor.scale = Vector3.ONE * (1.08 if general else 0.95)
	return actor


func display(elapsed: float) -> void:
	if elapsed < 0:
		if _last < 0:
			return
		elapsed = maxf(_last, DURATION) + get_process_delta_time()
	if elapsed >= DURATION + WALK:
		_last = -1.0
		hide()
		return
	if not _general:
		_general = _officer(true)
		_commandant = _officer(false)
		_commandant.position = Vector3(12.65, 0, -12.15)
	show()
	var dt := clampf(elapsed - _last, 0.0, 0.1)
	_last = elapsed
	var leaving := elapsed >= DURATION
	var walk_time := DURATION + WALK - elapsed if leaving else elapsed
	var distance := minf(1.0, walk_time / WALK) * _route.get_baked_length()
	var at_desk := smoothstep(WALK - TURN, WALK, walk_time)
	_general.position = _route.sample_baked(distance)
	var heading := _route.sample_baked(distance + 0.05) - _route.sample_baked(distance - 0.05)
	var yaw := Vector3.FORWARD.signed_angle_to(-heading if leaving else heading, Vector3.UP)
	# Center each turn on the corresponding change in watching(). Leave the
	# final window open right until the general has to go.
	var phase := fmod(elapsed + TURN, CYCLE) - TURN
	var desk := smoothstep(-TURN, TURN, phase) * (1.0 - smoothstep(WATCH_TIME - TURN, WATCH_TIME + TURN, phase))
	if elapsed < TURN:
		desk = 1.0
	elif elapsed >= DURATION - TURN:
		desk = smoothstep(DURATION, DURATION + 0.8, elapsed)
	_general.rotation.y = lerp_angle(yaw, -0.08 - 2.86 * desk, at_desk)
	_commandant.rotation.y = 0.08 + 2.86 * desk
	_general.brief(dt, elapsed, desk, at_desk)
	_commandant.brief(dt, elapsed, desk, 1.0)
	var fade := 1.0 - smoothstep(0, 0.4, walk_time)
	_general.fade_model(fade)
	_commandant.fade_model(fade)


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
