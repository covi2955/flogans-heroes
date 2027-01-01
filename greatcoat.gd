extends Node3D
## Two real players, a single apparent officer. Only the host accepts a partner,
## moves the pair and adjudicates salutes. Their ordinary hands stay intact.
const Officer = preload("res://greatcoat_model.gd")
const INVITE_TIME := 12.0
const REACH := 2.5
const GREET_RANGE := 5.5
const REPLY_TIME := 3.0
const PASSED_TIME := 12.0
const SALUTE_TIME := 1.45
const HEIGHT := 3.02
const DUCK_HEIGHT := 2.26
var game
var _models := {}
var _brim: Node3D
var _sleeve: Node3D
var _slot: Node3D
var _headroom := PhysicsShapeQueryParameters3D.new()

func _init(owner):
	game = owner
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = HEIGHT - DUCK_HEIGHT
	_headroom.shape = shape
	_headroom.collision_mask = 1

static func _state(p) -> Dictionary:
	var trick:Dictionary = p.state.get("trick",{})
	return trick if trick.get("kind")=="coat" else {}

func _partner(p):
	var other = game.players.get(_state(p).get("partner"))
	if other and game.players.get(_state(other).get("partner"))==p:
		return other
	return null

func _eligible(p) -> bool:
	var s = p.state
	return (absf(p.position.y)<0.16 and absf(p.velocity.y)<0.5
		and not p.ladder.active() and not s.wanted and s.jail<=0 and s.capture<=0
		and not s.get("uniform",false) and s.fence.is_empty() and s.task=="")

func _invitation(p):
	if not _eligible(p):
		return null
	var front := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	var best = null
	var aim := 0.57
	for other in game.players.values():
		if not _state(other).has("offer") or game.clock.elapsed>=_state(other).offer:
			continue
		var diff:Vector3 = other.position-p.position
		if diff.length()>REACH:
			continue
		var score := front.dot((diff+Vector3.DOWN*0.3).normalized())
		if score>aim and game.clear_line(p.position+Vector3.UP*1.4,other.position+Vector3.UP*1.2):
			best = other
			aim = score
	return best

func _blocked(foot:Vector3) -> bool:
	_headroom.transform = Transform3D(Basis.IDENTITY,foot+Vector3.UP*(HEIGHT+DUCK_HEIGHT)*0.5)
	return not get_world_3d().direct_space_state.intersect_shape(_headroom,1).is_empty()

func _join(id:int,p,driver):
	var bottom := _state(driver)
	# Floor snap can put a standing pawn a few millimetres lower than
	# their partner. Check the path for walls without testing the floor.
	var offset:Vector3 = driver.position-p.position
	offset.y = 0
	if (not _eligible(driver) or driver.state.hands[bottom.slot]!="greatcoat"
			or p.test_move(p.global_transform,offset)):
		game.tell("Find a clear spot beside your partner.","error",id)
		return
	if _blocked(driver.position):
		game.tell("Stand clear of the doorway first.","error",id)
		return
	bottom.erase("offer")
	bottom.partner = id
	bottom.salute = -10.0
	bottom.passed = {}
	bottom.challenge = {}
	bottom.duck = false
	bottom.bump = false
	game.begin_trick(p,{"kind":"coat","role":"top","partner":game.players.find_key(driver)})
	p.position = driver.position
	p.velocity = Vector3.ZERO
	game.tell("General %s is on parade!"%p.state.name,"ping")

func action(id:int,p,key:String) -> bool:
	var suit := _state(p)
	if not suit.is_empty():
		if key=="use":
			var other = _partner(p)
			if other:
				var driver = p if suit.role=="bottom" else other
				_challenge(driver,other if driver==p else p,_state(driver),true)
			leave(p)
		elif suit.role=="top" and key in ["left","right"]:
			var driver = _partner(p)
			if driver and game.clock.elapsed-driver.state.trick.salute>=SALUTE_TIME:
				driver.state.trick.salute = game.clock.elapsed
		return true
	if p.state.has("trick"):
		return false
	if key=="use":
		var driver = _invitation(p)
		if driver==null:
			return false
		_join(id,p,driver)
		return true
	var slot := ["left","right"].find(key)
	if slot<0 or p.state.hands[slot]!="greatcoat":
		return false
	if not _eligible(p) or _blocked(p.position):
		game.tell("Use the coat on clear ground while nobody is after you.","error",id)
		return true
	game.begin_trick(p,{"kind":"coat","role":"bottom","slot":slot,"offer":game.clock.elapsed+INVITE_TIME})
	p.velocity = Vector3.ZERO
	game.tell("%s needs a general! Face them and press F to climb aboard."%p.state.name,"ping")
	return true

