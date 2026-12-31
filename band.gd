extends RefCounted
## One host clock per camp, independent of who started the tune. The snapshots
## carry the downbeat and each active hand, never audio or individual notes.
const SONGS := [
	{"id":"boots","title":"Boots on Backwards","bpm":120.0,"beats":64},
	{"id":"soup","title":"Seconds for Soup","bpm":100.0,"beats":48},
	{"id":"socks","title":"The Missing Sock","bpm":112.5,"beats":48}
]
const HEARING := 13.0
const FRONT_ROW := 3.2
# Remaining sight range and hand recognition per nearby player. Diminishing
# returns leave a point-blank witness even with all six prisoners performing.
const ATTENTION := [1.0,0.90,0.83,0.77,0.72,0.68,0.65]
var game

func _init(owner):
	game = owner

func has_instrument(p) -> bool:
	for item in p.state.hands:
		if item in game.economy.INSTRUMENTS:
			return true
	return false

func select(p):
	if has_instrument(p) and not game.clock.has("band"):
		p.state.tune = (p.state.tune+1)%SONGS.size()

func play(p,slot:int):
	if slot not in [0,1] or p.state.hands[slot] not in game.economy.INSTRUMENTS:
		return
	if not game.clock.has("band"):
		game.clock.band = {"song":p.state.tune,"start":game.clock.elapsed}
	p.state.play_slot = slot
	p.state.busy = 0.0

func stop(p):
	if p.state.play_slot>=0:
		p.state.play_slot = -1
		trim()

func trim():
	if not game.clock.has("band"):
		return
	# Handles a dropped, confiscated or stored instrument and automatic ladder grabs.
	var playing := false
	for p in game.players.values():
		var s = p.state
		if s.play_slot<0:
			continue
		if p.ladder.active() or not s.fence.is_empty() or s.jail>0 or s.capture>0 or s.hands[s.play_slot] not in game.economy.INSTRUMENTS:
			s.play_slot = -1
		else:
			playing = true
	if not playing:
		game.clock.erase("band")
		for g in game.patrol.guards:
			leave(g)

func song(p) -> Dictionary:
	return SONGS[game.clock.band.song if game.clock.has("band") else p.state.tune]

func beat() -> float:
	if not game.clock.has("band"):
		return 0.0
	return (game.clock.elapsed-game.clock.band.start)*SONGS[game.clock.band.song].bpm/60.0

static func attention(g) -> float:
	return ATTENTION[mini(g.get("musicians",0),ATTENTION.size()-1)]

static func leave(g):
	if g.erase("musicians"):
		g.erase("clapping")
		g.repath = 0.0

# Run only on the host. A show in a tunnel or on the far side of a building
# cannot occupy a patrol. A new investigation immediately breaks the spell.
func listen(index:int,dt:float) -> bool:
	var patrol = game.patrol
	var g = patrol.guards[index]
	if not game.clock.has("band") or game.clock.phase!="FREE":
		leave(g)
		return false
	if g.dog or g.bribe>0 or g.fetching or g.called or patrol.unconscious(g) or patrol.level(g)!=patrol.Level.CASUAL:
		leave(g)
		return false
	var count := 0
	var closest := INF
	var target := Vector3.ZERO
	for p in game.players.values():
		if p.state.play_slot<0 or p.position.y< -0.55 or not patrol.on_beat(g,p.position):
			continue
		var distance:float = g.pos.distance_to(p.position)
		if distance>HEARING or not game.clear_line(g.pos+Vector3.UP*1.45,p.position+Vector3.UP*1.18):
			continue
		count += 1
		if distance<closest:
			closest = distance
			target = Vector3(p.position.x,0,p.position.z)
	if count==0:
		leave(g)
		return false
	g.musicians = count
	g.clapping = patrol.follow(index,target,dt,2.35,FRONT_ROW)
	if g.clapping:
		var toward:Vector3 = target-g.pos
		g.yaw = atan2(-toward.x,-toward.z)
	return true
