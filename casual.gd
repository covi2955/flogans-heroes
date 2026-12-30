extends RefCounted
## The host checks the actual location and line of sight. Only a witnessed
## mismatch attracts attention, once per performance.
const OPTIONS := ["jacks","paper","coffee","salute"]
const TITLES := {"jacks":"Jumping jacks","paper":"Read the paper","coffee":"Sip coffee","salute":"Salute"}
const NATURAL := {
	"Yard":["jacks","salute"],
	"Village":["paper","coffee"],
	"Rec hall":["coffee","paper"],
	"Office":["salute"],
	"Barracks":["paper","coffee"],
	"Woods":["paper"],
}

static func area(pos:Vector3) -> String:
	if pos.y < -0.5:
		return "Underground"
	if preload("res://world.gd").in_bunker(pos):
		return "Bunker"
	if absf(pos.x)<24 and absf(pos.z)<18:
		if absf(absf(pos.x)-12)<6 and absf(absf(pos.z)-9)<4.5:
			if pos.z>0:
				return "Barracks" if pos.x<0 else "Klink"
			return "Rec hall" if pos.x<0 else "Office"
		return "Yard"
	if absf(pos.x)<=17 and pos.z<=-25 and pos.z>=-49:
		return "Village"
	return "Woods"

static func fits(p) -> bool:
	return p.state.emote in NATURAL.get(area(p.position),[])

static func stop(p):
	p.state.emote = ""
	p.state.emote_time = 0.0
	p.state.noticed = false

static func start(game,id:int,p,choice:String):
	if choice not in OPTIONS or choice==p.state.emote:
		stop(p)
		return
	if not NATURAL.has(area(p.position)) or not p.is_on_floor():
		game.tell("Find a spot above ground and stand still.","error",id)
		return
	stop(p)
	p.state.emote = choice
	p.state.hand = choice if choice in ["paper","coffee"] else ""
	p.state.busy = 0.0

static func tick(p,dt:float):
	if p.state.emote=="":
		return
	if p.axis.length_squared()>0.01 or p.ladder.active() or not p.is_on_floor():
		stop(p)
		return
	p.state.emote_time += dt
	if fits(p) and not p.state.wanted:
		p.state.heat = maxf(0,p.state.heat-dt*6.0)

static func observe(patrol,g,p) -> bool:
	if p.state.emote=="" or g.dog:
		return false
	if fits(p):
		if p.state.emote_time>=0.6 and g.alert>0 and g.interest.distance_to(p.position)<5.5:
			patrol.dismiss(g)
			patrol.game.tell(g.label+" goes back to patrol.","ping")
		return true
	if not p.state.noticed:
		p.state.noticed = true
		p.state.heat = minf(100,p.state.heat+22)
		patrol.game.raise_alarm(14)
		patrol.investigate(g,p.position)
		patrol.game.tell("%s finds that odd. Checking the %s!" % [g.label,area(p.position).to_lower()],"boing")
	return false
