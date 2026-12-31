extends Node3D
## Only the host navigates, accepts orders and awards intel. Paths and
## animated meshes stay local. A callsign survives peer ID changes.
const Models = preload("res://rescue_models.gd")
const Region = preload("res://region.gd")
const CLEARINGS := Region.CRASH_SITES
const SOUTH := Region.VIP
const REWARDS := {"pilot":800,"vip":600}
const DURATION := 360.0
const SWEEP := [Vector3(-10,0,-9),Vector3(10,0,-9),Vector3(10,0,8),Vector3(-10,0,8)]
var game
var _paths := {}
var _scene
var _inspect := 0.0

func _init(owner):
	game = owner

func _event() -> Dictionary:
	return game.clock.get("rescue",{})

func _crash_site() -> Vector3:
	# Avoid dropping solid wings on players already in the woods.
	var free := CLEARINGS.filter(func(point):
		for p in game.players.values():
			if p.position.distance_to(point)<6:
				return false
		return true)
	return free.pick_random() if not free.is_empty() else CLEARINGS.pick_random()

func start(kind:String):
	if not _event().is_empty() or not REWARDS.has(kind):
		return
	var pilot := kind=="pilot"
	var site:Vector3 = _crash_site() if pilot else SOUTH
	var name_tag := "Pilot" if pilot else "Allied courier"
	var pos := site+Vector3(3,0,-4) if pilot else site
	var r := {"kind":kind,"site":site,"pos":pos,"yaw":0.0,"speed":0.0,"name":name_tag,"label":name_tag,
		"leader":"","wait":DURATION,"hunters":[],"repath":0.0,"hidden":true}
	if pilot:
		for i in 2:
			var guard:Dictionary = game.patrol._new_guard(i)
			guard.label = ["Rolf","Max"][i]
			guard.goal = 2*i
			guard.pos = site+SWEEP[guard.goal]
			guard.yaw = PI if i==0 else 0.0
			r.hunters.append(guard)
	game.clock.rescue = r
	_reset()
	var news := "Plane down! Beat the search party to the pilot." if pilot else "A courier needs extraction in the far south!"
	game.tell(news+" Escort to the spy for %d intel."%REWARDS[kind],"ping")

func _reset():
	_paths.clear()
	_inspect = 0.0
	_sync_scene()

func restore():
	# Missing escorts are handled on the next tick, after the host rejoins.
	if not game.clock.has("rescue"):
		game.clock.rescue = {}
	_reset()

func _finish(r:Dictionary,reason:String):
	if reason=="":
		var points:int = REWARDS[r.kind]
		game.intel.data.score += points
		game.tell("%s safely extracted!   +%d intel   /   Team %d"%[r.name,points,game.intel.data.score],"coin")
	else:
		game.tell("%s %s. Extraction failed."%[r.name,reason],"whistle")
	game.clock.rescue = {}
	_reset()

func objective() -> String:
	var r := _event()
	if r.is_empty():
		return ""
	var who:String = r.name+" hiding" if r.leader=="" else r.name+" following "+r.leader
	return "%s  •  Escort to the spy north of town  •  +%d intel  •  %d:%02d"%[who,REWARDS[r.kind],floori(r.wait/60.0),floori(r.wait)%60]

func _near(p,r:Dictionary) -> bool:
	if r.is_empty() or p.position.y<-.4 or p.state.capture>0 or p.state.jail>0:
		return false
	if p.position.distance_to(r.pos)>3:
		return false
	return game.clear_line(p.position+Vector3.UP*1.2,r.pos+Vector3.UP)

func hint(p) -> String:
	var r := _event()
	if not _near(p,r):
		return ""
	if r.leader=="":
		return "F   Ask %s to follow\nLead them to the spy north of town"%r.name.to_lower()
	return "F   Stay and crouch\n%s is following %s"%[r.name,r.leader]

func action(id:int,p,key:String) -> bool:
	var r := _event()
	if key!="use" or not _near(p,r):
		return false
	if r.leader=="":
		r.found = true
		r.leader = p.state.name
		r.hidden = p.sneak
		game.tell("%s following %s. Head north to the spy!"%[r.name,r.leader],"ping")
	else:
		_stay(r)
	p.state.busy = .25
	return true

func _stay(r:Dictionary):
	r.leader = ""
	r.hidden = true
	r.speed = 0.0
	r.repath = 0.0
	game.tell(r.name+" is crouching here. F to lead again.","ping")

