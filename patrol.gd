extends RefCounted
## Patrols run on the host. Routes share the camp collision layout, but
## each guard remembers his own bribe, current investigation and search path.
const Band = preload("res://band.gd")
const FX = preload("res://guard_effects.gd")
const STUN_TIME := 12.0
const GUN_RANGE := 13.0
var fx = FX.new()
const Perception = preload("res://perception.gd")
var perception = Perception.new()
const Disguises = preload("res://disguises.gd")
const STARTLE_TIME := 0.55
const WARNING_TIME := 0.90
const RUN_SPEED := 7.15
const CATCH_RANGE := 1.18
const CLIMB_TIME := 1.3
const WHISTLE_TIME := 3.5
const LADDER_OFFSET := Vector3(0.35,0,0)
var game
const Kennel = preload("res://kennel.gd")
const ROSTER := ["Otto","Fritz","Pickles","Bruno","Ernst","Biscuit","Klaus","Pretzel"]
var security_tier := 0
var guards := []
var paths := []
const EDGE = preload("res://region.gd").EXTENT
const WALK_HEIGHT := 0.48
const WALK_RADIUS := 0.41
var grid := AStarGrid2D.new()
var _shafts: Array[Vector3i] = []
var routes := [
	[Vector2(4,0),Vector2(19,0),Vector2(19,-14),Vector2(0,-14),Vector2(0,0),Vector2(12,0),Vector2(12,-6),Vector2(14,-8),Vector2(12,0)],
	[Vector2(-18,-1),Vector2(-19,14),Vector2(0,14),Vector2(0,0),Vector2(-19,0),Vector2(-12,0),Vector2(-12,-6),Vector2(-10,-8),Vector2(-12,0)],
	[],  # Dogs follow their handlers instead of having a patrol route.
	[Vector2(-12,-58),Vector2(12,-58),Vector2(0,-59),Vector2(0,-74),Vector2(0,-59)],
	[Vector2(-3,12),Vector2(0,12),Vector2(0,3),Vector2(18,2),Vector2(19,14),Vector2(7,14),Vector2(4,2),Vector2(-3,2)],
	[],
	[Vector2(0,-14),Vector2(0,-2),Vector2(-19,-2),Vector2(-19,-14),Vector2(19,-14),Vector2(19,-2),Vector2(0,-2)],
	[]
]
var initialized := false
var sight_clock := 0.0
var _charged_this_scan := {}
var rng := RandomNumberGenerator.new()
# Per-guard memory keeps a single close inspection from becoming a roll every frame.
var inspections := {}
var wear_seen := {}
enum Level { CASUAL, CONCERNED, ALERT, ALARM }
const TITLES := ["CASUAL","CONCERNED","ALERT","ALARM"]
const COLORS := [Color("86ead4"),Color("ffda64"),Color("ff993f"),Color("ff6249")]

static func level(g) -> int:
	if g.phase=="recover" or (g.chase!="" and g.get("fence_chase",false)):
		return Level.ALERT
	if g.chase!="" or g.phase!="":
		return Level.ALARM
	if g.bribe>0 or g.alert<=0:
		return Level.CASUAL
	return Level.ALERT if g.checking else Level.CONCERNED

func setup(owner):
	game = owner
	perception.setup(owner)
	set_security(0)

func _new_guard(i:int) -> Dictionary:
	var slot := Kennel.DOG_SLOTS.find(i)
	var g := {"pos":Vector3.ZERO,"yaw":0.0,"shock":0.0,"bribe":0.0,
		"speed":0.0,"goal":1,"alert":0.0,"interest":Vector3.ZERO,"dog":slot>=0,
		"village":i==3,"survey":false,"checking":false,"label":ROSTER[i],"pause":0.0,"target":Vector3.ZERO,
		"repath":0.0,"sniff":0.0,"bounce":0.0,
		"phase":"","progress":0.0,"shaft":Vector3i.ZERO,
		"inspection":"","chase":"","chase_time":0.0,"suspect":""}
	if slot>=0:
		Kennel.settle(g,slot)
	else:
		var start:Vector2 = routes[i][0]
		g.pos = Vector3(start.x,0,start.y)
		g.called = false
		g.fetching = false
	return g

func set_security(tier:int):
	security_tier = clampi(tier,0,2)
	var size := 4+security_tier*2
	while guards.size()>size:
		guards.pop_back()
		paths.pop_back()
	while guards.size()<size:
		guards.append(_new_guard(guards.size()))
		paths.append([])

func restore(saved:Array):
	for i in guards.size():
		var entry := _new_guard(i)
		if i<saved.size():
			entry.merge(saved[i],true)
			if entry.dog and (not saved[i].has("duty") or entry.get("handler",-1)>=guards.size()):
				# A legacy dog may be roaming or assigned to a post no longer staffed.
				Kennel.settle(entry,Kennel.DOG_SLOTS.find(i))
		Band.leave(entry)
		entry.inspection = ""
		guards[i].clear()
		guards[i].merge(entry)
	perception.reset()
	inspections.clear()
	wear_seen.clear()
	invalidate_grid()

