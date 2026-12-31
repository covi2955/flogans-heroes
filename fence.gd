extends RefCounted
## One prisoner can lift a bay at a time. The fence stays solid for everyone
## walking normally. Only the host moves the lifter along a checked short path.
const LIFT_SECONDS := 2.25
const CRAWL_SECONDS := 1.2
const REACH := 1.35
const INSIDE_GAP := 0.56
const OUTSIDE_GAP := 0.72
const END_GAP := 0.90
const PANEL_WIDTH := 3.0
const SIDES := [Vector3(0,0,-18),Vector3(0,0,18),Vector3(-24,0,0),Vector3(24,0,0)]
var game
var raised := {}

func _init(camp):
	game = camp

func target(p) -> Dictionary:
	# A remote request can arrive on the last step of a landing, before
	# move_and_slide has cleared the small residual downward velocity.
	var landing:bool = p.position.y<=0.03 and p.velocity.y>=-1.2 and p.velocity.y<0
	if absf(p.position.y)>0.12 or (absf(p.velocity.y)>0.5 and not landing) or p.ladder.active() or p.tilt>0.65:
		return {}
	var front := Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	for side in SIDES:
		var outward:Vector3 = side.normalized()
		var distance:float = (side-p.position).dot(outward)
		if absf(distance)>REACH or absf(distance)<0.40:
			continue
		var direction := outward*signf(distance)
		if front.dot(direction)<0.74:
			continue
		var tangent := outward.cross(Vector3.UP)
		var offset:float = p.position.dot(tangent)
		if absf(offset)>=(24 if side.x==0 else 18):
			continue
		if side.z==-18 and absf(offset)<3:
			if game.world.gate_open:
				return {}
			return {"problem":"Gate locked   /   Try the fence beside it"}
		var middle := (floorf(offset/PANEL_WIDTH)+0.5)*PANEL_WIDTH
		if absf(offset-middle)>1.0:
			return {"problem":"Move between the fence posts"}
		var center:Vector3 = side+tangent*middle
		var point:Vector3 = side+tangent*offset+Vector3.UP*0.025
		return {"center":center,"direction":direction,"start":point-direction*(INSIDE_GAP if distance>0 else OUTSIDE_GAP),
			"end":point+direction*END_GAP,"origin":p.position,"lift":0.0,"crossing":0.0}
	return {}

func _blocked(p,move:Dictionary) -> bool:
	# Make sure the player can stand up at both ends. This also rejects
	# blocked approaches behind the kennel and exits into scenery.
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.78
	query.shape = shape
	query.collision_mask = 1
	var space = game.get_world_3d().direct_space_state
	for foot in [move.start,move.end]:
		query.transform = Transform3D(Basis.IDENTITY,foot+Vector3.UP*0.90)
		if not space.intersect_shape(query,1).is_empty():
			return true
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*0.1,foot+Vector3.DOWN*0.2,1)).is_empty():
			return true
	return p.test_move(p.global_transform,move.start-p.position)

func start(id:int,p):
	var move := target(p)
	if move.is_empty():
		return
	if move.has("problem"):
		game.tell(move.problem,"error",id)
		return
	for other in game.players.values():
		if other.state.fence.get("center")==move.center:
			game.tell("That panel is already in use.","error",id)
			return
	if _blocked(p,move):
		game.tell("No room to squeeze through. Try another panel.","error",id)
		return
	p.velocity = Vector3.ZERO
	p.state.fence = move
	# A witnessed tap counts even if release arrives in the same network frame.
	tick(p,0.0)

func release(p):
	if not p.state.fence.is_empty() and p.state.fence.lift<1.0:
		p.state.fence = {}

func tick(p,dt:float):
	var move:Dictionary = p.state.fence
	# Test the visible end of the moving panel even while the pawn's centre
	# is inside the fence collider. A witness can interrupt a late attempt.
	if not move.has("retreat"):
		var near:Vector3 = p.position if move.lift<1 else move.start
		if game.patrol.spot_lift(p,near):
			if move.crossing<=0:
				p.state.fence = {}
				return
			move.retreat = true
		elif move.crossing>0.45 and game.patrol.spot_lift(p,move.end):
			move.retreat = false
	if move.lift<1:
		move.lift = minf(1.0,move.lift+dt/LIFT_SECONDS)
		if is_equal_approx(move.lift,1.0):
			move.lift = 1.0
		p.position = move.origin.lerp(move.start,smoothstep(0.0,0.18,move.lift))
		if move.lift>=1:
			game.tell("Under you go!","wood",game.players.find_key(p))
		return
	var back:bool = move.get("retreat",false)
	move.crossing = move_toward(move.crossing,0.0 if back else 1.0,dt/(0.40 if back else CRAWL_SECONDS))
	if is_equal_approx(move.crossing,1.0):
		move.crossing = 1.0
	p.position = move.start.lerp(move.end,move.crossing)
	if move.crossing>=1.0 or (back and move.crossing<=0):
		p.state.fence = {}

func render(dt:float):
	var targets := {}
	for p in game.players.values():
		var move:Dictionary = p.state.fence
		if not move.is_empty():
			targets[move.center] = move.lift
			raised[move.center] = move.lift
	for center in raised.keys():
		if not targets.has(center):
			raised[center] = move_toward(raised[center],0.0,dt*4.5)
		game.world.set_fence_lift(center,raised[center])
		if raised[center]<=0:
			raised.erase(center)
