extends Node3D
## Host-simulated yard carts. Cargo and wheel motion ride in the clock
## snapshot. A seat belongs to a connection only until its player leaves.
const Model = preload("res://laundry_model.gd")
const PARKED := [Vector3(-8,0,3),Vector3(-5,0,-3)]
const CAPACITY := 6
const HANDLE := 1.16
const RUN_SPEED := 12.0
const CRASH_SPEED := 6.5
const FLIGHT := 0.68
const OFFSETS := [0.0, 0.63,-0.63, 1.35,-1.35, 1.78,-1.78, 2.54,-2.54, PI]
var game
var _models := []
var _bodies := []
var _box := BoxShape3D.new()
var _pawn := CapsuleShape3D.new()

func _init(owner):
	game = owner

func _ready():
	_box.size = Vector3(1.12,1.28,1.40)
	_pawn.radius = 0.32
	_pawn.height = 1.78
	for i in PARKED.size():
		var model = Model.new()
		add_child(model)
		model.build(i)
		_models.append(model)
		# Keep moving barriers out of the static guard routing grid. Only
		# pedestrian bodies use layer 4; cart steering checks its own footprint.
		var barrier := AnimatableBody3D.new()
		barrier.sync_to_physics = false
		barrier.collision_layer = 4
		barrier.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = _box
		shape.position.y = 0.71
		barrier.add_child(shape)
		add_child(barrier)
		_bodies.append(barrier)
	restore()

func restore():
	# A former passenger resumes beside the cart, never inside its collider.
	for record in game.resume_state.values():
		var seat:Dictionary = record.s.get("trick",{})
		if seat.get("kind")=="cart":
			record.pos = seat.get("exit",record.pos)
	if not game.clock.has("carts"):
		game.clock.carts = []
	for i in PARKED.size():
		if i>=game.clock.carts.size():
			game.clock.carts.append({"pos":PARKED[i],"yaw":-PI/2,"items":[],"spin":0.0})
		var c:Dictionary = game.clock.carts[i]
		c.index = i
		c.pusher = 0
		c.rider = 0
		c.speed = 0.0
		c.lean = 0.0
		c.erase("burst")
		_sync(i,c)

func _sync(i:int,c:Dictionary):
	_bodies[i].transform = Transform3D(Basis(Vector3.UP,c.yaw),c.pos)

func _target(p) -> int:
	if absf(p.position.y)>0.28 or p.ladder.active():
		return -1
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	var best := 0.80
	var target := -1
	for i in game.clock.carts.size():
		var c:Dictionary = game.clock.carts[i]
		var at:Vector3 = c.pos+Vector3.UP*1.05
		var delta := at-eye
		if delta.length()>2.65:
			continue
		var score := aim.dot(delta.normalized())-0.02*delta.length()
		if score>best and game.clear_line(eye,at):
			best = score
			target = i
	return target

func hint(p) -> String:
	var seat:Dictionary = p.state.get("trick",{})
	if not seat.is_empty():
		if seat.kind!="cart":
			return ""
		if seat.role=="toss":
			return "WASHOUT!"
		var c:Dictionary = game.clock.carts[seat.index]
		if seat.role=="rider":
			return "HIDDEN IN LAUNDRY   /   F   Hop out\nA / D   Lean and steer   •   %d km/h"%roundi(absf(c.speed)*3.6)
		var pace := "   •   CRASH RISK" if absf(c.speed)>=CRASH_SPEED else ""
		return "F   Let go   /   %d km/h%s\nW   Push    Shift   Sprint    S   Brake / reverse    Mouse or A/D   Steer"%[roundi(absf(c.speed)*3.6),pace]
	var index := _target(p)
	if index<0:
		return ""
	var cart:Dictionary = game.clock.carts[index]
	if absf(cart.speed)>0.4 or cart.has("burst"):
		return "Stand clear of the laundry!"
	var top:String = "Empty" if cart.items.is_empty() else game.inventory.NAMES[cart.items.back()]
	var driver := "F   Push" if not cart.pusher else "Handle taken"
	var rider := "L   Hide" if not cart.rider else "Occupied"
	return "Laundry   %d/%d   •   %s   /   %s\nLMB / RMB   Stow or take   •   %s"%[cart.items.size(),CAPACITY,driver,rider,top]

func concealed(p,_guard) -> bool:
	var seat:Dictionary = p.state.get("trick",{})
	return seat.get("kind")=="cart" and seat.role=="rider" and not p.state.wanted