func invalidate_grid():
	# A demolished prop can become the site of the next shaft.
	initialized = false
	for i in guards.size():
		guards[i].repath = 0.0
		paths[i] = []

func build_grid():
	grid.region = Rect2i(-EDGE,-EDGE,EDGE*2+1,EDGE*2+1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region,false)
	var shape := SphereShape3D.new()
	shape.radius = WALK_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var space:PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for cell in _obstacle_cells():
		query.transform = Transform3D(Basis.IDENTITY,Vector3(cell.x,WALK_HEIGHT,cell.y))
		if not space.intersect_shape(query,1).is_empty():
			grid.set_point_solid(cell)
	initialized = true

# Only query the physics engine where an obstacle could touch the guard's
# probe. Keep the exact sphere test for rotated walls, trees and rubble.
func _obstacle_cells() -> Dictionary:
	var cells := {}
	for body:PhysicsBody3D in game.find_children("*","PhysicsBody3D",true,false):
		if (body.collision_layer & 1)==0:
			continue
		for owner in body.get_shape_owners():
			if body.is_shape_owner_disabled(owner):
				continue
			var pose := body.global_transform*body.shape_owner_get_transform(owner)
			for index in body.shape_owner_get_shape_count(owner):
				var shape := body.shape_owner_get_shape(owner,index)
				var size:Vector3
				if shape is BoxShape3D:
					size = shape.size
				elif shape is CylinderShape3D:
					size = Vector3(shape.radius*2,shape.height,shape.radius*2)
				elif shape is ConcavePolygonShape3D and body.get_parent()==game.terrain:
					# Flat terrain and cave collision never rise above the surface.
					continue
				else:
					# Future obstacle types must never create a gap in the grid.
					for x in range(-EDGE,EDGE+1):
						for z in range(-EDGE,EDGE+1):
							cells[Vector2i(x,z)] = true
					return cells
				var bounds := (pose*AABB(-size*0.5,size)).grow(WALK_RADIUS+0.01)
				if bounds.position.y>WALK_HEIGHT or bounds.end.y<WALK_HEIGHT:
					continue
				for x in range(maxi(-EDGE,ceili(bounds.position.x)),mini(EDGE,floori(bounds.end.x))+1):
					for z in range(maxi(-EDGE,ceili(bounds.position.z)),mini(EDGE,floori(bounds.end.z))+1):
						cells[Vector2i(x,z)] = true
	return cells

## Only the host resolves a hit. A prisoner can interrupt a pursuit or a raid,
## but does not erase a wanted notice by knocking down the pursuer.
static func unconscious(g) -> bool:
	return g.get("dizzy",0.0)>0.0

func _knock_down(g):
	Band.leave(g)
	_end_chase(g)
	dismiss(g)
	g.bribe = 0.0
	g.bounce = 0.0
	g.dizzy = STUN_TIME
	g.shock = 0.36
	g.phase = ""
	g.progress = 0.0
	inspections.erase(g.label)
	# A guard below the rim lands on the shaft floor. Keep the exit location,
	# not the pending order to demolish the tunnel.
	if g.pos.y < -0.1 and g.shaft!=Vector3i.ZERO:
		g.pos = game.center(g.shaft)+LADDER_OFFSET+Vector3.DOWN*game.terrain.CELL
	else:
		g.pos.y = 0.0
		g.shaft = Vector3i.ZERO

# The handler in a search party uses this same recovery path.
func recovering(g,dt:float) -> bool:
	if not unconscious(g) and g.phase!="recover":
		return false
	if unconscious(g):
		g.dizzy = maxf(0.0,g.dizzy-dt)
		if g.dizzy>0:
			return true
		if g.shaft!=Vector3i.ZERO:
			g.phase = "recover"
			return true
	if g.phase=="recover":
		g.progress = minf(1.0,g.progress+dt/CLIMB_TIME)
		if game.terrain.cells.get(g.shaft,{}).get("open",false) and g.progress<1:
			g.pos.y = (g.progress-1.0)*game.terrain.CELL
			g.yaw = -PI/2
			return true
		_end_raid(g)
	g.erase("dizzy")
	investigate(g,g.pos,true)
	game.tell(g.label+" is back on his feet and on alert!","ping")
	return true

static func _aim(p) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)

static func _eye(p) -> Vector3:
	return p.position+Vector3.UP*(1.18 if p.sneak else 1.61)

func _hit(a:Vector3,b:Vector3) -> Dictionary:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

# A short-lived host timeline travels in the existing clock snapshot. Spawn
# effects by serial number so simultaneous throws from two friends stay distinct.
func _event(kind:String,points:PackedVector3Array):
	if not game.clock.has("antics"):
		game.clock.antics = []
	game.clock.next_antic = game.clock.get("next_antic",0)+1
	game.clock.antics.append({"id":game.clock.next_antic,"kind":kind,"path":points,"age":0.0})

