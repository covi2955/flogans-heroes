extends Node3D
## The operator must be inside the chalk circle. A successful pull accounts for
## one absent friend, once per stand-in per roll call. Only the host scores it.
const Model = preload("res://dummy_model.gd")
const RAISED := 0.8
const SNAP := 2.0
const REACH := 2.6
const LIMIT := 6
var game
var models := {}

func _init(owner):
	game = owner

func _all() -> Dictionary:
	return game.clock.get("dummies",{})

func new_call():
	for doll in _all().values():
		doll.erase("answered")

func restore():
	for doll in _all().values():
		doll.erase("operator")
		doll.erase("start")

func _inside(p) -> bool:
	return absf(p.position.y)<0.28 and p.position.length()<4.15

func _present(p) -> bool:
	return p.state.present or p.state.jail>0 or p.state.capture>0

func _absent(operator):
	for p in game.players.values():
		if p!=operator and not _present(p):
			if not game.at_roll_call(p):
				return p
	return null

func occupies(spot:Vector3) -> bool:
	for doll in _all().values():
		if absf(spot.x-doll.pos.x)<1.15 and absf(spot.z-doll.pos.z)<1.15:
			return true
	return false

func _plant(id:int,p,slot:int):
	var pos:Vector3 = p.position+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*1.3
	pos.y = 0.0
	if not _inside(p) or pos.length()>3.9:
		game.tell("Stand inside the roll-call circle and face inward.","error",id)
		return
	if _all().size()>=LIMIT:
		game.tell("That’s a full platoon. Pack a dummy first.","error",id)
		return
	for doll in _all().values():
		if doll.pos.distance_to(pos)<0.95:
			game.tell("Leave a little space between uniforms.","error",id)
			return
	var from := pos+Vector3.UP*1.8
	if game.clear_line(from,pos+Vector3.DOWN*0.1) or not game.clear_line(p.position+Vector3.UP,from):
		game.tell("Find solid ground for both boots.","error",id)
		return
	if not game.clock.has("dummies"):
		game.clock.dummies = {}
	var uid := 1
	while _all().has(uid):
		uid += 1
	game.inventory.take(p,slot)
	game.clock.dummies[uid] = {"pos":pos,"yaw":p.yaw+PI}
	game.tell("Ready for roll call. Hold F to pull the string when a friend is missing.","hammer",id)

func _target(p) -> int:
	if absf(p.position.y)>0.45:
		return 0
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	var best := 0.78
	var uid := 0
	for i in _all():
		var point:Vector3 = _all()[i].pos+Vector3.UP*1.3
		var delta := point-eye
		var score := delta.normalized().dot(aim)
		if delta.length()<REACH and score>best and game.clear_line(eye,point):
			uid = i
			best = score
	return uid

func _pulling(p) -> int:
	var state:Dictionary = p.state.get("trick",{})
	return state.uid if state.get("kind")=="dummy" else 0

func leave(p):
	var uid := _pulling(p)
	if uid:
		var doll:Dictionary = _all().get(uid,{})
		doll.erase("operator")
		doll.erase("start")
		p.state.erase("trick")

func _valid(doll,p) -> bool:
	return game.clock.phase=="ROLL CALL" and _inside(p) and p.position.distance_to(doll.pos)<REACH

func _release(id:int,p):
	var doll:Dictionary = _all().get(_pulling(p),{})
	if not doll.is_empty() and _valid(doll,p):
		var held:float = game.clock.elapsed-doll.start
		var friend = game.players.get(p.state.trick.friend)
		if held>=SNAP:
			_snap(doll)
		elif held<RAISED:
			game.tell("Higher! Wait for the arm to go up.","error",id)
		elif friend and not _present(friend):
			friend.state.present = true
			doll.answered = friend.state.name
			doll.wave = game.clock.elapsed
			game.tell("Private Straw reporting for %s!"%friend.state.name,"ping")
		else:
			game.tell("Already accounted for.","ping",id)
	leave(p)

