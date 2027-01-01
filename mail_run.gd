extends RefCounted
## Schedule times are elapsed seconds. Calculate the itinerary from the same
## centerlines the host drives, including the diversion around a broken bridge.
const POST := Vector3(0,0,-3)
const ORIGIN := Vector3(0,0,-98)
const JUNCTION := Vector3(0,0,-24)
const WEST := Vector3(-65,0,-24)
const SOUTH := Vector3(0,0,61)
const LAST := [Vector3(0,0,-56),ORIGIN]
const STOP := 40.0
var game
var _cached := []
var _stamp := []

func _init(owner):
	game = owner

func state() -> Dictionary:
	return game.clock.get("mail",{})

func _add(title:String,road:Array,seconds:float,target:=""):
	var prev:Dictionary = _cached.back() if not _cached.is_empty() else {}
	var time:float = prev.get("until",state().start)
	var pos:Vector3 = prev.get("pos",ORIGIN)
	for end in road:
		time += pos.distance_to(end)/game.vehicles.ROAD_SPEED
		pos = end
	var points:int = game.world.targets.get(target,{}).get("points",0)
	_cached.append({"title":title,"at":time,"until":time+seconds,"pos":pos,"road":road,"target":target,"points":points})

func schedule() -> Array:
	var m := state()
	if m.is_empty():
		return []
	var stamp := [m.start,m.detour]
	if stamp==_stamp:
		return _cached
	_stamp = stamp
	_cached = []
	_add("Camp 47",[POST],STOP)
	_add("Motor pool",[JUNCTION,Vector3(7,0,-24)],6)
	_add("Village",[JUNCTION,Vector3(0,0,-60)],9)
	_add("Farm",[Vector3(0,0,-56),Vector3(55,0,-56)],8)
	if m.detour:
		# If the crossing failed en route, include the ground the courier
		# already covered and his return to the farm road in the timetable.
		var bypass:Array = m.get("turnback",[]).duplicate()
		bypass.append_array([Vector3(-65,0,-56),WEST])
		_add("West diversion",bypass,4)
		_add("South junction",[Vector3(-65,0,61),SOUTH],6)
	else:
		_add("East bridge",[Vector3(61,0,-56),Vector3(61,0,0)],7,"bridge")
		_add("South junction",[Vector3(61,0,61),SOUTH],6)
	_add("Signals bunker",[Vector3(-65,0,61),Vector3(-65,0,13)],8,"bunker")
	_add("Military depot",[Vector3(-65,0,-6)],8,"depot")
	_add("Airfield hangar",[Vector3(-65,0,-56),Vector3(-61,0,-56)],9,"hangar")
	return _cached

func start():
	if not state().is_empty():
		return
	var id:int = game.vehicles.spawn("bike",ORIGIN,PI)
	game.vehicles.autopilot(id,[POST],"courier",true)
	game.vehicles.cargo(id,true)
	game.clock.mail = {"start":game.clock.elapsed,"car":id,"phase":"inbound","packet":game.rng.randf()<.67,
		"index":0,"detour":game.clock.destroyed.has("bridge"),"leave":0.0,"fuse":-1.0}
	game.tell("Motorcycle post! Meet the courier in the yard.","dispatch")

func near(p) -> bool:
	var m := state()
	if m.get("phase")!="post" or absf(p.position.y)>.35:
		return false
	var eye:Vector3 = p.position+Vector3.UP*1.45
	var target:Vector3 = schedule()[m.index].pos+Vector3.UP
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	return eye.distance_to(target)<2.85 and aim.dot(eye.direction_to(target))>.62 and game.clear_line(eye,target)

func action(id:int,p,key:String) -> bool:
	if not near(p):
		return false
	var m := state()
	if key=="ride":
		return true
	if key=="use":
		var reason:String = game.intel.pickup_problem(p)
		if not m.packet:
			game.tell("No dispatch, just socks.","ping",id)
		elif reason!="":
			game.tell(reason,"error",id)
		elif not game.patrol.stop_theft(p,"Stealing dispatch") and game.inventory.give(p,"file"):
			m.packet = false
			game.tell("Intercepted a dispatch. Take it to the spy or radio.","wood")
		return true
	if game.sabotage.adjust(p,key):
		return true
	var slot := ["left","right"].find(key)
	if slot<0 or p.state.hands[slot]!="demolition":
		return false
	if m.fuse>0:
		game.tell("There’s already a ticking parcel.","error",id)
	elif not game.patrol.stop_theft(p,"Rigging the satchel"):
		game.inventory.take(p,slot)
		m.fuse = game.clock.elapsed+game.sabotage.selected(p)
		game.tell("Special delivery! The satchel is ticking.","ping")
	return true

func hint(p) -> String:
	if not near(p):
		return ""
	var m := state()
	var line := "F   Steal packet" if m.packet else "No packet"
	if m.fuse>0:
		return line+"   •   Hold L   Schedule\nSpecial delivery in %.1fs"%maxf(0,m.fuse-game.clock.elapsed)
	var slot:int = p.state.hands.find("demolition")
	var order:String = "Bring a Demo bomb" if slot<0 else game.inventory.button(slot)+"   Plant Demo bomb"
	return line+"   •   Hold L   Schedule   •   Leaves in %.1fs\n%s    /    [  ]   %ds    •    Shift for 10s steps"%[maxf(0,m.leave-game.clock.elapsed),order,game.sabotage.selected(p)]

func _finish(m:Dictionary):
	game.vehicles.despawn(m.car)
	game.clock.erase("mail")

func tick():
	var m := state()
	if m.is_empty():
		return
	var c:Dictionary = game.vehicles.get_car(m.car)
	if c.is_empty():
		game.clock.erase("mail")
		return
	if m.fuse>0 and game.clock.elapsed>=m.fuse:
		game.sabotage.blast(c.pos+Vector3.UP)
		_finish(m)
		return
	if not m.detour and m.index<=4 and game.clock.destroyed.has("bridge"):
		m.detour = true
		if m.index==4:
			if c.pos.z>=-7:
				_finish(m)
				game.tell("Bridge out! The post run was cancelled.","ping")
				return
			var bend := Vector3(61,0,-56)
			m.turnback = [c.pos] if c.pos.z<=-56 else [bend,c.pos,bend]
			game.vehicles.autopilot(m.car,[bend,Vector3(-65,0,-56),WEST] if c.pos.z> -56 else [Vector3(-65,0,-56),WEST],"courier",true)
		game.tell("Bridge out! The courier has changed his route.","ping")
	var stops := schedule()
	if m.phase=="post":
		if game.clock.elapsed<m.leave:
			return
		m.index += 1
		m.phase = "route"
		var route:Array = stops[m.index].road if m.index<stops.size() else LAST
		game.vehicles.autopilot(m.car,route,"courier",true)
	elif c.route.is_empty():
		if m.index>=stops.size():
			_finish(m)
			if m.fuse>0:
				game.tell("The courier left the district before the timer ran out.","error")
			return
		m.phase = "post"
		m.leave = stops[m.index].until
		if m.index==0:
			game.tell("Mail call! Hold L at the bike for the schedule.","ping")
