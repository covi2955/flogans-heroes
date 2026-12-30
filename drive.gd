extends RefCounted
## Host-side belt graph. Only belts transmit torque. A conveyor is a load on
## its source shaft, even if the receiving bench has its own separate drive.
const MAX_SPAN := 6
const BOILER_POWER := 6
const MACHINE_LOAD := 2
const CONVEYOR_LOAD := 1
const TRAVEL_TIME := 1.25
const FEED_BATCHES := 2
const RETRY_TIME := 0.15
enum Switch { PLAIN, BOILER, BIN, AUTOMATIC, MANUAL }

var game
var links: Array = []:
	set(value):
		links = value
		_link_count = -1

# Rebuild islands when the wiring, switches, or doors change, never every
# physics frame. Derived data is local to the host. Save only the link array.
var _switches := {}
var _doors := {}
var _link_count := -1
var _conveyors := []
var _retry := 0.0


func _init(camp):
	game = camp


static func has_gear(job: Dictionary) -> bool:
	return job.kind in ["boiler","bin"] or (job.kind!="spa" and job.get("geared",false))


func _find(a: Vector3i, b: Vector3i, kind: String) -> int:
	for i in links.size():
		var link = links[i]
		if link.kind==kind and ((link.a==a and link.b==b) or (kind=="belt" and link.a==b and link.b==a)):
			return i
	return -1


func _route(a: Vector3i, b: Vector3i, kind: String) -> String:
	if kind not in ["belt","conveyor"] or not game.machines.has_all([a,b]):
		return "Choose two installed machines or bins."
	var delta := b-a
	if a==b:
		return "Choose a different room."
	if delta.y!=0 or (delta.x!=0 and delta.z!=0):
		return "Choose a straight run on the same floor."
	var span := absi(delta.x)+absi(delta.z)
	if span>MAX_SPAN:
		return "Runs can span up to %d rooms."%MAX_SPAN
	var source: Dictionary = game.machines[a]
	var target: Dictionary = game.machines[b]
	if kind=="conveyor" and (source.kind in ["boiler","spa"] or target.kind in ["boiler","spa"]):
		return "Conveyors need a bin or production station at each end."
	if not has_gear(source):
		return "Fit a gear at the starting end first."
	if kind=="belt" and not has_gear(target):
		return "Fit a gear at the other end first."
	var step := delta.sign()
	var point := a
	for index in span+1:
		if not game.terrain.cells.has(point):
			return "Dig a clear passage first."
		if index>0 and game.tunnels.doors.get(point*2-step,false):
			return "Open the bulkhead first."
		if index>0 and index<span and (game.machines.has(point) or point==game.intel.data.radio):
			return "Another station is in the way."
		point += step
	return ""


func problem(a: Vector3i, b: Vector3i, kind: String) -> String:
	# Even a temporarily blocked line can be disconnected.
	if _find(a,b,kind)>=0:
		return ""
	if kind=="conveyor" and _find(b,a,kind)>=0:
		return "Disconnect the existing conveyor from its starting end first."
	return _route(a,b,kind)


func toggle(a: Vector3i, b: Vector3i, kind: String) -> String:
	var issue := problem(a,b,kind)
	if not issue.is_empty():
		return issue
	var index := _find(a,b,kind)
	if index>=0:
		links.remove_at(index)
	else:
		links.append({"a":a,"b":b,"kind":kind,"phase":0.0,"item":"","powered":false,"blocked":false})
	refresh()
	return ""


func crossing(cell: Vector3i) -> bool:
	for link in links:
		var delta: Vector3i = link.b-link.a
		var step := delta.sign()
		for i in range(1,absi(delta.x)+absi(delta.z)):
			if link.a+step*i==cell:
				return true
	return false


func discard(removed: Dictionary) -> void:
	# The middle of a span may collapse while both machines survive.
	for i in range(links.size()-1,-1,-1):
		var link = links[i]
		var delta: Vector3i = link.b-link.a
		var step := delta.sign()
		for j in absi(delta.x)+absi(delta.z)+1:
			if removed.has(link.a+step*j):
				links.remove_at(i)
				break
	refresh()


static func _switch(job: Dictionary) -> Switch:
	if not has_gear(job):
		return Switch.PLAIN
	if job.kind=="boiler":
		return Switch.BOILER
	if job.kind=="bin":
		return Switch.BIN
	return Switch.AUTOMATIC if job.get("auto",false) else Switch.MANUAL


func _changed() -> bool:
	if _link_count!=links.size() or game.machines.size()!=_switches.size() or game.tunnels.doors!=_doors:
		return true
	for cell in game.machines:
		if _switches.get(cell,-1)!=_switch(game.machines[cell]):
			return true
	return false


