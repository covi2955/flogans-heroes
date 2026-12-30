extends RefCounted
## The shaft key names the room below the opening. A zero key means walking.
## All traversal uses the pawn's collider, including alignment and stepping off.
const Terrain = preload("res://terrain.gd")
const ANCHOR := Vector3(0.30,0,0)
const RUNGS := Vector3(0.75,0,0)
const CLIMB_SPEED := 1.82
const ALIGN_SPEED := 3.45
const FOOT_GAP := 0.025
const HEADROOM := 1.82
const LIP_RANGE := 0.14
const LEDGE := 1.125
const EYE_HEIGHT := 1.61
const PEEK_HEIGHT := 0.24

var pawn
var _lift := 0.0

func _init(owner):
	pawn = owner

func active() -> bool:
	return pawn.state.ladder != Vector3i.ZERO

func reset():
	pawn.state.ladder = Vector3i.ZERO
	pawn.state.ladder_exit = Vector3.ZERO
	pawn.state.ladder_hold = false
	pawn.state.peeking = false
	_lift = 0.0

func _shaft(cell:Vector3i) -> Dictionary:
	return pawn.get_parent().terrain.cells.get(cell,{})

func _base(cell:Vector3i) -> Vector3:
	return Vector3(cell)*Terrain.CELL + ANCHOR + Vector3.UP*FOOT_GAP

func _limit(cell:Vector3i) -> float:
	var lip := (cell.y+1)*Terrain.CELL
	return lip+Terrain.ROOF-HEADROOM if _shaft(cell).get("hidden",false) else lip+FOOT_GAP

func at_top() -> bool:
	return active() and pawn.position.y >= _limit(pawn.state.ladder) - 0.02

func can_peek() -> bool:
	if not at_top() or pawn.state.ladder_exit != Vector3.ZERO:
		return false
	return _shaft(pawn.state.ladder).get("hidden",false)

func peek() -> bool:
	if not can_peek():
		return false
	pawn.state.peeking = true
	return true

func leave_peek():
	pawn.state.peeking = false

func blocks_cover(cell:Vector3i) -> bool:
	var offset:Vector3 = pawn.position - Vector3(cell + Vector3i.UP)*Terrain.CELL
	return (maxf(absf(offset.x),absf(offset.z)) < Terrain.SHAFT + 0.32
		and offset.y < -0.05 and offset.y+HEADROOM > Terrain.ROOF+0.01)

# Only the eyes clear the disguise. Keeping the capsule below the ceiling
# lets someone close the lid or release a peek without ejecting the pawn.
func camera_y(base_y:float,dt:float) -> float:
	if not active():
		_lift = 0.0
		return base_y
	var height:float = (pawn.state.ladder.y+1)*Terrain.CELL + PEEK_HEIGHT
	_lift = move_toward(_lift,1.0 if pawn.state.peeking else 0.0,dt*5.0)
	return lerpf(base_y,maxf(base_y,height),smoothstep(0,1,_lift))

func pose(dt:float):
	pawn.model.position.y = camera_y(pawn.position.y+EYE_HEIGHT,dt)-pawn.position.y-EYE_HEIGHT
	if not active() or pawn.state.ladder_exit != Vector3.ZERO:
		return
	var height:float = pawn.position.y - _base(pawn.state.ladder).y
	var up:bool = pawn.velocity.y >= 0
	var progress := clampf(height / Terrain.CELL,0,1)
	pawn.model.climb_pose(progress if up else 1.0-progress,up)

# R can intentionally grab the rungs from a ledge or step off at a landing.
func enter(cell:Vector3i) -> bool:
	if active():
		return _step_off(Vector3.FORWARD.rotated(Vector3.UP,pawn.yaw))
	var shaft = _shaft(cell)
	if not shaft.get("open",false):
		return false
	var local_pos:Vector3 = pawn.position - _base(cell)
	var upper := absf(local_pos.y-Terrain.CELL) <= 0.36
	if (upper and shaft.hidden) or (not upper and absf(local_pos.y)>0.36):
		return false
	if Vector2(local_pos.x,local_pos.z).length()>2.5:
		return false
	pawn.state.ladder = cell
	pawn.state.ladder_exit = Vector3.ZERO
	pawn.velocity = Vector3.ZERO
	return true