func fire(id:int,p,slot:int):
	if slot not in [0,1] or p.state.hands[slot]!="gun":
		return
	var eye := _eye(p)
	var end := eye+_aim(p)*GUN_RANGE
	var obstruction := _hit(eye,end)
	if not obstruction.is_empty():
		end = obstruction.position
	var nearest:float = eye.distance_to(end)
	var selected := {}
	var candidates := guards.duplicate()
	if not game.search.data.is_empty():
		candidates.append(game.search.data.handler)
	candidates.append_array(game.clock.get("rescue",{}).get("hunters",[]))
	# A vertical capsule covers the head and torso even during the chase.
	for g in candidates:
		if g.dog or unconscious(g):
			continue
		var pair := Geometry3D.get_closest_points_between_segments(eye,end,g.pos+Vector3.UP*0.32,g.pos+Vector3.UP*1.66)
		var distance := eye.distance_to(pair[0])
		if distance>=nearest or pair[0].distance_to(pair[1])>0.37 or not game.clear_line(eye,pair[1]):
			continue
		nearest = distance
		selected = g
	p.state.busy = 0.82
	if not selected.is_empty():
		_knock_down(selected)
		game.tell("%s is seeing stars!  %ds" % [selected.label,int(STUN_TIME)],"boing")
	else:
		game.tell("Pop! Missed.","boing",id)
	noise(p.position,12.0)
	var muzzle := eye+Vector3(-0.22 if slot==0 else 0.22,-0.2,-0.35).rotated(Vector3.UP,p.yaw)
	_event("pop",PackedVector3Array([muzzle,eye+_aim(p)*nearest]))

func distract(id:int,p,slot:int):
	if slot not in [0,1] or p.state.hands[slot]!="charge":
		return
	# Trace a cartoon toss against actual camp geometry, including tunnel
	# ceilings. A wall blocks the toss and the prop falls to the floor there.
	var point := _eye(p)
	var path := PackedVector3Array([point])
	var velocity := _aim(p)*10.0+Vector3.UP*3.5
	for i in 35:
		velocity.y -= 17.0*FX.STEP
		var next := point+velocity*FX.STEP
		var hit := _hit(point,next)
		if not hit.is_empty():
			next = hit.position+hit.normal*0.09
			if hit.normal.y>0.55:
				path.append(next)
				break
			velocity = Vector3.DOWN
		path.append(next)
		point = next
	game.inventory.take(p,slot)
	p.state.busy = 0.6
	_event("charge",path)
	game.tell("Distraction away!","ping",id)

func _tick_events(dt:float):
	if not game.clock.has("antics"):
		return
	var events:Array = game.clock.antics
	for i in range(events.size()-1,-1,-1):
		var event:Dictionary = events[i]
		var previous:float = event.age
		event.age += dt
		var delay := FX.delay(event)
		if event.kind=="charge" and previous<delay and event.age>=delay:
			noise(event.path[-1],28.0)
			game.tell("KABOOM! A little diversion.","collapse")
		if event.age>=delay+FX.duration(event):
			events.remove_at(i)
	if events.is_empty():
		game.clock.erase("antics")

# Freeze the current assignment without clearing its destination, suspect,
# bribe or progress. The host's view cone follows the officer's new facing.
func face_blast(g:Dictionary) -> bool:
	var look := FX.reaction(game.clock,g)
	if look.is_empty():
		return false
	g.yaw = look.yaw
	g.speed = 0.
	return true

# Take precedence over whistles, clapping and climbing for this beat.
func animate_blast(model:Node3D,g:Dictionary,dt:float) -> bool:
	var look := FX.reaction(game.clock,g)
	if look.is_empty():
		return false
	model.rotation.y = lerp_angle(model.rotation.y,look.yaw,1.-exp(-dt*12.))
	model.animate(dt,0.,look.age<FX.REACTION_TIME-.24,0.,false,"")
	model.worried_pose(look.age,FX.REACTION_TIME)
	return true

func render_effects(dt:float):
	for i in guards.size():
		if guards[i].dog:
			continue
		if unconscious(guards[i]):
			game.guard_labels[i].hide()
		fx.pose(game.guard_models[i],guards[i],dt,STUN_TIME)
	fx.render(game,dt)

# Music narrows the same field of view for prisoners, theft, damage and shafts.
# Close witnesses can still see someone beside them, even outside the cone.
func _in_view(g,delta:Vector3,distance:float,check_close:bool) -> bool:
	var focus := Band.attention(g)
	var reach := minf(distance,maxf(2.0,distance*focus))
	if delta.length()>reach:
		return false
	if g.dog or (check_close and delta.length()<=2.0):
		return true
	var facing := Vector3.FORWARD.rotated(Vector3.UP,g.yaw)
	return delta.normalized().dot(facing)>=0.43+0.5*(1.0-focus)

