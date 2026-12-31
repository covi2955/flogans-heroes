extends Node3D
## The host owns every vehicle and seat. Scripted traffic follows its authored
## road, while human drivers steer against real world shapes and other traffic.
const Model = preload("res://vehicle_model.gd")
const DIMENSIONS := {"jeep":Vector3(1.86,1.63,3.55),"bike":Vector3(0.85,1.45,2.18)}
const GATE := Vector3(0,0,-18)
const ROAD_SPEED := 8.0
const MAP_EDGE := preload("res://region.gd").EXTENT - 2.0
var game
var _views := {}
var _bodies := {}
var _shapes := {}
var _feet := CapsuleShape3D.new()
var _following := 0
var _heading := 0.0

func _init(owner):
	game = owner
	_feet.radius = 0.33
	_feet.height = 1.78
	for kind in DIMENSIONS:
		var box := BoxShape3D.new()
		box.size = DIMENSIONS[kind]
		_shapes[kind] = box

func _ready():
	restore()

func restore():
	# Preserve NPC routes and all parked loot, never connection IDs.
	if not game.clock.has("vehicles"):
		game.clock.vehicles = {}
	if not game.clock.has("vehicle_seq"):
		game.clock.vehicle_seq = 0
	for record in game.resume_state.values():
		var seat:Dictionary = record.s.get("trick",{})
		if seat.get("kind")=="vehicle":
			record.pos = seat.exit
	for c in game.clock.vehicles.values():
		if c.pilot:
			c.pilot = 0
			c.speed = 0.0
			c.steer = 0.0
	_sync()

func spawn(kind:String,pos:Vector3,yaw:float) -> int:
	if kind=="motorbike":
		kind = "bike"
	if not DIMENSIONS.has(kind):
		return 0
	game.clock.vehicle_seq += 1
	var id:int = game.clock.vehicle_seq
	var c := {"id":id,"kind":kind,"pos":pos,"yaw":yaw,"speed":0.0,"steer":0.0,"pilot":0,
		"driver":"","route":[],"stay":false,"stolen":false,"cargo":false}
	game.clock.vehicles[id] = c
	_sync_body(c)
	return id

func get_car(id:int) -> Dictionary:
	return game.clock.vehicles.get(id,{})

func replace(kind:String) -> int:
	# Use another bay if someone has left a stolen jeep in the motor pool.
	for z in [-23,-26,-20]:
		for x in [7,12]:
			var pos := Vector3(x,0,z)
			if game.clock.vehicles.values().any(func(c): return c.pos.distance_squared_to(pos)<8.0):
				continue
			if _clear(_shapes.get(kind,_shapes.bike),pos,PI/2):
				return spawn(kind,pos,PI/2)
	return 0

func cargo(id:int,visible:bool):
	var c := get_car(id)
	if not c.is_empty():
		c.cargo = visible

func autopilot(id:int,route:Array,driver:String,stay_seated:=false) -> bool:
	var c := get_car(id)
	if c.is_empty() or c.stolen or c.pilot:
		return false
	c.route = route.duplicate()
	c.driver = driver
	c.stay = stay_seated
	_route(c,0)
	return true

func park(id:int,driver:=""):
	var c := get_car(id)
	if not c.is_empty() and not c.pilot:
		c.driver = driver
		c.speed = 0.0
		c.route = []

func despawn(id:int):
	if not get_car(id).get("stolen",false):
		destroy(id)

func destroy(id:int):
	var c := get_car(id)
	if c.is_empty():
		return
	if c.pilot:
		leave(game.players[c.pilot])
	game.clock.vehicles.erase(id)
	_remove(id)

func _remove(id:int):
	if _bodies.has(id):
		_bodies[id].collision_layer = 0
		_bodies[id].queue_free()
		_bodies.erase(id)
	if _views.has(id):
		_views[id].queue_free()
		_views.erase(id)