func _snap(doll):
	doll.broken = game.clock.elapsed
	game.patrol.noise(doll.pos,11.0)
	game.raise_alarm(10.0)
	game.tell("That was his good arm! Repair the dummy for 1 scrap.","boing")

func action(id:int,p,key:String) -> bool:
	if _pulling(p):
		if key=="fence_stop":
			_release(id,p)
		elif key=="dig_stop":
			leave(p)
		return true
	if key in ["left","right"]:
		var slot := 0 if key=="left" else 1
		if p.state.hands[slot]!="dummy":
			return false
		_plant(id,p,slot)
		return true
	if key!="use":
		return false
	var uid := _target(p)
	if not uid:
		return false
	var doll:Dictionary = _all()[uid]
	if doll.has("operator"):
		game.tell("Someone else has the string.","error",id)
	elif doll.has("broken"):
		if game.stock.scrap>=1:
			game.stock.scrap -= 1
			doll.erase("broken")
			game.tell("As good as nearly new.","hammer",id)
		else:
			game.tell("Need 1 scrap to fix the arm.","error",id)
	elif game.clock.phase!="ROLL CALL":
		if game.inventory.give(p,"dummy"):
			_all().erase(uid)
		else:
			game.tell(game.inventory.FULL,"error",id)
	elif doll.has("answered"):
		game.tell("He already answered this roll call.","error",id)
	elif not _inside(p):
		game.tell("Step inside the chalk circle first.","error",id)
	else:
		var friend = _absent(p)
		if friend:
			game.begin_trick(p,{"kind":"dummy","uid":uid,"friend":game.players.find_key(friend)})
			p.velocity = Vector3.ZERO
			doll.start = game.clock.elapsed
			doll.operator = id
		else:
			game.tell("Nobody needs a stand-in.","ping",id)
	return true

func tick(_dt:float):
	for doll in _all().values():
		if not doll.has("operator"):
			continue
		var p = game.players.get(doll.operator)
		if not p:
			doll.erase("operator")
			doll.erase("start")
		elif not _valid(doll,p) or not game.players.has(p.state.trick.friend):
			leave(p)
		elif game.clock.elapsed-doll.start>=SNAP:
			_snap(doll)
			leave(p)

func hint(p) -> String:
	var uid := _pulling(p)
	var doll:Dictionary = _all().get(uid if uid else _target(p),{})
	if doll.is_empty():
		return ""
	if uid and doll.has("start"):
		var held:float = game.clock.elapsed-doll.start
		if held<RAISED:
			return "Hold F   •   Raising arm   %d%%"%int(100*held/RAISED)+"\nRelease when his hand is up"
		return "RELEASE F NOW!\nArm snaps in %.1fs"%maxf(0,SNAP-held)
	if doll.has("broken"):
		return "F   Repair the arm   /   1 scrap"
	if game.clock.phase!="ROLL CALL":
		return "F   Pack roll-call dummy\nHold F during roll call to cover a missing friend"
	if doll.has("answered"):
		return "Answered for "+doll.answered
	if doll.has("operator"):
		return "Someone’s pulling the string"
	var friend = _absent(p)
	if not friend:
		return "Waiting for an absentee"
	return "Hold F   Answer for "+friend.state.name+"\nRelease when his hand is up. Pull too long and it snaps!"

func render(_dt:float):
	for uid in models.keys():
		if not _all().has(uid):
			models[uid].queue_free()
			models.erase(uid)
	for uid in _all():
		var doll:Dictionary = _all()[uid]
		if not models.has(uid):
			var actor := Model.new()
			add_child(actor)
			actor.position = doll.pos
			actor.rotation.y = doll.yaw
			actor.build()
			models[uid] = actor
		models[uid].pose(doll,game.clock.elapsed,game.players.get(doll.get("operator",-1)),RAISED)