func visible(g, pos:Vector3, distance:float, on_ground:=false) -> bool:
	if g.get("duty","escort")!="escort":
		return false
	if unconscious(g) or g.bribe > 0 or pos.y < -0.7 or g.pos.y < -0.1:
		return false
	if not _in_view(g,pos-g.pos,distance,true):
		return false
	var up = Vector3.UP * (0.58 if g.dog else 1.48)
	return game.clear_line(g.pos + up,pos + (Vector3.UP*0.12 if on_ground else up))

static func in_village(pos:Vector3) -> bool:
	return pos.z<=-50 and pos.z>=-80 and absf(pos.x)<=22

func on_beat(g,pos:Vector3) -> bool:
	return in_village(pos) if g.village else game.inside(pos)

# Shared with the personal risk display. A roll call overrides curfew, even
# when the last arrival immediately ends the call and starts the walk back.
func curfew_applies(p) -> bool:
	return (game.clock.time>=1260 and game.clock.phase=="FREE" and p.state.duty<=0
		and p.position.y>=-0.7 and game.inside(p.position) and not game.in_barracks(p.position))

func return_time(p) -> float:
	return maxf(game.clock.grace,p.state.get("released_until",0.0)-game.clock.elapsed)

func breaking_curfew(p) -> bool:
	return curfew_applies(p) and return_time(p)<=0

func visibly_drunk(p) -> bool:
	return p.state.drunk>30 and not (game.at_roll_call(p)
		and (game.clock.phase!="FREE" or game.clock.grace>0))

func restricted_area(pos:Vector3) -> String:
	if game.office_restricted(pos):
		return "Commandant’s office"
	if game.world.in_bunker(pos):
		return "Ammunition bunker"
	return ""

func dismiss(g):
	g.inspection = ""
	g.survey = false
	g.checking = false
	g.alert = 0.0
	g.repath = 0.0
	g.pause = 0.0
	g.shock = 0.0

func investigate(g,pos:Vector3,serious:=false):
	if unconscious(g) or g.chase!="" or g.phase!="" or g.bribe>0:
		return
	if serious and not g.dog and level(g)<Level.ALERT:
		game.security.alert()
	Band.leave(g)
	g.inspection = ""
	g.checking = serious
	g.alert = 14.0
	g.interest = Vector3(pos.x,0,pos.z)
	g.repath = 0.0
	g.pause = 0.0
	g.shock = 1.4
	g.survey = true

func noise(pos:Vector3, radius:float):
	for g in guards:
		if not g.dog and on_beat(g,pos) and g.pos.distance_to(pos) < radius and level(g)<=Level.CONCERNED:
			investigate(g,pos)

func _end_chase(g):
	g.chase = ""
	g.erase("fence_chase")
	g.suspect = ""
	g.chase_time = 0.0
	g.speed = 0.0
	g.repath = 0.0

# A stationary officer calls in a patrol for the chase.
func report(p,reason:String,offense:String):
	if p.state.wanted or p.state.capture>0 or p.state.jail>0:
		return
	game.sound_alarm()
	p.state.wanted = true
	p.state.wanted_for = offense
	var nearest = null
	for g in guards:
		if unconscious(g) or g.dog or g.bribe>0 or g.chase!="" or g.phase!="" or not on_beat(g,p.position):
			continue
		if nearest==null or g.pos.distance_to(p.position)<nearest.pos.distance_to(p.position):
			nearest = g
	if nearest!=null:
		_accuse(nearest,p)
	game.tell(reason,"whistle")

func spot_lift(p,point:Vector3) -> bool:
	var seen := false
	for watcher in guards:
		# The sentry can see the outside face of the north fence from
		# the road. Normal patrol boundaries must not hide that last metre.
		if watcher.phase!="" or not visible(watcher,point,7.0 if watcher.dog else 12.0):
			continue
		var guard:Dictionary = watcher
		if watcher.dog:
			if watcher.handler<0:
				continue
			guard = guards[watcher.handler]
			if guard.bribe>0 or unconscious(guard) or guard.phase!="":
				continue
			game.tell(watcher.label+" barked at the fence!","bark")
		p.state.seen = true
		seen = true
		if guard.chase=="":
			_accuse(guard,p,true,"Lifting the fence")
	return seen

func _accuse(g,p,fence_alert:=false,offense:="Earlier offense"):
	if unconscious(g) or p.state.jail>0 or p.state.capture>0 or g.dog or g.bribe>0:
		return
	# Keep the first identification through subsequent sightings and roll call.
	if not p.state.wanted:
		p.state.wanted_for = offense
	if fence_alert and not p.state.wanted:
		game.security.alert()
		p.state.fence_wanted = true
	elif not fence_alert and (not p.state.wanted or p.state.has("fence_wanted")):
		p.state.erase("fence_wanted")
		game.sound_alarm()
	p.state.wanted = true
	if g.chase!="" or g.phase!="":
		return
	g.inspection = ""
	Band.leave(g)
	g.fence_chase = p.state.get("fence_wanted",false)
	g.chase = "startle"
	g.suspect = p.state.name
	g.chase_time = 0.0
	g.pause = 0.0
	g.speed = 0.0
	g.shock = STARTLE_TIME + WARNING_TIME
	g.repath = 0.0
	g.interest = p.position
	var line := "%s caught %s lifting the fence!" if g.fence_chase else "%s spotted %s!"
	game.tell(line % [g.label,g.suspect],"boing")

