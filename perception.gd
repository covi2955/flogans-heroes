extends RefCounted
## Host-only hand recognition. First sight earns one glance, then an independent
## glance per interval while the guard still sees the same prisoner. Breaking
## line of sight resets scrutiny. Never use the local player's camera or lamp.
const Band = preload("res://band.gd")
enum Result { NONE, GLIMPSE, HALT, RECOGNIZED }
const GLANCE_SECONDS := 1.25
const HALT_SECONDS := 1.8
const FOCUS := [1.0, 1.25, 1.55, 1.8]

var game
var rng := RandomNumberGenerator.new()
var lamps: Array[OmniLight3D] = []
var elapsed := 0.0
var previous := {}
var contacts := {}

func setup(owner):
	game = owner
	lamps.assign(game.world.find_children("*","OmniLight3D",true,false))

func reset():
	previous.clear()
	contacts.clear()

func tick(dt:float,scan:bool):
	elapsed += dt
	if scan:
		previous = contacts
		contacts = {}

func inspecting(g) -> bool:
	return contacts.has([g.label,g.inspection])

# Combine the sun's actual direction and time curve with local, unobstructed
# building lights. Shadowed corners and moonlight still leave a silhouette.
func illumination(point:Vector3) -> float:
	if game.night() and game.world.in_spotlight(point):
		return 1.0
	var light:float = game.daylight()
	if light>0 and not game.clear_line(point,point+game.sun.global_basis.z*32.0):
		light *= 0.48
	if light<1.0:
		for lamp in lamps:
			if not lamp.is_visible_in_tree() or lamp.omni_range<=0:
				continue
			var falloff := 1.0-point.distance_to(lamp.global_position)/lamp.omni_range
			var strength := clampf(falloff*lamp.light_energy,0.0,1.0)
			if strength>light and game.clear_line(point,lamp.global_position):
				light = strength
	return lerpf(0.32,1.0,light) * (0.85 if game.night() else 1.0)

# The head may be visible over a windowsill while one or both hands are hidden.
# Combine independent chances so a second item cannot conceal the first.
func hand_risk(g,p,items:Array=[]) -> float:
	var eye:Vector3 = g.pos+Vector3.UP*(0.58 if g.dog else 1.48)
	var unnoticed := 1.0
	for slot in 2:
		var base:float = game.inventory.risk(p.state.hands[slot])/100.0
		if base<=0:
			continue
		var offset := Vector3(-0.32 if slot==0 else 0.32,0.74 if p.sneak else 0.96,-0.36)
		if game.clear_line(eye,p.position+offset.rotated(Vector3.UP,p.yaw)):
			items.append(p.state.hands[slot])
			unnoticed *= 1.0-base
	return 1.0-unnoticed

func clarity(g,p) -> float:
	var delta:Vector3 = p.position-g.pos
	var distance := delta.length()
	var facing := delta.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,g.yaw))
	var view := 1.0-0.85*smoothstep(2.0,11.0,distance)
	if not g.dog and distance>2.0:
		view *= lerpf(0.58,1.0,smoothstep(0.43,0.95,facing))
	view *= illumination(p.position+Vector3.UP*(0.74 if p.sneak else 0.96))
	return view*(0.64 if p.sneak else 1.0)

static func chance(risk:float,view:float,level:int,watch:float) -> float:
	return clampf(risk*view*FOCUS[level]*(1.0+0.1*minf(watch,4.0)),0.0,1.0)

func observe(g,p,level:int,items:Array) -> int:
	# The patrol's sight cone and eye ray have already accepted this prisoner.
	var risk := hand_risk(g,p,items)
	if risk<=0:
		return Result.NONE
	var key := [g.label,p.state.name]
	var memory:Dictionary = previous.get(key,{"first":elapsed,"next":elapsed})
	contacts[key] = memory
	if elapsed<memory.next:
		if memory.get("items",[])==items:
			_show_glance(p,memory.probability)
		return Result.NONE
	memory.next = elapsed+GLANCE_SECONDS
	var watch:float = elapsed-memory.first
	var view := clarity(g,p)*Band.attention(g)
	var probability := chance(risk,view,level,watch)
	var distance:float = g.pos.distance_to(p.position)
	var close_check:bool = g.inspection==p.state.name and distance<=2.5
	if close_check:
		# Once he's asked to see your hands he knows exactly where to look.
		probability = maxf(probability,0.4+0.55*view)
	memory.items = items
	memory.probability = probability
	_show_glance(p,probability)
	var roll := rng.randf()
	if roll>=probability:
		return Result.NONE
	# A marginal success yields a glimpse. Identification also requires the
	# guard to be near enough to make out details, even on a very lucky roll.
	var confidence := view*(0.7+0.3*risk)+0.06*level+0.06*minf(watch,4.0)
	if close_check:
		confidence += 0.32
	var quality := roll/probability
	if distance<=3.5 and quality<smoothstep(0.68,0.98,confidence):
		return Result.RECOGNIZED
	if quality<smoothstep(0.15,0.72,confidence):
		memory.next = elapsed+HALT_SECONDS
		return Result.HALT
	return Result.GLIMPSE

# Show the highest actual detection chance among observers still in view.
# Reuse their last sample, without another random roll or visibility trace.
func _show_glance(p,probability:float):
	p.state.hand_glance = maxf(p.state.get("hand_glance",0.0),probability)
