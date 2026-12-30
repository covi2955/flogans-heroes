extends RefCounted
## Patrols run on the host. Routes share the camp collision layout, but
## each guard remembers his own bribe, current investigation and search path.
var game
var guards := []
var paths := []
var grid := AStarGrid2D.new()
var routes := [
	[Vector2(4,0),Vector2(19,0),Vector2(19,-14),Vector2(0,-14),Vector2(0,0)],
	[Vector2(-18,-1),Vector2(-19,14),Vector2(0,14),Vector2(0,0),Vector2(-19,0)],
	[Vector2(0,-12),Vector2(-18,-14),Vector2(-19,0),Vector2(0,0),Vector2(0,13),Vector2(18,14),Vector2(19,0)]
]
var initialized := false
var sight_clock := 0.0

func setup(owner):
	game = owner
	for i in routes.size():
		var p = routes[i][0]
		guards.append({"pos":Vector3(p.x,0,p.y),"yaw":0.0,"shock":0.0,"bribe":0.0,
			"speed":0.0,"goal":1,"alert":0.0,"interest":Vector3.ZERO,"dog":i==2,
			"label":["Otto","Fritz","Pickles"][i],"pause":0.0,"target":Vector3.ZERO,
			"repath":0.0,"sniff":0.0,"bounce":0.0})
		paths.append([])

func build_grid():
	grid.region = Rect2i(-23,-17,47,35)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var shape = SphereShape3D.new()
	shape.radius = 0.41
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for x in range(-23,24):
		for z in range(-17,18):
			query.transform = Transform3D(Basis.IDENTITY,Vector3(x,0.48,z))
			if not game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				grid.set_point_solid(Vector2i(x,z))
	initialized = true

func visible(g, pos:Vector3, distance:float) -> bool:
	if g.bribe > 0 or pos.y < -0.7:
		return false
	var diff = pos - g.pos
	if diff.length() > distance:
		return false
	if not g.dog and diff.length() > 2.0 and diff.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,g.yaw)) < 0.43:
		return false
	var up = Vector3.UP * (0.58 if g.dog else 1.48)
	return game.clear_line(g.pos + up,pos + up)

func noise(pos:Vector3, radius:float):
	for g in guards:
		if g.bribe <= 0 and g.pos.distance_to(pos) < radius:
			g.alert = 7.0
			g.interest = Vector3(pos.x,0,pos.z)

func crime(p, amount:float):
	if not game.inside(p.position):
		return
	for g in guards:
		if visible(g,p.position,7 if g.dog else 12):
			g.shock = 2.2
			g.interest = p.position
			g.alert = 9.0
			if g.dog:
				game.raise_alarm(amount * 0.6)
				game.tell("Pickles has a very big mouth.","bark")
			else:
				p.state.heat = minf(100,p.state.heat + amount)
				game.raise_alarm(amount)
				if p.state.heat >= 90 or g.pos.distance_to(p.position)<2.5:
					game.punish(p,"Caught red-handed")
					return

func _nearest(point:Vector3):
	var center = Vector2i(clampi(roundi(point.x),-23,23),clampi(roundi(point.z),-17,17))
	var best = center
	var distance = INF
	for x in range(-2,3):
		for z in range(-2,3):
			var c = center + Vector2i(x,z)
			if grid.is_in_boundsv(c) and not grid.is_point_solid(c) and center.distance_squared_to(c)<distance:
				distance = center.distance_squared_to(c)
				best = c
	return best

func _advance(i:int,dt:float):
	var g = guards[i]
	var route = routes[i]
	var goal = route[g.goal]
	var dest = Vector3(goal.x,0,goal.y)
	var search = game.clock.phase == "SEARCH" and g.bribe <= 0
	if search:
		var candidates = []
		for cell in game.terrain.cells:
			var hole = game.terrain.cells[cell]
			var point = game.center(cell)
			if cell.y == -1 and hole.open and not hole.hidden and game.inside(point):
				candidates.append(point)
		if not candidates.is_empty():
			dest = candidates[i % candidates.size()]
		elif g.alert > 0:
			dest = g.interest
	elif g.alert > 0:
		dest = g.interest
	dest.y = 0
	if g.repath <= 0 or dest.distance_to(g.target) > 1.5:
		g.target = dest
		g.repath = 1.2
		paths[i] = grid.get_id_path(_nearest(g.pos),_nearest(dest),true)
		if paths[i].size() > 1:
			paths[i].pop_front()
	var path = paths[i]
	g.speed = 0.0
	if g.pause > 0 or (g.dog and g.bribe > 0):
		return
	if path.is_empty() or g.pos.distance_to(dest) < 0.43:
		if g.alert <= 0:
			g.goal = (g.goal+1)%route.size()
			g.pause = 0.55
		return
	var next = Vector3(path[0].x,0,path[0].y)
	var dir = next - g.pos
	g.yaw = atan2(-dir.x,-dir.z)
	g.speed = (3.35 if g.dog else 2.65) if search or g.alert>0 else (2.3 if g.dog else 1.6)
	g.pos = g.pos.move_toward(next,g.speed*dt)
	if g.pos.distance_to(next)<0.04:
		path.pop_front()

func tick(dt:float):
	if not initialized:
		build_grid()
	sight_clock -= dt
	var inspect = sight_clock <= 0
	if inspect:
		sight_clock = 0.2
		for p in game.players.values():
			p.state.seen = false
	for i in guards.size():
		var g = guards[i]
		for key in ["shock","alert","bribe","pause","repath","sniff","bounce"]:
			g[key] = maxf(0,g[key] - dt)
		_advance(i,dt)
		if not inspect or g.bribe > 0:
			continue
		for p in game.players.values():
			if p.state.jail>0 or not game.inside(p.position):
				continue
			var reach = (5.0 if g.dog else 11.0) * (0.65 if p.sneak else 1.0)
			if not visible(g,p.position,reach):
				continue
			p.state.seen = true
			if p.state.heat > 50 or p.state.rescued or p.state.dirt >= 5 or p.state.drunk > 30 or (game.night() and not game.in_barracks(p.position) and game.clock.phase == "FREE" and p.state.duty <= 0):
				g.shock = 1.25
				g.interest = p.position
				g.alert = 3.0
				game.raise_alarm(1.6)
				p.state.heat += 1.3
				if g.dog and g.sniff <= 0:
					g.sniff = 4.0
					game.tell("Pickles smells trouble.","bark")
				if not g.dog and p.state.heat > 60 and p.position.distance_to(g.pos)<2:
					game.punish(p,"Busted by " + g.label)
		for cell in game.terrain.cells.keys():
			var h = game.terrain.cells[cell]
			var pos = game.center(cell)
			if cell.y != -1 or not h.open or h.hidden or not game.inside(pos):
				continue
			if visible(g,pos,3.0 if game.clock.phase != "SEARCH" else 4.5):
				g.shock = 2.0
				if g.sniff <= 0:
					g.sniff = 2.0
					game.raise_alarm(18)
				if game.clock.phase == "SEARCH":
					game.cave_in(cell,true)
					break