func _sync_body(c:Dictionary):
	if not _bodies.has(c.id):
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 4
		body.collision_mask = 0
		var collider := CollisionShape3D.new()
		collider.shape = _shapes[c.kind]
		collider.position.y = DIMENSIONS[c.kind].y*0.5 + 0.08
		body.add_child(collider)
		add_child(body)
		_bodies[c.id] = body
	_bodies[c.id].transform = Transform3D(Basis(Vector3.UP,c.yaw),c.pos)

func _sync():
	var open := false
	for id in _bodies.keys():
		if not game.clock.vehicles.has(id):
			_remove(id)
	for c in game.clock.vehicles.values():
		_sync_body(c)
		open = open or c.pos.distance_squared_to(GATE)<36.0
	game.world.vehicle_gate(open)

func _route(c:Dictionary,dt:float):
	# Preserve leftover distance around corners, even on a long host frame.
	var budget := ROAD_SPEED*dt
	while not c.route.is_empty():
		var delta:Vector3 = c.route.front()-c.pos
		if delta.length_squared()>0.000001:
			c.yaw = atan2(-delta.x,-delta.z)
			c.speed = ROAD_SPEED
			if delta.length()>budget:
				c.pos += delta.normalized()*budget
				return
			budget -= delta.length()
		c.pos = c.route.pop_front()
	park(c.id,c.driver if c.stay else "")

func _target(p) -> Dictionary:
	if absf(p.position.y)>0.35 or p.ladder.active():
		return {}
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	var best := 0.72
	var target := {}
	for c in game.clock.vehicles.values():
		if c.driver!="" or c.pilot or not c.route.is_empty():
			continue
		var at:Vector3 = c.pos+Vector3.UP*1.03
		if eye.distance_to(at)>(3.45 if c.kind=="jeep" else 2.75):
			continue
		var score := aim.dot(eye.direction_to(at))-0.02*eye.distance_to(at)
		if score>best and game.clear_line(eye,at):
			best = score
			target = c
	return target

func hint(p) -> String:
	var seat:Dictionary = p.state.get("trick",{})
	if not seat.is_empty():
		if seat.kind!="vehicle":
			return ""
		var c := get_car(seat.id)
		if c.is_empty():
			return ""
		return "%s   /   %d km/h   •   F   Park and exit\nW   Drive   A / D   Steer   S   Brake / reverse   Shift   Full throttle"%[c.kind.capitalize(),roundi(absf(c.speed)*3.6)]
	var parked := _target(p)
	if parked.is_empty():
		return ""
	return "F   %s %s\nA uniform helps you blend in."%["Drive" if parked.stolen else "Steal","jeep" if parked.kind=="jeep" else "motorbike"]

func action(id:int,p,key:String) -> bool:
	var seat:Dictionary = p.state.get("trick",{})
	if not seat.is_empty():
		if seat.kind!="vehicle":
			return false
		if key=="use":
			leave(p)
		return true
	if key!="use":
		return false
	var c := _target(p)
	if c.is_empty():
		return false
	var exit := _exit(c,c.pos,c.yaw)
	if not exit.is_finite():
		game.tell("No room to get in.","error",id)
		return true
	c.pilot = id
	c.stolen = true
	game.begin_trick(p,{"kind":"vehicle","id":c.id,"exit":exit})
	p.position = c.pos
	p.velocity = Vector3.ZERO
	game.tell("Keys in the ignition!","wood",id)
	return true

func leave(p):
	var seat:Dictionary = p.state.get("trick",{})
	if seat.get("kind")!="vehicle":
		return
	var c := get_car(seat.id)
	if not c.is_empty():
		c.pilot = 0
		c.speed = 0.0
		c.steer = 0.0
		var exit := _exit(c,c.pos,c.yaw)
		if exit.is_finite():
			seat.exit = exit
	p.position = seat.exit
	p.velocity = Vector3.ZERO
	p.state.erase("trick")