func action(id:int,p,key:String) -> bool:
	var seat:Dictionary = p.state.get("trick",{})
	if not seat.is_empty():
		if seat.kind!="cart":
			return false
		if seat.role!="toss" and (key=="use" or (key=="ride" and seat.role=="rider")):
			var c:Dictionary = game.clock.carts[seat.index]
			if seat.role=="rider" and absf(c.speed)>=CRASH_SPEED:
				_launch(c,p)
				game.tell("Express delivery!","boing",id)
			else:
				leave(p)
		return true
	if key not in ["ride","use","left","right"]:
		return false
	var index := _target(p)
	if index<0:
		return false
	var cart:Dictionary = game.clock.carts[index]
	if absf(cart.speed)>0.4 or cart.has("burst"):
		game.tell("Wait for the cart to stop.","error",id)
	elif key=="left" or key=="right":
		_transfer(id,p,cart,0 if key=="left" else 1)
	elif key=="ride":
		if cart.rider:
			game.tell("Someone’s already in the wash!","error",id)
		elif p.state.wanted:
			game.tell("They already know who you are!","error",id)
		else:
			var exit := _landing(cart,1.35,PI/2)
			if not exit.is_finite():
				game.tell("No room. Move the cart first.","error",id)
			else:
				cart.rider = id
				game.begin_trick(p,{"kind":"cart","role":"rider","index":index,"exit":exit})
				p.position = cart.pos
				p.velocity = Vector3.ZERO
				game.tell("Under the sheets. A / D to lean.","wood",id)
	else:
		_push(id,p,index,cart)
	return true

func _transfer(id:int,p,c:Dictionary,slot:int):
	var item:String = p.state.hands[slot]
	if item=="":
		if c.items.is_empty():
			game.tell("Just laundry. Click a held item to hide it.","ping",id)
			return
		if not game.inventory.give(p,c.items.back(),slot):
			game.tell("Only one packet per courier.","error",id)
			return
		item = c.items.pop_back()
		game.tell("Took "+game.inventory.NAMES[item],"wood",id)
	else:
		if c.items.size()>=CAPACITY:
			game.tell("Laundry cart full.","error",id)
			return
		c.items.append(game.inventory.take(p,slot))
		game.tell("Hidden in laundry   /   "+game.inventory.NAMES[item],"wood",id)
	p.state.busy = 0.24

func _push(id:int,p,index:int,c:Dictionary):
	if c.pusher:
		game.tell("The handle’s taken. L to ride.","error",id)
		return
	if game.inventory.free_slot(p)<0:
		game.tell("Free a hand. Click an item to stow it.","error",id)
		return
	# Rotate the handle towards the prisoner instead of snapping the
	# prisoner through a parked cart, a wall or a fence to reach it.
	var delta:Vector3 = p.position-c.pos
	var yaw := atan2(delta.x,delta.z)
	var foot:Vector3 = c.pos+Vector3.BACK.rotated(Vector3.UP,yaw)*HANDLE
	if not _fits(c.pos,yaw,index) or not _safe(foot,index) or not _path(p.position,foot):
		game.tell("Try pushing from the other side.","error",id)
		return
	c.yaw = yaw
	c.pusher = id
	game.begin_trick(p,{"kind":"cart","role":"pusher","index":index})
	p.position = foot
	_sync(index,c)

func leave(p):
	var seat:Dictionary = p.state.get("trick",{})
	if seat.get("kind")!="cart":
		return
	var c:Dictionary = game.clock.carts[seat.index]
	if seat.role!="toss":
		c[seat.role] = 0
	if seat.role=="rider":
		c.lean = 0.0
	if seat.has("exit"):
		p.position = seat.exit
	p.state.erase("trick")
	p.velocity = Vector3.ZERO

# Dynamic checks use a short series of swept trial poses. A wheel cannot
# tunnel through the fence during a long physics frame or cross an open hole.
func _free(shape:Shape3D,center:Vector3,yaw:=0.0) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP,yaw),center)
	query.collision_mask = 1
	return game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _ground(pos:Vector3) -> bool:
	var cell:Vector3i = game.terrain.cell_at(pos)
	var hole:Dictionary = game.terrain.cells.get(cell,{})
	if not hole.get("open",false) or hole.get("hidden",false):
		return true
	var delta:Vector3 = pos-Vector3(cell)*game.terrain.CELL
	return maxf(absf(delta.x),absf(delta.z))>game.terrain.SHAFT

func _safe(pos:Vector3,index:int) -> bool:
	return _nearby(pos,index,1.20).is_empty() and _ground(pos) and _free(_pawn,pos+Vector3.UP*0.93)

func _nearby(pos:Vector3,index:int,clearance:float) -> Dictionary:
	for c in game.clock.carts:
		if c.index!=index and pos.distance_to(c.pos)<clearance:
			return c
	return {}

