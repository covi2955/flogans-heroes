extends RefCounted
## A kennel slot belongs to a single dog. The dog's saved handler index is
## stable as reinforcements append pairs to the original patrol roster.
const FETCH_RADIUS := 6.0
const GATE_REACH := 1.4
const DOG_SLOTS := [2,5,7]
const HOME := [Vector3(-5,0,15), Vector3(-3,0,15), Vector3(-1,0,15)]

static func settle(dog:Dictionary,slot:int):
	dog.duty = "kennel"
	dog.handler = -1
	dog.pos = HOME[slot]
	dog.yaw = 0.0
	dog.speed = 0.0
	dog.repath = 0.0
	dog.alert = 0.0
	dog.shock = 0.0
	dog.sniff = 0.0
	dog.checking = false
	dog.survey = false

static func _recalled(patrol,dog:Dictionary,slot:int):
	patrol.dismiss(dog)
	dog.handler = -1
	dog.sniff = 0.0
	dog.speed = 0.0
	if dog.duty=="fetch":
		settle(dog,slot)
	else:
		dog.duty = "return"

static func _release(patrol,dog:Dictionary,guard:Dictionary):
	dog.duty = "escort"
	dog.repath = 0.0
	guard.fetching = false
	guard.repath = 0.0
	patrol.game.tell("%s calls %s out of the kennel!" % [guard.label,dog.label],"bark")

static func _eligible(patrol,g:Dictionary) -> bool:
	return not g.dog and not g.village and g.bribe<=0 and not patrol.unconscious(g) and g.phase!="recover"

# Reserve at most one dog per handler. A bone buys a reprieve for that
# investigation even when more dogs are waiting in the kennel.
static func dispatch(patrol):
	var global_response:bool = patrol.game.security.response_active()
	var requests := {}
	for index in patrol.guards.size():
		var guard:Dictionary = patrol.guards[index]
		if guard.dog:
			continue
		guard.fetching = false
		var level:int = patrol.level(guard)
		if not _eligible(patrol,guard) or (not global_response and level==patrol.Level.CASUAL):
			guard.called = false
			continue
		if global_response or level>=patrol.Level.ALERT or patrol.security_tier==patrol.game.security.Tier.HIGH:
			requests[index] = level
	for slot in patrol.security_tier+1:
		var dog:Dictionary = patrol.guards[DOG_SLOTS[slot]]
		if dog.duty not in ["escort","fetch"]:
			continue
		if dog.bribe>0 or not requests.has(dog.handler):
			_recalled(patrol,dog,slot)
			continue
		var handler:Dictionary = patrol.guards[dog.handler]
		if dog.duty=="fetch":
			if global_response or requests[dog.handler]>=patrol.Level.ALERT or handler.pos.distance_to(dog.pos)<=GATE_REACH:
				_release(patrol,dog,handler)
			else:
				handler.fetching = true
		requests.erase(dog.handler)
	# Prioritise a direct sighting over a general search or a hunch. A
	# concerned guard has to be close and walk over to fetch the dog.
	var order := requests.keys()
	order.sort_custom(func(a,b): return requests[a]>requests[b])
	for index in order:
		var guard:Dictionary = patrol.guards[index]
		if guard.called:
			continue
		var fetch:bool = not global_response and requests[index]==patrol.Level.CONCERNED
		var chosen := {}
		var best := INF
		for slot in patrol.security_tier+1:
			var dog:Dictionary = patrol.guards[DOG_SLOTS[slot]]
			if dog.duty!="kennel" or dog.bribe>0:
				continue
			var distance:float = guard.pos.distance_to(dog.pos)
			if distance<best and (not fetch or distance<=FETCH_RADIUS):
				best = distance
				chosen = dog
		if chosen.is_empty():
			continue
		guard.called = true
		chosen.handler = index
		if fetch and best>GATE_REACH:
			guard.fetching = true
			guard.repath = 0.0
			chosen.duty = "fetch"
		else:
			_release(patrol,chosen,guard)

static func fetch(patrol,index:int,dt:float):
	for slot in patrol.security_tier+1:
		var dog:Dictionary = patrol.guards[DOG_SLOTS[slot]]
		if dog.handler==index:
			patrol.follow(index,dog.pos,dt,2.65,1.0)
			return

# Only an escort can sniff out contraband and shafts. Returning dogs go
# straight home using the same collision grid and never inherit a patrol.
static func walk(patrol,index:int,dt:float) -> bool:
	var dog:Dictionary = patrol.guards[index]
	if dog.duty=="escort":
		var handler:Dictionary = patrol.guards[dog.handler]
		var target:Vector3 = handler.pos
		target.y = 0.0
		patrol.follow(index,target,dt,7.5 if handler.chase=="run" else 4.4,1.0)
		return true
	if dog.duty=="return":
		var slot := DOG_SLOTS.find(index)
		if patrol.follow(index,HOME[slot],dt,3.35,0.1):
			settle(dog,slot)
	return false
