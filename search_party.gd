extends Node3D
## The host keeps only surface scent and current targets. The path cache and
## the visual models are peer-local. Empty data means no search party.

const BONE_REACH := 4.5
const DOGS := ["Pepper", "Mustard"]
const SWEEP := [Vector2(27,-21), Vector2(27,21), Vector2(3,22), Vector2(30,44),
	Vector2(49,19), Vector2(46,-36), Vector2(19,-53), Vector2(0,-25)]

var game
var data := {}
var _models := []
var _paths := [[], [], []]

func _ready() -> void:
	game = get_parent()

func claimed(cell: Vector3i) -> bool:
	return not data.is_empty() and data.handler.phase not in ["","recover"] and data.handler.shaft==cell

func raid_warning() -> String:
	return game.patrol.raid_warning([] if data.is_empty() else [data.handler])

func _within_reach(p) -> Dictionary:
	if game.clock.phase!="SEARCH" or data.is_empty() or p.position.y < -0.55:
		return {}
	var chosen := {}
	var reach := BONE_REACH
	var front := Vector3.FORWARD.rotated(Vector3.UP, p.yaw)
	for dog in data.dogs:
		var diff: Vector3 = dog.pos - p.position
		if dog.bribe>0 or diff.length()>reach:
			continue
		if diff.length()>1.2 and diff.normalized().dot(front)<0.38:
			continue
		if game.patrol.visible(dog,p.position,reach):
			chosen = dog
			reach = diff.length()
	return chosen

func nearby(p) -> bool:
	return not _within_reach(p).is_empty()

func bribe(p,slot:int) -> void:
	var dog := _within_reach(p)
	if not dog.is_empty():
		game._bribe(game.players.find_key(p),p,dog,slot)
		if dog.bribe>0:
			dog.suspect = ""
			dog.trail = Vector3.ZERO
			dog.inspected.clear()
			dog.sniff = 0.0
			dog.pause = 0.0
			dog.repath = 0.0
			dog.speed = 0.0

func _member(label: String, x: float, dog: bool) -> Dictionary:
	return {"label":label,"pos":Vector3(x,0,-20),"yaw":0.0,"dog":dog,"speed":0.0,
		"bribe":0.0,"shock":0.0,"alert":0.0,"pause":0.0,"repath":0.0,
		"phase":"","shaft":Vector3i.ZERO,"progress":0.0,
		"goal":0,"suspect":"","trail":Vector3.ZERO,"sniff":0.0,"inspected":{}}

func _dispatch() -> void:
	data = {"dogs":[_member(DOGS[0],-2,true),_member(DOGS[1],2,true)],
		"handler":_member("Hans",0,false),"inspection":0.0}
	_paths = [[], [], []]
	game.tell("Search dogs outside! Get back to the circle or offer a bone.","bark")

func tick(dt: float) -> void:
	var searching: bool = game.clock.phase=="SEARCH"
	if data.is_empty():
		if not searching:
			return
		_dispatch()
	var handler: Dictionary = data.handler
	if not searching and handler.phase=="":
		data = {}
		return
	data.inspection -= dt
	if searching:
		for i in data.dogs.size():
			var dog: Dictionary = data.dogs[i]
			dog.bribe = maxf(0,dog.bribe-dt)
			dog.speed = 0.0
			if dog.bribe>0:
				dog.suspect = ""
				continue
			_track(i,dog,dt)
			if data.inspection<=0 and handler.phase=="" and not game.patrol.unconscious(handler):
				_sniff(dog,handler)
		if data.inspection<=0:
			data.inspection = 0.25
	# A raid already under way completes even if everybody checks in.
	handler.shock = maxf(0,handler.shock-dt)
	if game.patrol.recovering(handler,dt):
		return
	handler.alert = maxf(0,handler.alert-dt)
	if game.patrol.face_blast(handler):
		return
	if handler.phase=="":
		var lead: Dictionary = data.dogs[0] if data.dogs[0].bribe<=0 else data.dogs[1]
		_move(2,handler,lead.pos,4.3,dt,2.2)
	elif handler.phase=="approach" and game.terrain.cells.get(handler.shaft,{}).get("open",false) and handler.pos.distance_to(game.center(handler.shaft))>1.1:
		_move(2,handler,game.center(handler.shaft),5.1,dt)
	else:
		game.patrol.raid_step(handler,dt)

# A distant scent gives only periodic fixes. Crouch to leave a much shorter
# trail. Once a prisoner goes below ground, only their last surface fix remains.
func _trail(dog: Dictionary, index: int):
	var best = null
	var nearest := INF
	for p in game.players.values():
		if p.state.present or p.state.jail>0 or p.state.capture>0 or p.state.peeking:
			continue
		if p.position.y < -0.55 or game.inside(p.position):
			continue
		var distance: float = dog.pos.distance_to(p.position)
		if p.sneak and distance>9:
			continue
		if index==1 and p.state.name==data.dogs[0].suspect and distance>12:
			continue
		if distance<nearest:
			best = p
			nearest = distance
	return best