func leave(p):
	var suit := _state(p)
	if suit.is_empty():
		return
	var other = _partner(p)
	p.state.erase("trick")
	p.velocity = Vector3.ZERO
	if other:
		other.state.erase("trick")
		other.velocity = Vector3.ZERO
		# Walk the rider down on a clear side. A crowded doorway can safely
		# dismount both at their shared foot position (pawns do not collide).
		var rider = p if suit.role=="top" else other
		for dir in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var offset:Vector3 = dir.rotated(Vector3.UP,other.yaw)*0.85
			var at:Vector3 = rider.position+offset
			if rider.test_move(rider.global_transform,offset):
				continue
			if game.clear_line(at+Vector3.UP*0.18,at+Vector3.DOWN*0.18):
				continue
			rider.position = at
			break

func restore():
	# Paired poses are transient. Both saved player positions are at ground
	# level and the folded coat is already in the owner's normal hand.
	for record in game.resume_state.values():
		if record.s.get("trick",{}).get("kind")=="coat":
			record.s.erase("trick")

func _expose(guard,driver,rider):
	leave(driver)
	rider.state.wanted = true
	rider.state.wanted_for = "Disguise exposed"
	game.patrol._accuse(guard,driver,false,rider.state.wanted_for)
	game.tell("%s counted four eyes under that cap!"%guard.label,"whistle")

## Called by patrol after the ordinary sight cone and geometry checks. The
## second pawn must not get an independent roll against the same witness.
func concealed(p,g) -> bool:
	var other = _partner(p)
	if not other or g.dog:
		return false
	var driver = p if _state(p).role=="bottom" else other
	var rider = other if driver==p else p
	var suit := _state(driver)
	driver.state.seen = true
	rider.state.seen = true
	if game.patrol.level(g)>=game.patrol.Level.ALERT or game.clock.phase=="SEARCH":
		_expose(g,driver,rider)
		return true
	if g.pos.distance_to(driver.position)>GREET_RANGE or suit.passed.get(g.label,-INF)>game.clock.elapsed:
		return true
	if suit.challenge.is_empty():
		suit.challenge = {"guard":g.label,"due":game.clock.elapsed+REPLY_TIME}
	return true

func _challenge(driver,rider,suit:Dictionary,dismount:=false):
	if suit.challenge.is_empty():
		return
	var witness:String = suit.challenge.guard
	for g in game.patrol.guards:
		if g.label!=witness:
			continue
		if (g.phase!="" or g.chase!="" or not game.patrol.visible(g,driver.position,GREET_RANGE+2.0)):
			break
		var toward:Vector3 = driver.position-g.pos
		g.yaw = atan2(-toward.x,-toward.z)
		g.pause = maxf(g.pause,0.18)
		var looking := Vector3.FORWARD.rotated(Vector3.UP,rider.yaw).dot(-toward.normalized())
		if dismount or game.patrol.level(g)>=game.patrol.Level.ALERT or game.clock.elapsed>=suit.challenge.due:
			_expose(g,driver,rider)
			return
		if game.clock.elapsed-suit.salute<SALUTE_TIME and looking>0.4:
			suit.passed[witness] = game.clock.elapsed+PASSED_TIME
			suit.challenge = {}
			g.pause = SALUTE_TIME
			game.tell("%s returns the salute. Carry on, General!"%witness,"ping")
		return
	suit.challenge = {}

func _march(driver,rider,suit:Dictionary,dt:float):
	var wish := Vector3(driver.axis.x,0,driver.axis.y).rotated(Vector3.UP,driver.yaw)
	if driver.input_age>0.35:
		wish = Vector3.ZERO
	var down:bool = driver.sneak and rider.sneak
	# Don't pop through the lintel if a player releases Ctrl mid-doorway.
	suit.duck = down or (suit.duck and _blocked(driver.position))
	var pace := 1.65 if suit.duck else 3.35
	var motion := wish*pace
	suit.bump = not suit.duck and _blocked(driver.position+motion*dt)
	if suit.bump:
		motion = Vector3.ZERO
	driver.velocity = motion
	driver.velocity.y = -2.0
	driver.move_and_slide()
	rider.position = driver.position
	rider.velocity = driver.velocity
	if driver.position.y< -0.15:
		leave(driver)
		return
	_challenge(driver,rider,suit)

