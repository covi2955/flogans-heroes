extends Node3D
## Host-owned camp rules. State is deliberately separate from local camera and UI.
const Casual = preload("res://casual.gd")
var search = preload("res://search_party.gd").new()
var intel = preload("res://intelligence.gd").new()
const Pawn = preload("res://pawn.gd")
const Link = preload("res://link.gd")
const Patrol = preload("res://patrol.gd")
const SPAWN = Vector3(-12,0.12,9)
var save_path = "user://camp_v1.save"
const Workshops = preload("res://workshops.gd")
const RECIPES = Workshops.STATIONS
var workshops = Workshops.new(self)
var drive = preload("res://drive.gd").new(self)
# Only the host applies this duration. Existing sentences retain their time.
@export_range(1,3600,1,"or_greater","suffix:s") var klink_seconds: int = 60
const ROLL_CALL_GRACE := 25.0
const RELEASE_GRACE := 15.0
const FADE_SECONDS := 0.65
const BLACK_SECONDS := 0.35
const CAPTURE_SECONDS := 2.0 * FADE_SECONDS + BLACK_SECONDS
var balls = preload("res://klink_ball.gd").new()
var link = Link.new()
var patrol = Patrol.new()
var security = preload("res://security.gd").new(self)
var inventory = preload("res://inventory.gd").new(self)
var economy = preload("res://economy.gd").new(self)
var band = preload("res://band.gd").new(self)
var carts = preload("res://laundry.gd").new(self)
var coat = preload("res://greatcoat.gd").new(self)
var scope = preload("res://flowerscope.gd").new(self)
var dummies = preload("res://roll_dummy.gd").new(self)
const Missions = preload("res://missions.gd")
var missions = Missions.new(self)
var sabotage = preload("res://sabotage.gd").new(self)
var vehicles = preload("res://vehicles.gd").new(self)
var rescues = preload("res://rescues.gd").new(self)
const Wardrobe = preload("res://wardrobe.gd")
var tricks := {"coat":coat,"cart":carts,"scope":scope,"dummy":dummies,"vehicle":vehicles}
var fence = preload("res://fence.gd").new(self)
var digging = preload("res://digging.gd").new(self)
var tunnels = preload("res://tunnels.gd").new()
var world
var terrain
var players := {}
const DEFAULT_STOCK := {"cash":0,"wood":0,"scrap":0,"bones":1,"booze":2,"goods":0,"toys":0,"start_tool":"spoon","pick_ready":false,
	"loot_at":{"rations":0.0,"ammo":0.0,"scrap":0.0},
	"sales":0,"caught":0,"dug":0,"stash":true,"bones_at":0.0,"spoon_at":0.0}
var stock := DEFAULT_STOCK.duplicate(true)
var clock := {"day":1,"time":Missions.START,"phase":"FREE","wait":0.0,"alarm":0.0,"grace":0.0,"elapsed":0.0}
var damage := {}
var machines := {}
var dirty := true
var active := false
var save_timer := 0.0
var net_timer := 0.0
var resume_state := {}
var machine_views := {}
var host_save := true

# A player can control only one shared prop. Persistent items and objects
# survive a save, but seats, invitations and held controls are session-only.
func begin_trick(p,data:Dictionary):
	workshops.stop(players.find_key(p))
	band.stop(p)
	Casual.stop(p)
	intel.cancel(p)
	p.state.excavation = {}
	p.state.erase("wiring")
	p.state.trick = data

func leave_trick(p):
	if p.state.has("trick"):
		tricks[p.state.trick.kind].leave(p)
		p.state.erase("trick")

func add_pow(id:int,label:String):
	if link.host:
		var base = label
		var index = 2
		while players.values().any(func(other): return other.state.name==label):
			label = base.left(13)+" "+str(index)
			index += 1
	var p = Pawn.new()
	add_child(p)
	p.build(id,label,id == multiplayer.get_unique_id())
	p.warp(SPAWN + Vector3(0,0,players.size()*0.52))
	players[id] = p
	p.state.hands = [stock.start_tool,""]
	if link.host and resume_state.has(label):
		var record = resume_state[label]
		# A disconnected player cannot keep holding a panel or respawn
		# inside its collider. Unfinished crossings resume on the approach.
		p.warp(record.s.get("fence",{}).get("origin",record.pos))
		inventory.restore(p,record)
		p.state.erase("wiring")
		intel.cancel(p)
		Casual.stop(p)
		resume_state.erase(label)
	if link.host:
		tell(label + " signed in.","ping")

func remove_pow(id:int):
	if players.has(id):
		var p = players[id]
		if link.host:
			leave_trick(p)
			workshops.stop(id)
			band.stop(p)
			# Even empty hands must remain empty on reconnect.
			resume_state[p.state.name] = {"s":p.state,"pos":p.position}
			tell.call_deferred(p.state.name + " clocked out.","ping")
		p.queue_free()
		players.erase(id)