func refresh() -> void:
	_link_count = links.size()
	_switches.clear()
	_doors = game.tunnels.doors.duplicate()
	_conveyors.clear()
	_retry = 0.0
	var neighbors := {}
	for cell in game.machines:
		var job: Dictionary = game.machines[cell]
		_switches[cell] = _switch(job)
		job.supply = BOILER_POWER if job.kind=="boiler" else 0
		job.load = MACHINE_LOAD if _switches[cell]==Switch.AUTOMATIC else 0
		job.powered = false
		job.overloaded = false
		if _switches[cell]!=Switch.PLAIN:
			neighbors[cell] = []
	for link in links:
		link.phase = clampf(link.get("phase",0.0),0.0,1.0)
		link.item = link.get("item","")
		link.blocked = not _route(link.a,link.b,link.kind).is_empty()
		if link.blocked:
			continue
		if link.kind=="belt":
			neighbors[link.a].append(link.b)
			neighbors[link.b].append(link.a)
		else:
			game.machines[link.a].load += CONVEYOR_LOAD

	var seen := {}
	for cell in neighbors:
		if seen.has(cell):
			continue
		var island := [cell]
		seen[cell] = true
		var supply := 0
		var load := 0
		var index := 0
		while index<island.size():
			var at: Vector3i = island[index]
			index += 1
			supply += game.machines[at].supply
			load += game.machines[at].load
			for adjacent in neighbors[at]:
				if not seen.has(adjacent):
					island.append(adjacent)
					seen[adjacent] = true
		for at in island:
			var job: Dictionary = game.machines[at]
			job.supply = supply
			job.load = load
			job.overloaded = supply>0 and load>supply
			job.powered = supply>0 and load<=supply
	for link in links:
		link.powered = not link.blocked and game.machines[link.a].powered
		if link.powered and link.kind=="conveyor":
			_conveyors.append(link)


func _source(cell: Vector3i) -> Dictionary:
	var job: Dictionary = game.machines[cell]
	return job.input if job.kind=="bin" else job.output


func _accept(job: Dictionary, item: String) -> bool:
	if not game.workshops.can_load(job,item):
		return false
	if job.kind=="bin":
		return true
	# Leave room for other ingredients of a multi-material recipe.
	var need: int = game.workshops.input_target(job,item)
	return job.input.get(item,0)<need*FEED_BATCHES


# A moving package previews a transfer. The source owns it until arrival.
# Reserve on temporary counts so a splitter cannot offer one item twice, and
# a merge cannot promise the last free slot to two different belts.
func _dispatch() -> void:
	var sources := {}
	var targets := {}
	for in_flight in [true,false]:
		for link in _conveyors:
			if (link.item!="")!=in_flight:
				continue
			if not sources.has(link.a):
				sources[link.a] = _source(link.a).duplicate()
			if not targets.has(link.b):
				var dest: Dictionary = game.machines[link.b]
				targets[link.b] = dest.duplicate()
				targets[link.b].input = dest.input.duplicate()
			var available: Dictionary = sources[link.a]
			var target: Dictionary = targets[link.b]
			if in_flight:
				if available.get(link.item,0)<=0 or not _accept(target,link.item):
					link.item = ""
					link.phase = 0.0
					continue
			else:
				for item in available:
					if available[item]>0 and _accept(target,item):
						link.item = item
						break
			if link.item!="":
				game.workshops.pop(available,link.item)
				game.workshops.push(target.input,link.item)
	_retry = RETRY_TIME


func _arrive() -> void:
	# Completed runs go last on the next dispatch. Splitters and merges each
	# take turns even when unrelated lines finish at exactly the same time.
	var waiting := []
	var completed := []
	for link in _conveyors:
		if link.item=="" or link.phase<0.999999:
			waiting.append(link)
			continue
		var source := _source(link.a)
		var target: Dictionary = game.machines[link.b]
		# A player may have collected the item or filled the destination.
		if source.get(link.item,0)>0 and _accept(target,link.item):
			game.workshops.pop(source,link.item)
			game.workshops.push(target.input,link.item)
		link.phase = 0.0
		link.item = ""
		completed.append(link)
	_conveyors = waiting+completed
	_retry = 0.0


func tick(dt: float) -> void:
	if _changed():
		refresh()
	if _conveyors.is_empty():
		return
	_retry -= dt
	while dt>0.000001:
		if _retry<=0:
			_dispatch()
		var step := dt
		var moving := false
		for link in _conveyors:
			if link.item!="":
				step = minf(step,(1.0-link.phase)*TRAVEL_TIME)
				moving = true
		if not moving:
			return
		var arrived := false
		for link in _conveyors:
			if link.item!="":
				link.phase += step/TRAVEL_TIME
				arrived = arrived or link.phase>=0.999999
		if arrived:
			_arrive()
		dt -= step