func _clear(shape:Shape3D,pos:Vector3,yaw:float,id:=0) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var y:float = 0.93 if shape==_feet else shape.size.y*0.5+0.08
	query.transform = Transform3D(Basis(Vector3.UP,yaw),pos+Vector3.UP*y)
	query.collision_mask = 1|4
	if id:
		query.exclude = [_bodies[id].get_rid()]
	return game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _exit(c:Dictionary,pos:Vector3,yaw:float) -> Vector3:
	var offset:Vector3 = DIMENSIONS[c.kind]*0.5+Vector3(0.55,0,0.53)
	var side := Vector3.RIGHT.rotated(Vector3.UP,yaw)*offset.x
	var rear := Vector3.BACK.rotated(Vector3.UP,yaw)*offset.z
	for delta in [-side,side,rear,-rear]:
		var spot:Vector3 = pos+delta
		if game.carts._ground(spot) and _clear(_feet,spot,0,c.id) and game.carts._path(pos,spot):
			return spot
	return Vector3.INF

func _drive(c:Dictionary,p,dt:float):
	var input:Vector2 = p.axis if p.input_age<0.35 else Vector2.ZERO
	var bike:bool = c.kind=="bike"
	var speed := 19.0 if bike else 16.0
	var target := -input.y*((speed if p.run else 10.0) if input.y<0 else 5.0)
	var braking:bool = c.speed*target<0
	c.speed = move_toward(c.speed,target,dt*(19.0 if braking else (10.0 if bike else 8.0)))
	c.steer = move_toward(c.steer,input.x,dt*5.0)
	if is_zero_approx(c.speed):
		p.velocity = Vector3.ZERO
		return
	var yaw:float = c.yaw-c.steer*dt*clampf(c.speed/3.3,-1,1)*(2.25 if bike else 1.78)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var pos:Vector3 = c.pos+forward*c.speed*dt
	var exit := Vector3.INF
	if (maxf(absf(pos.x),absf(pos.z))<=MAP_EDGE and _clear(_shapes[c.kind],pos,yaw,c.id)
			and game.carts._ground(pos) and game.carts._ground(pos+forward*(0.7 if bike else 1.15))):
		exit = _exit(c,pos,yaw)
	if not exit.is_finite():
		if absf(c.speed)>6.0:
			game.patrol.noise(c.pos,18.0)
			game.tell("Mind the paint!","boing",c.pilot)
		c.speed = 0.0
		p.velocity = Vector3.ZERO
		return
	c.pos = pos
	c.yaw = yaw
	p.position = pos
	p.velocity = forward*c.speed
	p.state.trick.exit = exit

func tick(dt:float):
	for c in game.clock.vehicles.values():
		if not c.route.is_empty():
			_route(c,dt)
		elif c.pilot:
			var steps := maxi(1,ceili(dt*19.0/0.17))
			for _i in steps:
				_drive(c,game.players[c.pilot],dt/steps)
	_sync()

func render(dt:float):
	if not game.link.host:
		_sync()
	var following := 0
	for c in game.clock.vehicles.values():
		if not _views.has(c.id):
			var view := Model.new()
			add_child(view)
			view.build(c)
			_views[c.id] = view
		var vehicle = _views[c.id]
		var p = game.players.get(c.pilot)
		vehicle.display(c,p,dt)
		if not p:
			continue
		if p.local:
			game.hands.hide()
			following = c.id
			_camera(vehicle,c)
		else:
			p.model.hide()
	_following = following

func _camera(view,c:Dictionary):
	# Chase camera with free mouse look. Shorten the boom near walls so
	# turning into a garage cannot show the outside of the building.
	if _following!=c.id:
		game.yaw = view.rotation.y
		game.tilt = -0.29
	else:
		game.yaw = wrapf(game.yaw+angle_difference(_heading,view.rotation.y),-PI,PI)
	_heading = view.rotation.y
	game.tilt = clampf(game.tilt,-1.13,0.1)
	var source:Vector3 = view.position+Vector3.UP*1.22
	var back := Vector3.BACK.rotated(Vector3.RIGHT,game.tilt).rotated(Vector3.UP,game.yaw)
	var end := source+back*(5.7 if c.kind=="jeep" else 4.35)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(source,end,1))
	if not hit.is_empty():
		end = hit.position-back*0.20
	game.cam.position = end
	game.cam.rotation = Vector3(game.tilt,game.yaw,0)