func _auto_grab(wish:Vector3) -> bool:
	if pawn.velocity.y>0.1:
		return false
	var cell := Vector3i((pawn.position/Terrain.CELL).round())
	var offset:Vector3 = pawn.position - Vector3(cell)*Terrain.CELL
	if absf(offset.y)>0.30:
		return false
	# Walking onto an opening catches the top rung instead of free falling.
	var below := cell + Vector3i.DOWN
	var hole := _shaft(below)
	if hole.get("open",false) and not hole.hidden and maxf(absf(offset.x),absf(offset.z)) < Terrain.SHAFT-0.13:
		if not enter(below):
			return false
		# Keep the W that brought us to the opening from immediately
		# walking back off the far edge. S is always free to descend.
		pawn.state.ladder_hold = pawn.axis.y < -0.1 and not _shaft(cell).get("open",false)
		return true
	# At the foot, require deliberate movement into the ladder on the east
	# wall. Merely walking past a shaft should not take over movement.
	if cell.y<0 and pawn.axis.y < -0.3 and _shaft(cell).get("open",false):
		var to_rungs := RUNGS-offset
		to_rungs.y = 0.0
		if to_rungs.length()<0.82 and wish.dot(to_rungs.normalized())>0.76:
			return enter(cell)
	return false

func _step_off(direction:Vector3) -> bool:
	var cell:Vector3i = pawn.state.ladder
	var bottom := _base(cell)
	var top := bottom + Vector3.UP*Terrain.CELL
	var floor_point:Vector3
	if absf(pawn.position.y-bottom.y) <= LIP_RANGE:
		floor_point = bottom
		var below := _shaft(cell+Vector3i.DOWN)
		if not below.get("open",false) or below.hidden:
			reset()
			return true
	elif absf(pawn.position.y-top.y) <= LIP_RANGE:
		floor_point = top
	else:
		return false
	# Choose a clear rim in the intended direction. A narrow rocky ledge
	# still gives the capsule enough room to stand beside another shaft.
	var best := -INF
	var dest := Vector3.ZERO
	for side in Terrain.DIRECTIONS:
		var end := floor_point-ANCHOR+Vector3(side)*LEDGE
		var score := Vector3(side).dot(direction)
		if score>best and not pawn.test_move(Transform3D(Basis.IDENTITY,floor_point),end-floor_point):
			dest = end
			best = score
	if best == -INF:
		return false
	pawn.state.ladder_exit = dest
	return true

func _toward(point:Vector3,speed:float,dt:float) -> bool:
	var start:Vector3 = pawn.position
	var motion := start.move_toward(point,speed*dt) - start
	if motion.length_squared()>0.0000001:
		var hit = pawn.move_and_collide(motion)
		if hit and start.distance_to(pawn.position)<0.0001:
			reset()
	pawn.velocity = (pawn.position-start)/dt
	return point.distance_to(pawn.position)<0.002

# Returns true while traversal handles motion instead of ordinary walking.
func walk(dt:float,wish:Vector3,predict:bool) -> bool:
	if not active() and not _auto_grab(wish):
		return false
	var cell:Vector3i = pawn.state.ladder
	var data := _shaft(cell)
	if not data.get("open",false):
		reset()
		return false
	if not data.hidden:
		leave_peek()
	var base := _base(cell)
	var limit := _limit(cell)
	var axis:Vector2 = pawn.axis if pawn.input_age<=0.35 else Vector2.ZERO
	var climb := -axis.y
	if pawn.state.ladder_hold:
		pawn.state.ladder_hold = climb > 0.1
		climb = minf(0,climb)
	var speed := CLIMB_SPEED * (0.5 if pawn.sneak else 1.0)
	if pawn.state.ladder_exit != Vector3.ZERO:
		var dest:Vector3 = pawn.state.ladder_exit
		if absf(pawn.position.y-dest.y)>0.002:
			_toward(Vector3(base.x,dest.y,base.z),speed,dt)
		elif _toward(dest,ALIGN_SPEED,dt):
			reset()
		return true
	var anchor := Vector3(base.x,clampf(pawn.position.y,base.y,limit),base.z)
	if anchor.distance_to(pawn.position)>0.002:
		_toward(anchor,ALIGN_SPEED,dt)
		return true
	if absf(axis.x)>0.4 and _step_off(wish):
		return true
	if climb<0:
		leave_peek()
	if climb>0 and at_top():
		if data.hidden:
			pawn.velocity = Vector3.ZERO
			return true
		if _shaft(cell+Vector3i.UP).get("open",false):
			pawn.state.ladder = cell + Vector3i.UP
		else:
			_step_off(wish)
		return true
	if climb<0 and pawn.position.y <= base.y+0.002:
		var below := _shaft(cell+Vector3i.DOWN)
		if below.get("open",false) and not below.hidden:
			pawn.state.ladder = cell + Vector3i.DOWN
		else:
			reset()
		return true
	var travel := climb * speed * dt
	if predict:
		var correction:float = pawn.correction.y * minf(8*dt,1)
		pawn.correction.y -= correction
		travel += correction
	anchor.y = clampf(pawn.position.y+travel,base.y,limit)
	_toward(anchor,speed+0.8,dt)
	return true