func set_move(id:int,axis:Vector2,yaw:float,tilt:float,run:bool,sneak:bool):
	if not players.has(id):
		return
	var p = players[id]
	p.axis = axis
	p.yaw = yaw
	p.tilt = tilt
	p.run = run
	p.sneak = sneak
	p.input_age = 0

func snapshot() -> Dictionary:
	if link.host:
		security.apply()
	var poses = {}
	for id in players:
		var p = players[id]
		poses[id] = [p.position,p.yaw,p.velocity,p.sneak,p.state]
	return {"security":security.snapshot(),"players":poses,"stock":stock,"clock":clock,"guards":patrol.guards,"jobs":machines,"links":drive.links,"intel":intel.data,"search":search.data}

func receive_factory(data:Dictionary):
	machines = data.jobs
	drive.links = data.links

func receive_state(data:Dictionary):
	stock = data.stock
	clock = data.clock
	patrol.guards = data.guards
	security.receive(data.security)
	if data.has("jobs"):
		receive_factory(data)
	intel.data = data.intel
	search.data = data.search
	for id in players.keys():
		if not data.players.has(id):
			remove_pow(id)
	for id in data.players:
		var a = data.players[id]
		if not players.has(id):
			add_pow(id,a[4].name)
		var p = players[id]
		var was_attached:bool = p.state.has("trick") or not p.state.fence.is_empty()
		p.state = a[4]
		p.sneak = a[3]
		# Ordinary small prediction errors can be smoothed by walking. The
		# last crossing packet might be lost with a solid wall in the way.
		if was_attached and p.state.fence.is_empty() and not p.state.has("trick"):
			p.warp(a[0],true)
		p.sync_pose(a[0],a[1],a[2])

func map_data():
	return {"cells":terrain.cells,"damage":damage,"doors":tunnels.doors,"drops":inventory.drops}

func apply_map(data):
	inventory.sync(data.get("drops",{}))
	terrain.sync(data.cells)
	tunnels.sync(data.get("doors",{}))
	for key in data.damage:
		if damage.get(key,0) != data.damage[key]:
			world.set_damage(key,data.damage[key])
	damage = data.damage

func save_game():
	if not link.host or not host_save or not active:
		return
	security.apply()
	var records = resume_state.duplicate()
	for p in players.values():
		records[p.state.name] = {"s":p.state,"pos":p.position}
	var f = FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if not f:
		return
	f.store_var({"security":security.record(),"map":map_data(),"stock":stock,"clock":clock,"players":records,"jobs":machines,"links":drive.links,"guards":patrol.guards,"klink_seconds":klink_seconds,"intel":intel.data,"search":search.data})
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),ProjectSettings.globalize_path(save_path))

func load_game():
	var f = FileAccess.open(save_path,FileAccess.READ)
	if not f:
		return false
	var saved = f.get_var(false)
	if not saved is Dictionary or not saved.has("map"):
		return false
	apply_map(saved.map)
	klink_seconds = maxi(1,saved.get("klink_seconds",klink_seconds))
	stock = DEFAULT_STOCK.duplicate(true)
	stock.merge(saved.stock,true)
	# Retire the old escort state even for offline players. Keep earned cash.
	stock.erase("rescues")
	stock.erase("next_pow")
	for record in saved.players.values():
		record.s.erase("rescued")
	# Convert legacy team unlocks to each returning prisoner's starting item.
	if stock.has("tool") or stock.has("shovel"):
		stock.start_tool = stock.get("tool","shovel" if stock.get("shovel",false) else "spoon")
		stock.pick_ready = stock.start_tool!="spoon"
		stock.erase("tool")
		stock.erase("shovel")
	clock = saved.clock
	clock.erase("band")
	machines = saved.jobs
	workshops.restore()
	drive.links = saved.get("links",[])
	intel.data = intel.EMPTY.merged(saved.get("intel",{}),true)
	search.data = saved.get("search",{})
	security.restore(saved.get("security",{}))
	patrol.restore(saved.guards)
	drive.refresh()
	resume_state = saved.players
	rescues.restore()
	sabotage.restore()
	for system in tricks.values():
		system.restore()
	for record in resume_state.values():
		record.s.erase("trick")
	return true

func tell(line:String,sound:String="ping",id:int=0):
	link.notice(id,line,sound)

func inside(pos:Vector3):
	return absf(pos.x)<24 and absf(pos.z)<18

func office_restricted(pos:Vector3) -> bool:
	# The public counter just inside the door is required for extra duty.
	return pos.y>=-0.5 and absf(pos.x-12)<6 and pos.z < -8 and pos.z > -13.5

func in_barracks(pos:Vector3):
	return absf(pos.x+12)<6 and absf(pos.z-9)<4.5