func _chase(i:int,dt:float,inspect:bool):
	var g = guards[i]
	var p = null
	# Call signs are unique on a host and survive a save/reconnect, peer IDs do not.
	for other in game.players.values():
		if other.state.name==g.suspect:
			p = other
			break
	if p==null or not p.state.wanted or p.state.jail>0 or p.state.capture>0:
		_end_chase(g)
		return
	g.chase_time += dt
	var delta = p.position - g.pos
	if g.chase!="run":
		if absf(delta.x)+absf(delta.z)>0.01:
			g.yaw = atan2(-delta.x,-delta.z)
		if g.chase=="startle" and g.chase_time>=STARTLE_TIME:
			g.chase = "whistle"
			g.chase_time = 0.0
			game.tell(g.label+" blows the whistle!","whistle")
		elif g.chase=="whistle" and g.chase_time>=WARNING_TIME:
			g.chase = "run"
			g.chase_time = 0.0
			g.shock = 0.0
		return
	# Follow the target across the yard. Below ground the last surface
	# position is all a guard knows. Investigate an entrance by sight.
	var same_side:bool = g.get("fence_chase",false) and game.inside(g.pos)==game.inside(p.position)
	if p.position.y >= -0.55 and (on_beat(g,p.position) or same_side):
		g.interest = Vector3(p.position.x,0,p.position.z)
	elif inspect:
		_inspect_shafts(g)
		if g.phase!="":
			_end_chase(g)
			return
	_advance(i,dt)
	if p.position.y >= -0.55 and visible(g,p.position,CATCH_RANGE):
		game.punish(p,"Caught by "+g.label)
		_end_chase(g)

func witnesses(g,p) -> bool:
	return visible(g,p.position,7 if g.dog else 12)

func stop_theft(p,offense:="Witnessed theft") -> bool:
	# Check at interaction time, independently of the last HUD sight sample.
	var witnessed = false
	for g in guards:
		if not witnesses(g,p):
			continue
		if g.dog:
			if g.sniff<=0:
				g.sniff = 3.0
				g.shock = 2.2
				game.raise_alarm(20)
				game.tell(g.label+" saw the heist!","bark")
				noise(p.position,12)
		else:
			_accuse(g,p,false,offense)
			witnessed = true
	return witnessed

func crime(p, amount:float):
	if not game.inside(p.position):
		return
	# Each witness reacts, but one scatter only counts once.
	var witnessed := false
	var barked := false
	for g in guards:
		if g.chase!="" or not visible(g,p.position,7 if g.dog else 12):
			continue
		Band.leave(g)
		g.shock = 2.2
		g.checking = true
		g.interest = p.position
		g.alert = 9.0
		if g.dog:
			barked = true
			game.tell(g.label+" has a very big mouth.","bark")
			continue
		if not witnessed:
			witnessed = true
			game.security.alert()
			p.state.heat = minf(100,p.state.heat+amount)
			game.raise_alarm(amount)
		if p.state.heat>=90 or g.pos.distance_to(p.position)<2.5:
			_accuse(g,p,false,"Scattering soil")
	if barked and not witnessed:
		game.raise_alarm(amount*0.6)
	if witnessed or barked:
		p.state.soil_seen_until = game.clock.elapsed+3.0

func _nearest(point:Vector3):
	var center = Vector2i(clampi(roundi(point.x),-EDGE,EDGE),clampi(roundi(point.z),-EDGE,EDGE))
	if not grid.is_point_solid(center):
		return center
	var best = center
	var distance = INF
	for x in range(-2,3):
		for z in range(-2,3):
			var c = center + Vector2i(x,z)
			if grid.is_in_boundsv(c) and not grid.is_point_solid(c) and center.distance_squared_to(c)<distance:
				distance = center.distance_squared_to(c)
				best = c
	return best

func _route_to(i:int,dest:Vector3,period:float):
	var g:Dictionary = guards[i]
	if g.repath<=0 or dest.distance_to(g.target)>1.5:
		g.target = dest
		g.repath = period
		paths[i] = grid.get_id_path(_nearest(g.pos),_nearest(dest),true)
		if paths[i].size()>1:
			paths[i].pop_front()

func _step(i:int,dt:float,speed:float):
	var g:Dictionary = guards[i]
	var path = paths[i]
	var next := Vector3(path[0].x,0,path[0].y)
	var dir:Vector3 = next-g.pos
	g.yaw = atan2(-dir.x,-dir.z)
	g.speed = speed
	g.pos = g.pos.move_toward(next,g.speed*dt)
	if g.pos.distance_to(next)<0.04:
		path.pop_front()