func _path(a:Vector3,b:Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _pawn
	query.transform = Transform3D(Basis.IDENTITY,a+Vector3.UP*0.93)
	query.motion = b-a
	query.collision_mask = 1
	return game.get_world_3d().direct_space_state.cast_motion(query)[0]>=1.0

func _fits(pos:Vector3,yaw:float,index:int) -> bool:
	if not _nearby(pos,index,1.55).is_empty() or not _free(_box,pos+Vector3.UP*0.71,yaw):
		return false
	var basis := Basis(Vector3.UP,yaw)
	for x in [-0.45,0.45]:
		for z in [-0.53,0.53]:
			if not _ground(pos+basis*Vector3(x,0,z)):
				return false
	return _ground(pos)

func _landing(c:Dictionary,radius:float,angle:float) -> Vector3:
	for offset in OFFSETS:
		var point:Vector3 = c.pos+Vector3.FORWARD.rotated(Vector3.UP,c.yaw+angle+offset)*radius
		if c.pusher and point.distance_to(game.players[c.pusher].position)<0.7:
			continue
		if _safe(point,c.index) and _path(c.pos,point):
			return point
	return Vector3.INF

func _launch(c:Dictionary,p):
	var state:Dictionary = p.state.trick
	var end := _landing(c,2.75,0.0)
	if not end.is_finite():
		end = state.exit
	var top:Vector3 = (c.pos+end)*0.5+Vector3.UP*1.68
	state.height = 1.68 if _path(c.pos,top) and _path(top,end) else 0.0
	state.role = "toss"
	state.start = c.pos
	state.exit = end
	state.progress = 0.0
	c.rider = 0
	c.lean = 0.0

func _spill(c:Dictionary) -> int:
	c.speed = 0.0
	var cargo:Array = c.items
	var passenger = game.players.get(c.rider)
	if passenger:
		for i in 2:
			if passenger.state.hands[i]!="":
				cargo.append(game.inventory.take(passenger,i))
		_launch(c,passenger)
	if c.pusher:
		leave(game.players[c.pusher])
	var drops := []
	for i in cargo.size():
		var pos := _landing(c,1.52+0.44*(i%3),i*2.4)
		if not pos.is_finite():
			# A narrow alley might only have room at the handle. In a
			# dead end leave the item under the cart, never inside a wall.
			pos = _landing(c,HANDLE,PI)
			if not pos.is_finite():
				pos = c.pos
		drops.append(game.inventory._place(cargo[i],pos,c.yaw+i*2.4))
	c.items = []
	c.burst = {"age":0.0,"drops":drops}
	return drops.size()

func _crash(c:Dictionary,other:Dictionary = {}):
	var count := _spill(c)
	if not other.is_empty() and not other.has("burst"):
		count += _spill(other)
	game.patrol.noise(c.pos,16.0)
	game.tell("Laundry everywhere!   /   %d items spilled"%count,"boing")

func _move(index:int,c:Dictionary,dt:float):
	var driver = game.players.get(c.pusher)
	var rider = game.players.get(c.rider)
	var steer:Vector2 = driver.axis if driver and driver.input_age<0.35 else Vector2.ZERO
	var lean:float = rider.axis.x if rider and rider.input_age<0.35 else 0.0
	c.lean = move_toward(c.lean,lean,dt*4.5)
	var target:float = -steer.y*((RUN_SPEED if driver and driver.run else 4.8) if steer.y<0 else 2.6)
	c.speed = move_toward(c.speed,target,dt*(13.0 if steer.y>0 else (8.5 if driver else 3.5)))
	if is_zero_approx(c.speed):
		if driver:
			driver.velocity = Vector3.ZERO
		return
	var yaw:float = c.yaw-dt*c.lean*1.5
	if driver:
		yaw = rotate_toward(c.yaw,driver.yaw-0.68*steer.x-0.56*c.lean,dt*2.7)
	var heading := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var next:Vector3 = c.pos+heading*c.speed*dt
	var foot:Vector3 = next-heading*HANDLE
	var can_roll:bool = _fits(next,yaw,index) and (not driver or _safe(foot,index))
	var exit := Vector3.INF
	if can_roll and rider:
		var trial := {"pos":next,"yaw":yaw,"pusher":c.pusher,"index":index}
		exit = _landing(trial,1.35,PI/2)
		can_roll = exit.is_finite()
	if not can_roll:
		if absf(c.speed)>=CRASH_SPEED:
			_crash(c,_nearby(next,index,1.55))
		c.speed = 0.0
		if driver:
			driver.velocity = Vector3.ZERO
		return
	c.pos = next
	c.yaw = yaw
	c.spin = fposmod(c.spin-c.speed*dt/0.155,TAU)
	_sync(index,c)
	if driver:
		driver.position = foot
		driver.velocity = heading*c.speed
	if rider:
		rider.position = next
		rider.state.trick.exit = exit

func tick(dt:float):
	for p in game.players.values():
		var seat:Dictionary = p.state.get("trick",{})
		if seat.get("kind")=="cart" and seat.role=="toss":
			var t := minf(seat.progress+dt/FLIGHT,1.0)
			seat.progress = t
			p.position = seat.start.lerp(seat.exit,t)+Vector3.UP*seat.height*(4*t*(1-t))
			if t>=1:
				leave(p)
	for i in game.clock.carts.size():
		var c:Dictionary = game.clock.carts[i]
		if c.has("burst"):
			c.burst.age += dt
			if c.burst.age>=1.15:
				c.erase("burst")
		if not c.pusher and is_zero_approx(c.speed):
			continue
		var steps := maxi(1,ceili(dt*RUN_SPEED/0.13))
		for _step in steps:
			_move(i,c,dt/steps)

func render(dt:float):
	for i in game.clock.carts.size():
		var c:Dictionary = game.clock.carts[i]
		if not game.link.host:
			_sync(i,c)
		_models[i].display(c,game,dt)
	for p in game.players.values():
		var seat:Dictionary = p.state.get("trick",{})
		if seat.get("kind")=="cart":
			_models[seat.index].pose(game,p,seat)