func center(cell:Vector3i) -> Vector3:
	return Vector3(cell.x*3,0,cell.z*3)

func daylight() -> float:
	return clampf(minf((clock.time-320)/90,(1290-clock.time)/95),0,1)

func night():
	return clock.time >= 1260 or clock.time < 360

func clear_line(a:Vector3,b:Vector3) -> bool:
	var ray = PhysicsRayQueryParameters3D.create(a,b,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func raise_alarm(amount:float):
	clock.alarm = clampf(clock.alarm+amount,0,100)
	if clock.alarm >= 100 and clock.phase=="FREE" and clock.grace <= 0:
		sound_alarm()

# A confirmed incident bypasses suspicion cooldown. Additional witnesses
# cannot extend the deadline or cancel a search that is already underway.
func sound_alarm():
	security.alarm()
	clock.alarm = 100.0
	if clock.phase=="FREE":
		roll_call()

func roll_call():
	clock.phase = "ROLL CALL"
	for g in patrol.guards:
		band.leave(g)
	clock.wait = 40.0
	dummies.new_call()
	for p in players.values():
		p.state.present = false
	tell("Roll call! Get to the painted circle in the yard.","alarm")

func punish(p,reason:String):
	var s = p.state
	if s.jail>0 or s.capture>0:
		return
	leave_trick(p)
	s.erase("uniform")
	s.erase("mustache")
	stock.caught += 1
	band.stop(p)
	workshops.stop(players.find_key(p))
	s.erase("wiring")
	intel.cancel(p)
	Casual.stop(p)
	if inventory.packet(p)!="":
		reason += " • Packet seized"
	s.excavation = {}
	s.hands = ["",""]
	s.wanted = false
	s.erase("wanted_for")
	s.erase("hand_glance")
	s.erase("soil_seen_until")
	s.erase("fence_wanted")
	s.fence = {}
	s.heat = 0.0
	s.dirt = 0
	s.drunk = 0.0
	s.duty = 0.0
	s.busy = 0.0
	s.present = true
	s.capture = CAPTURE_SECONDS
	s.fade = 0.0
	p.velocity = Vector3.ZERO
	tell("%s! %s is headed to the Klink." % [reason,s.name],"alarm")
	raise_alarm(32)

func _capture(p,dt:float):
	var s = p.state
	var previous = s.capture
	s.capture = maxf(0.0,previous-dt)
	s.fade = smoothstep(0.0,FADE_SECONDS,minf(s.capture,CAPTURE_SECONDS-s.capture))
	# Change position only in the middle of the fully black interval, allowing
	# several network snapshots of the old and new poses while invisible.
	if previous > CAPTURE_SECONDS*0.5 and s.capture<=CAPTURE_SECONDS*0.5:
		p.warp(world.jail)
		s.jail = float(maxi(1,klink_seconds))
		s.seen = false
		tell("%s   /   The Klink   •   %d:%02d" % [s.name,int(s.jail/60),int(s.jail)%60],"jail")

func assign_duty(p):
	p.state.duty = 65.0
	raise_alarm(32)
	tell(p.state.name+" broke the last support! Report to the duty office.","alarm")

func at_roll_call(p) -> bool:
	if p.position.y<=-0.4 or p.position.length()>=4.2:
		return false
	var trick:Dictionary = p.state.get("trick",{})
	match trick.get("kind",""):
		"vehicle": return false
		"cart": return trick.role=="pusher"
		"coat": return trick.has("offer")
	return true

func _schedule(dt:float) -> int:
	var before = clock.time
	clock.time += dt*Missions.RATE
	# Count the hours played before midnight skips ahead to reveille.
	var hours := floori(clock.time/60.0) - floori(before/60.0)
	clock.elapsed += dt
	clock.grace = maxf(0,clock.grace-dt)
	if clock.time>=1440:
		clock.time += Missions.START-1440
		clock.day += 1
		sabotage.new_day()
		stock.stash = true
	if clock.phase=="FREE":
		clock.alarm = maxf(0,clock.alarm-dt*0.38)
		if clock.alarm>=99 and clock.grace<=0:
			sound_alarm()
		elif (before<540 and clock.time>=540) or (before<1080 and clock.time>=1080):
			roll_call()
	else:
		clock.wait -= dt
		var missing = 0
		for p in players.values():
			if p.state.jail>0 or p.state.capture>0 or at_roll_call(p):
				p.state.present = true
			if not p.state.present:
				missing += 1
		if missing == 0:
			security.stand_down()
			clock.phase = "FREE"
			clock.grace = ROLL_CALL_GRACE
			clock.alarm = 12.0
			tell("All present. Back to doing absolutely nothing.","whistle")
		elif clock.wait<=0 and clock.phase=="ROLL CALL":
			security.missed(missing)
			clock.phase = "SEARCH"
			tell("Search parties out! Missing prisoners must check in.","alarm")
	return hours

func _tick_pow(p,dt:float):
	var s = p.state
	for key in ["busy","talk","drunk","heat","alarm","brace"]:
		s[key] = maxf(0,s[key]-dt*(2.5 if key=="heat" else 1.0))
	if s.capture>0:
		_capture(p,dt)
		return
	Casual.tick(p,dt)
	if s.jail>0:
		s.jail = maxf(0,s.jail-dt)
		if s.jail<=0:
			s.hands = ["spoon",""]
			s.released_until = clock.elapsed+RELEASE_GRACE
			p.warp(world.release_pos)
			tell(s.name+" has been released.","whistle")
	if s.duty>0 and clock.phase=="FREE":
		s.duty = maxf(0,s.duty-dt)
		if s.duty<=0:
			sound_alarm()
			s.heat = 80.0
			tell("Someone skipped extra duty!","alarm")
	if not s.fence.is_empty():
		fence.tick(p,dt)
		return
	p.walk(dt)
	digging.tick(p,dt)

func _destroy(removed:Dictionary, raid:bool):
	inventory.discard(removed)
	intel.discard(removed)
	scope.discard(removed)
	tunnels.discard(removed)
	terrain.collapse_many(removed.keys())
	for id in workshops.workers.keys():
		if removed.has(workshops.workers[id]):
			workshops.stop(id)
	for cell in removed:
		machines.erase(cell)
	drive.discard(removed)
	dirty = true
	# A pawn's feet can be partway down a shaft or mid-jump. Use the floor
	# beneath them, not the nearest floor, and leave surface bystanders alone.
	for p in players.values():
		if removed.has(p.state.get("wiring")):
			p.state.erase("wiring")
		var cell = _floor_cell(p.position)
		if removed.has(cell):
			if raid:
				punish(p,"Caught in the raid")
			else:
				p.warp(SPAWN)
		elif removed.has(cell + Vector3i.DOWN) and absf(p.position.y-cell.y*3)<0.3:
			p.velocity.y = 5.4
	for record in resume_state.values():
		if removed.has(_floor_cell(record.pos)):
			record.pos = SPAWN

func _floor_cell(pos:Vector3) -> Vector3i:
	var cell = terrain.cell_at(pos)
	cell.y = floori((pos.y+0.05)/terrain.CELL)
	return cell

func demolish(entrance:Vector3i):
	var removed = tunnels.reachable(entrance,terrain.cells)
	if removed.is_empty():
		return
	var lost = 0
	for cell in machines:
		if removed.has(cell):
			lost += 1
	_destroy(removed,true)
	var damage_report = "%d section%s" % [removed.size(),"" if removed.size()==1 else "s"]
	if lost>0:
		damage_report += " and %d machine%s" % [lost,"" if lost==1 else "s"]
	tell("Tunnel raid! Lost "+damage_report+".","collapse")
	raise_alarm(30)

func cave_in(cell:Vector3i):
	if not terrain.cells.has(cell) or terrain.is_entrance(cell):
		return
	for g in patrol.guards:
		if not patrol.unconscious(g) and cell.y==-1 and terrain.cell_at(g.pos)==cell and g.phase=="":
			g.bounce = 0.75
			g.shock = 2.5
			g.pause = 1.5
	_destroy({cell:true},false)
	tell("Cave-in! Brace fresh tunnels with T.","collapse")
	if inside(center(cell)):
		raise_alarm(10)

func simulate(dt:float):
	var hours := _schedule(dt)
	security.apply()
	world.update_lights(clock.elapsed,night())
	var feet := {}
	for p in players.values():
		_tick_pow(p,dt)
	for system in tricks.values():
		system.tick(dt)
	for id in players:
		feet[id] = players[id].position
	band.trim()
	balls.tick(dt)
	patrol.tick(dt)
	search.tick(dt)
	missions.tick(dt)
	intel.tick(dt)
	security.apply()
	for g in patrol.guards:
		if g.pos.y >= 0 and not patrol.unconscious(g):
			feet[g.label] = g.pos
	if not search.data.is_empty():
		for member in search.data.dogs+[search.data.handler]:
			if member.pos.y>=0 and (not member.dog or clock.phase=="SEARCH"):
				feet[member.label] = member.pos
	for cell in terrain.tick(feet,hours):
		cave_in(cell)
	drive.tick(dt)
	workshops.tick(dt)
	save_timer += dt
	if save_timer>45:
		save_timer = 0
		save_game()
	net_timer += dt
	if net_timer >= 1.0/15:
		net_timer = 0
		link.publish(dirty)
		dirty = false

func nearby(id:int,other:int):
	return players.has(id) and players.has(other) and players[id].position.distance_to(players[other].position)<18.0