func tick(dt:float):
	for driver in game.players.values():
		var suit := _state(driver)
		if suit.get("role")!="bottom":
			continue
		if driver.state.hands[suit.slot]!="greatcoat" or driver.state.wanted:
			leave(driver)
			continue
		if suit.has("offer"):
			if game.clock.elapsed>=suit.offer or not _eligible(driver):
				leave(driver)
			continue
		var rider = _partner(driver)
		if not rider or rider.state.wanted:
			leave(driver)
			continue
		_march(driver,rider,suit,dt)

func hint(p) -> String:
	var suit := _state(p)
	if suit.is_empty():
		if p.state.has("trick"):
			return ""
		var driver = _invitation(p)
		if driver:
			return "F   Climb onto %s’s shoulders\nYou’ll be the general. Face guards and salute."%driver.state.name
		return ""
	if suit.has("offer"):
		return "Waiting for a general   /   %ds\nHave a friend face you and press F   •   F   Cancel"%maxi(0,ceili(suit.offer-game.clock.elapsed))
	var top:bool = suit.role=="top"
	var bottom = _partner(p) if top else p
	if not bottom:
		return ""
	suit = _state(bottom)
	var prompt := "GENERAL   /   LMB   Salute" if top else "GREATCOAT   /   WASD   Steer"
	if not suit.challenge.is_empty():
		var response := "Face %s and salute with LMB!"%suit.challenge.guard if top else "%s expects a salute!"%suit.challenge.guard
		prompt = "%s   /   %.1fs"%[response,maxf(0,suit.challenge.due-game.clock.elapsed)]
	elif suit.bump:
		prompt = "Mind the hat! Both hold Ctrl to duck."
	return prompt+"\nBoth hold Ctrl to duck   •   F   Dismount"

func _camera(driver,rider,suit:Dictionary,actor:Node3D):
	game.hands.hide()
	var camera:Camera3D = game.cam
	var down:bool = suit.duck
	if rider.local:
		camera.position = driver.position+Vector3.UP*(1.94 if down else 2.59)
		_brim.show()
		var elapsed:float = game.clock.elapsed-suit.salute
		var lift := smoothstep(0.0,0.22,elapsed)*(1.0-smoothstep(1.1,SALUTE_TIME,elapsed))
		_sleeve.rotation.z = lerpf(-1.35,0.53,lift)
		return
	# Follow the driver from behind so both players can enjoy the disguise.
	# Use the collar slit whenever a wall leaves no room for a chase camera.
	var focus:Vector3 = driver.position+Vector3.UP*(1.25 if down else 1.58)
	var back := camera.global_basis.z
	var endpoint := focus+back*3.25
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focus,endpoint,1))
	if not hit.is_empty():
		endpoint = hit.position-back*0.25
	if (endpoint-focus).dot(back)<1.18:
		camera.position = driver.position+Vector3.UP*(1.06 if down else 1.34)
		_slot.show()
	else:
		camera.position = endpoint
		actor.show()

func render(dt:float):
	if _brim:
		_brim.hide()
		_slot.hide()
	for id in _models.keys():
		var driver = game.players.get(id)
		if not driver or _state(driver).get("role")!="bottom" or not _partner(driver):
			_models[id].queue_free()
			_models.erase(id)
	for id in game.players:
		var driver = game.players[id]
		var suit := _state(driver)
		if suit.get("role")!="bottom" or suit.has("offer"):
			continue
		var rider = _partner(driver)
		if not rider:
			continue
		for p in [driver,rider]:
			if not p.local:
				p.model.hide()
				p.tag.hide()
		if not _models.has(id):
			var model := Officer.new()
			add_child(model)
			model.dress(id,suit.partner)
			_models[id] = model
		var actor = _models[id]
		actor.position = driver.position
		actor.rotation.y = driver.yaw
		var elapsed:float = game.clock.elapsed-suit.salute
		actor.strut(dt,driver.velocity.length(),suit.duck,rider.yaw-driver.yaw,elapsed)
		actor.visible = not driver.local and not rider.local
		if driver.local or rider.local:
			if not _brim:
				_brim = Node3D.new()
				_slot = Node3D.new()
				game.cam.add_child(_brim)
				game.cam.add_child(_slot)
				_sleeve = Officer.tailor_view(_brim,_slot)
			_camera(driver,rider,suit,actor)
		for index in game.patrol.guards.size():
			var g:Dictionary = game.patrol.guards[index]
			var salute:float = game.clock.elapsed+PASSED_TIME-suit.passed.get(g.label,-INF)
			if salute<SALUTE_TIME and game.patrol.level(g)==0 and not game.patrol.unconscious(g):
				game.guard_models[index].emote_pose("salute",salute)