func follow(i:int,dest:Vector3,dt:float,speed:float,reach:float) -> bool:
	var g:Dictionary = guards[i]
	g.speed = 0.0
	if g.pos.distance_to(dest)<=reach:
		return true
	_route_to(i,dest,0.3)
	if not paths[i].is_empty():
		_step(i,dt,speed)
	return false

func _advance(i:int,dt:float):
	var g = guards[i]
	var route = routes[i]
	var goal = route[g.goal]
	var dest = Vector3(goal.x,0,goal.y)
	var search = not g.village and game.clock.phase == "SEARCH" and g.bribe <= 0
	var running = g.chase=="run"
	if running:
		dest = g.interest
	elif g.phase=="approach":
		dest = game.center(g.shaft)
	elif search:
		var candidates = []
		for cell in _shafts:
			var hole:Dictionary = game.terrain.cells.get(cell,{})
			if hole.is_empty() or hole.hidden:
				continue
			var point = game.center(cell)
			if game.inside(point) and not claimed(cell):
				candidates.append(point)
		if not candidates.is_empty():
			dest = candidates[i % candidates.size()]
		elif g.alert > 0:
			dest = g.interest
	elif g.alert > 0:
		dest = g.interest
	dest.y = 0
	_route_to(i,dest,0.20 if running else 1.2)
	var path = paths[i]
	g.speed = 0.0
	if g.pause > 0:
		return
	if g.inspection!="" and g.pos.distance_to(dest)<1.3:
		var look:Vector3 = dest-g.pos
		if look.length_squared()>0.001:
			g.yaw = atan2(-look.x,-look.z)
		return
	if path.is_empty() or g.pos.distance_to(dest) < 0.43:
		if g.survey and g.alert>0 and g.phase=="" and not running:
			g.alert = minf(3.5,g.alert)
			g.yaw = wrapf(g.yaw+dt*TAU/3.5,-PI,PI)
			return
		if g.alert <= 0 and g.phase=="" and not running:
			g.goal = (g.goal+1)%route.size()
			g.pause = 0.55
		return
	var speed := 2.65 if search or g.alert>0 else 1.6
	_step(i,dt,RUN_SPEED if running else speed)

func claimed(cell:Vector3i) -> bool:
	if game.search.claimed(cell):
		return true
	for g in guards:
		if g.phase not in ["","recover"] and g.shaft==cell:
			return true
	return false

# Three opportunities per pass at most: a seam up close, motion in the
# periphery, then direct eye contact. A better finish lowers every chance.
static func discovery_chance(tier:int, risk:int) -> float:
	var exposure = 1.0 - Disguises.rating(tier)/100.0
	match risk:
		1: return exposure*0.22
		2: return exposure*0.36
		3: return 0.52 + exposure*0.78
	return 0.0

func _recognize(g,cell:Vector3i,h:Dictionary,prior:Dictionary,current:Dictionary) -> bool:
	if g.dog:
		return false
	var delta = game.center(cell)-g.pos
	var distance = delta.length()
	var risk = 1 if distance<=(3.0 if game.clock.phase=="SEARCH" else 2.15) else 0
	for p in game.players.values():
		if p.state.peeking and p.state.ladder==cell:
			var direct = distance < 0.75 or delta.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,g.yaw))>0.94
			risk = 3 if direct else 2
			break
	if risk==0:
		return false
	current[cell] = maxi(risk,prior.get(cell,0))
	if prior.get(cell,0)>=risk:
		return false
	var chance := discovery_chance(h.get("disguise",1),risk)
	if game.clock.phase=="SEARCH":
		chance *= 1.75
	return rng.randf()<chance

func _inspect_shafts(g):
	var nearest = Vector3i.ZERO
	var reach = 4.0 if g.dog else (11.0 if game.clock.phase=="SEARCH" else 7.0)
	var closest = INF
	var prior = inspections.get(g.label,{})
	var current = {}
	for cell in _shafts:
		var h:Dictionary = game.terrain.cells.get(cell,{})
		if h.is_empty() or claimed(cell):
			continue
		var pos = game.center(cell)
		if not on_beat(g,pos) or not visible(g,pos,reach,true):
			continue
		if h.hidden and not _recognize(g,cell,h,prior,current):
			continue
		var distance = g.pos.distance_to(pos)
		if distance < closest:
			nearest = cell
			closest = distance
	inspections[g.label] = current
	if nearest==Vector3i.ZERO:
		return
	g.shock = 2.0
	if g.dog:
		if g.sniff<=0:
			g.sniff = 6.0
			game.raise_alarm(18)
			game.tell(g.label+" is barking at an open shaft!","bark")
			noise(game.center(nearest),16)
		return
	if game.terrain.cells[nearest].hidden:
		game.terrain.cover(nearest,false)
		game.dirty = true
	game.sound_alarm()
	g.inspection = ""
	g.shaft = nearest
	Band.leave(g)
	g.phase = "approach"
	g.pause = 0.0
	g.repath = 0.0
	g.progress = 0.0
	g.interest = game.center(nearest)
	g.alert = 8.0
	game.raise_alarm(18)
	game.tell(g.label+" spotted a shaft! Seal your bulkheads!","alarm")