# Use the patrol grid to follow a moving destination around huts and fences.
# The route cache never enters a network snapshot or save.
func _walk(unit:Dictionary,goal:Vector3,dt:float,speed:float,stop:float):
	unit.speed = 0.0
	if unit.pos.distance_to(goal)<=stop:
		return
	var nav = game.patrol
	unit.repath -= dt
	if unit.repath<=0 or not _paths.has(unit.label):
		unit.repath = .32
		var start_cell:Vector2i = nav._nearest(unit.pos)
		var end_cell:Vector2i = nav._nearest(goal)
		var route:Array = nav.grid.get_id_path(start_cell,end_cell,true)
		if route.size()>1:
			route.pop_front()
		_paths[unit.label] = route
	var path:Array = _paths[unit.label]
	if path.is_empty():
		return
	var next := Vector3(path[0].x,0,path[0].y)
	var offset:Vector3 = next-unit.pos
	if offset.length()>.01:
		unit.yaw = atan2(-offset.x,-offset.z)
		unit.speed = speed
		unit.pos = unit.pos.move_toward(next,speed*dt)
	if unit.pos.distance_to(next)<.03:
		path.pop_front()

func _escort(r:Dictionary,dt:float):
	if r.leader=="":
		return
	for p in game.players.values():
		if p.state.name!=r.leader:
			continue
		if p.state.jail>0 or p.state.capture>0 or p.position.y<-.5:
			break
		r.hidden = p.sneak
		_walk(r,p.position,dt,3.1 if r.hidden else 7.1,1.38)
		return
	_stay(r)

func _seen(g:Dictionary,r:Dictionary) -> bool:
	var reach := 4.5 if r.hidden else 12.0
	if game.night():
		reach *= .75
	return game.patrol.visible(g,r.pos,reach,r.hidden)

# Start with a wide sweep. As the search tightens the patrols eventually
# check the pilot's original shelter, never the hidden player's coordinates.
func _hunt(g:Dictionary,r:Dictionary,dt:float):
	g.shock = maxf(0,g.shock-dt)
	if game.patrol.recovering(g,dt):
		return
	g.bribe = maxf(0,g.bribe-dt)
	if game.patrol.face_blast(g) or g.bribe>0:
		g.speed = 0.0
		return
	g.alert = maxf(0,g.alert-dt)
	var seen := _seen(g,r)
	if seen:
		if g.alert<=0:
			g.shock = 1.1
			g.repath = 0
			game.tell(g.label+" spotted the pilot! Lose him behind cover.","whistle")
		g.alert = 4.0
		g.interest = r.pos
	if g.alert>0:
		if g.shock>0:
			var offset:Vector3 = g.interest-g.pos
			g.yaw = atan2(-offset.x,-offset.z)
			g.speed = 0.0
		else:
			_walk(g,g.interest,dt,5.65,.48)
		return
	var radius := clampf((r.wait-DURATION+135.0)/70.0,0,1)
	var goal:Vector3 = r.site+Vector3(3,0,-4).lerp(SWEEP[g.goal],radius)
	if g.pos.distance_to(goal)<1.0:
		g.goal = (g.goal+1)%SWEEP.size()
		g.repath = 0
	_walk(g,goal,dt,1.8,.4)

func _caught(r:Dictionary) -> bool:
	var guards:Array = game.patrol.guards+r.hunters
	if not game.search.data.is_empty():
		guards.append(game.search.data.handler)
	for g in guards:
		if g.dog or g.phase!="" or not _seen(g,r):
			continue
		if g.pos.distance_to(r.pos)<1.22:
			return true
		if _inspect<=0 and not r.hunters.has(g) and g.chase=="":
			if not g.checking or g.interest.distance_to(r.pos)>1.5:
				game.patrol.investigate(g,r.pos,true)
	return false

func tick(dt:float):
	var r := _event()
	if r.is_empty():
		return
	r.wait -= dt
	if r.wait<=0:
		_finish(r,"missed the rendezvous")
		return
	if not game.patrol.initialized:
		return
	_inspect -= dt
	_escort(r,dt)
	for guard in r.hunters:
		_hunt(guard,r,dt)
	if _caught(r):
		_finish(r,"was caught")
	elif r.leader!="" and r.pos.distance_to(game.world.CONTACT)<3.0:
		_finish(r,"")
	if _inspect<=0:
		_inspect = .45

func _sync_scene():
	var r := _event()
	if _scene and (r.is_empty() or _scene.site!=r.site):
		if game.link.host and _scene.site!=SOUTH:
			game.patrol.invalidate_grid()
		_scene.hide()
		_scene.queue_free()
		_scene = null
	if not r.is_empty() and not _scene:
		_scene = Models.new()
		add_child(_scene)
		_scene.build(game,r)
		if game.link.host and r.kind=="pilot":
			game.patrol.invalidate_grid()

func render(dt:float):
	_sync_scene()
	if _scene:
		_scene.pose(game,_event(),dt)