func _track(i: int, dog: Dictionary, dt: float) -> void:
	dog.sniff -= dt
	dog.shock = maxf(0,dog.shock-dt)
	dog.pause = maxf(0,dog.pause-dt)
	var p = _trail(dog,i)
	var visible_now: bool = p!=null and game.patrol.visible(dog,p.position,11)
	if p!=null and (visible_now or dog.sniff<=0 or dog.suspect!=p.state.name):
		if dog.suspect!=p.state.name:
			dog.alert = 0.0
			dog.repath = 0.0
		dog.suspect = p.state.name
		dog.trail = Vector3(p.position.x,0,p.position.z)
		dog.sniff = 1.6
	if visible_now:
		p.state.seen = true
		if dog.pos.distance_to(p.position)<BONE_REACH and dog.alert<=0:
			dog.alert = 2.0
			dog.pause = 1.0
			dog.shock = 1.0
			game.tell("%s found %s! Quick, offer a bone!" % [dog.label,dog.suspect],"bark")
		if dog.pause>0:
			var delta: Vector3 = p.position-dog.pos
			dog.yaw = atan2(-delta.x,-delta.z)
			return
		if dog.pos.distance_to(p.position)<1.22:
			game.punish(p,"Caught by "+dog.label)
			dog.suspect = ""
			dog.alert = 0.0
			return
	else:
		dog.alert = maxf(0,dog.alert-dt)
	if dog.suspect!="":
		if p==null and (dog.pos.distance_to(dog.trail)<1.1 or dog.sniff < -4.0):
			dog.suspect = ""
		else:
			_move(i,dog,dog.trail,7.25 if visible_now else 5.6,dt)
			return
	var point: Vector2 = SWEEP[dog.goal]
	var destination := Vector3(point.x * (-1 if i==0 else 1),0,point.y)
	if dog.pos.distance_to(destination)<2.0:
		dog.goal = (dog.goal+1)%SWEEP.size()
	_move(i,dog,destination,4.8,dt)

func _move(i: int, actor: Dictionary, dest: Vector3, speed: float, dt: float, stop := 0.34) -> void:
	actor.speed = 0.0
	actor.repath -= dt
	if actor.pos.distance_to(dest)<=stop:
		return
	var nav = game.patrol
	if actor.repath<=0 or _paths[i].is_empty():
		actor.repath = 0.35
		_paths[i] = nav.grid.get_id_path(nav._nearest(actor.pos),nav._nearest(dest),true)
		if _paths[i].size()>1:
			_paths[i].pop_front()
	if _paths[i].is_empty():
		return
	var next: Vector2i = _paths[i][0]
	var point := Vector3(next.x,0,next.y)
	var diff: Vector3 = point-actor.pos
	if diff.length()>0.02:
		actor.speed = speed
		actor.yaw = atan2(-diff.x,-diff.z)
		actor.pos = actor.pos.move_toward(point,speed*dt)
	if actor.pos.distance_to(point)<0.04:
		_paths[i].pop_front()

# Smell seams only at close quarters. Remember each uninterrupted pass so a
# squad cannot grind through a disguise with a roll on every simulation tick.
func _sniff(dog: Dictionary, handler: Dictionary) -> void:
	var current := {}
	for cell in game.terrain.cells:
		if cell.y!=-1:
			continue
		var hole: Dictionary = game.terrain.cells[cell]
		var at: Vector3 = game.center(cell)
		if not hole.open or game.inside(at) or game.patrol.claimed(cell):
			continue
		if not game.patrol.visible(dog,at,4.0 if hole.hidden else 10.0,true):
			continue
		if hole.hidden:
			current[cell] = true
			if dog.inspected.has(cell):
				continue
			var chance: float = game.patrol.discovery_chance(hole.get("disguise",1),1)*3.0
			if game.patrol.rng.randf()>=chance:
				continue
			game.terrain.cover(cell,false)
			game.dirty = true
		dog.shock = 1.0
		handler.phase = "approach"
		handler.shock = 1.6
		handler.progress = 0.0
		handler.shaft = cell
		handler.repath = 0.0
		game.raise_alarm(18)
		game.tell("%s sniffed out an escape shaft! Seal your bulkheads!" % dog.label,"bark")
		break
	dog.inspected = current

func update_view(dt: float) -> void:
	visible = not data.is_empty()
	if not visible:
		return
	var members: Array = data.dogs + [data.handler]
	for i in members.size():
		var member: Dictionary = members[i]
		if _models.size()<=i:
			_models.append(game.character(self,"dog" if member.dog else "guard",i,member.pos))
		var model = _models[i]
		model.visible = not member.dog or game.clock.phase=="SEARCH"
		var snap: bool = model.position.distance_to(member.pos)>3.0
		model.position = model.position.lerp(member.pos,1.0 if snap else minf(16*dt,1))
		if not game.patrol.animate_blast(model,member,dt):
			model.rotation.y = lerp_angle(model.rotation.y,member.yaw,minf(dt*10,1))
			model.animate(dt,member.speed,member.shock>0,0,false,"bone" if member.bribe>0 else "")
			if not member.dog:
				model.raid_pose(member.phase,member.progress)
		if not member.dog:
			# Clear the old stars even when waking into a blast reaction.
			game.patrol.fx.pose(model,member,dt,game.patrol.STUN_TIME)