func _end_raid(g):
	g.pos.y = 0
	g.phase = ""
	g.shaft = Vector3i.ZERO
	g.progress = 0.0
	g.speed = 0.0
	g.pause = 1.0
	g.alert = 0.0
	g.repath = 0.0

func _face_passage(g):
	for side in game.terrain.DIRECTIONS:
		var cell = g.shaft + side
		if game.terrain.cells.has(cell) and not game.tunnels.doors.get(g.shaft+cell,false):
			return atan2(-side.x,-side.z)
	return PI / 2

func _raid(i:int,dt:float):
	var g = guards[i]
	if g.phase=="approach" and game.terrain.cells.get(g.shaft,{}).get("open",false) and g.pos.distance_to(game.center(g.shaft))>1.1:
		_advance(i,dt)
		return
	raid_step(g,dt)

func raid_step(g,dt:float):
	if unconscious(g) or g.phase=="recover":
		return
	var cell = g.shaft
	if not game.terrain.cells.get(cell,{}).get("open",false):
		_end_raid(g)
		return
	var ladder = game.center(cell) + LADDER_OFFSET
	if g.phase=="approach":
		g.pos = g.pos.move_toward(ladder,2.65*dt)
		g.yaw = -PI/2
		if g.pos.distance_to(ladder)<0.02:
			g.speed = 0.0
			g.phase = "descend"
		return
	var previous = g.progress
	g.progress = minf(1.0,previous + dt / (WHISTLE_TIME if g.phase=="whistle" else CLIMB_TIME))
	if g.phase=="whistle":
		if previous<0.5 and g.progress>=0.5:
			game.tell("Last warning! Shut the bulkheads!","whistle")
		if g.progress>=1.0:
			g.phase = "retreat"
			g.yaw = -PI/2
			g.progress = 0.0
		return
	var depth = g.progress if g.phase=="descend" else 1.0-g.progress
	g.pos = ladder + Vector3.DOWN * game.terrain.CELL * depth
	if g.progress<1.0:
		return
	if g.phase=="descend":
		g.phase = "whistle"
		g.progress = 0.0
		g.yaw = _face_passage(g)
		g.shock = WHISTLE_TIME
		game.tell(g.label+" is inside! Seal every route or get out!","whistle")
	else:
		_end_raid(g)
		game.demolish(cell)

func raid_warning(extra := []) -> String:
	var soonest = INF
	var warning = ""
	for g in guards + extra:
		if g.phase in ["","recover"]:
			continue
		if g.phase=="approach":
			if warning=="":
				warning = g.label.to_upper()+" FOUND A SHAFT   /   Seal bulkheads!"
			continue
		var left = (1.0-g.progress)*CLIMB_TIME
		if g.phase=="descend":
			left += WHISTLE_TIME + CLIMB_TIME
		elif g.phase=="whistle":
			left = (1.0-g.progress)*WHISTLE_TIME + CLIMB_TIME
		if left<soonest:
			soonest = left
			warning = "RAID   /   Collapse in %.1fs   •   Seal bulkheads!" % left
	return warning

func _check_damage(g):
	if g.dog or g.village or level(g)!=Level.CASUAL:
		return
	var seen = wear_seen.get(g.label,{})
	for id in game.damage:
		if seen.get(id,0)>=game.damage[id] or not game.world.props.has(id):
			continue
		var pos:Vector3 = game.world.props[id].pos
		var delta:Vector3 = pos-g.pos
		if not _in_view(g,delta,7.0,false):
			continue
		if game.world.can_reach(id,g.pos+Vector3.UP*1.48):
			seen[id] = game.damage[id]
			wear_seen[g.label] = seen
			investigate(g,pos)
			game.raise_alarm(4)
			return

func _check_hands(g,p):
	var items := []
	var result := perception.observe(g,p,level(g),items)
	if g.inspection==p.state.name and perception.inspecting(g):
		g.interest = Vector3(p.position.x,0,p.position.z)
		g.alert = maxf(g.alert,3.5)
	if result==Perception.Result.NONE:
		return
	if g.dog:
		if g.sniff<=0:
			g.sniff = 4.0
			game.tell(g.label+" smells trouble.","bark")
			game.raise_alarm(4)
			investigate(g,p.position)
	elif result==Perception.Result.RECOGNIZED:
		var offense:String = game.inventory.NAMES[items[0]]+" spotted" if items.size()==1 else "Two suspicious items"
		_accuse(g,p,false,offense)
	elif result==Perception.Result.HALT and g.inspection=="":
		investigate(g,p.position,true)
		g.inspection = p.state.name
		game.raise_alarm(8)
		game.tell("%s calls out to %s! Halt! Show your hands!" % [g.label,p.state.name],"boing")
	elif level(g)==Level.CASUAL:
		investigate(g,p.position)
		game.raise_alarm(3)
		game.tell(g.label+" caught a glimpse of something.","ping",game.players.find_key(p))

func _observe(g,p):
	var s = p.state
	var kind:String = s.get("trick",{}).get("kind","")
	if kind=="cart" and game.carts.concealed(p,g):
		return
	if kind=="coat" and game.coat.concealed(p,g):
		return
	if game.Wardrobe.blends(self,g,p):
		return
	s.seen = true
	var distance:float = p.position.distance_to(g.pos)
	var offense := restricted_area(p.position)
	if offense=="" and kind=="vehicle":
		offense = "Stolen vehicle"
	if not g.dog and (s.wanted or offense!=""):
		_accuse(g,p,s.get("fence_wanted",false) and offense=="",offense)
		return
	var curfew := breaking_curfew(p)
	var obvious := visibly_drunk(p) or curfew
	var casual:bool = not obvious and game.Casual.observe(self,g,p)
	# A distant silhouette can blend in. Close inspection reveals the uniform.
	if g.village:
		if distance<3.5 or (s.emote=="" and distance<7.0):
			_accuse(g,p,false,"Prisoner in village")
			return
		if s.emote=="" and not g.checking:
			investigate(g,p.position,true)
	if not casual:
		_check_hands(g,p)
	# Heat can worsen a current offense. It is never evidence on its own.
	if g.chase!="" or not obvious:
		return
	if not g.checking:
		investigate(g,p.position,true)
	g.alert = maxf(g.alert,3.0)
	g.interest = p.position
	if not _charged_this_scan.has(p):
		_charged_this_scan[p] = true
		game.raise_alarm(1.6)
		s.heat = minf(100,s.heat+1.3)
	if g.dog and g.sniff<=0:
		g.sniff = 4.0
		game.tell(g.label+" smells trouble.","bark")
	if not g.dog and distance<2 and s.heat>60:
		_accuse(g,p,false,"Out past curfew" if curfew else "Visibly drunk")

func tick(dt:float):
	_tick_events(dt)
	if not initialized:
		build_grid()
	sight_clock -= dt
	var inspect = sight_clock <= 0
	perception.tick(dt,inspect)
	# Share the surface scan across patrols. Cover, claims and even the
	# existence of a shaft can change as earlier guards act this tick.
	if inspect or game.clock.phase=="SEARCH":
		_shafts.clear()
		for cell:Vector3i in game.terrain.cells:
			if cell.y==-1 and game.terrain.cells[cell].open:
				_shafts.append(cell)
	if inspect:
		sight_clock = 0.2
		_charged_this_scan.clear()
		for p in game.players.values():
			p.state.seen = false
			p.state.erase("hand_glance")
	Kennel.dispatch(self)
	for i in guards.size():
		var g = guards[i]
		for key in ["shock","alert","bribe","pause","repath","sniff","bounce"]:
			g[key] = maxf(0,g[key] - dt)
		if face_blast(g):
			continue
		var listening := false
		if not g.dog:
			listening = game.band.listen(i,dt)
		if recovering(g,dt):
			continue
		if g.dog and g.bribe>0:
			g.speed = 0.0
			g.sniff = 0.0
			g.repath = 0.0
			g.alert = 0.0
			g.survey = false
			g.checking = false
			continue
		if g.alert<=0 or g.bribe>0:
			g.inspection = ""
			g.survey = false
			g.checking = false
		if g.chase!="":
			_chase(i,dt,inspect)
			continue
		if g.phase!="":
			_raid(i,dt)
			continue
		if g.dog:
			if not Kennel.walk(self,i,dt):
				continue
		elif g.fetching:
			Kennel.fetch(self,i,dt)
		elif not listening:
			_advance(i,dt)
		if not inspect or g.bribe > 0:
			continue
		for p in game.players.values():
			if p.state.jail>0 or p.state.capture>0 or p.state.peeking or not p.state.fence.is_empty() or not on_beat(g,p.position):
				continue
			var reach = (5.0 if g.dog else 11.0) * (0.65 if p.sneak else 1.0)
			if game.clock.has("inspection") and not g.dog and not g.village:
				reach *= 1.15
			if not visible(g,p.position,reach):
				continue
			_observe(g,p)
			if g.chase!="":
				break
		if g.inspection!="" and not perception.inspecting(g):
			# The prisoner stepped behind cover or dropped the item. Check
			# the last sighting briefly instead of tracking through walls.
			g.inspection = ""
			g.checking = false
			g.alert = minf(g.alert,3.5)
		if g.phase=="" and g.chase=="":
			_check_damage(g)
			game.intel.inspect_mast(g)
			_inspect_shafts(g)
