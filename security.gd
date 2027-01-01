extends RefCounted
## Long-term camp security belongs to the host. A guard's current mood and
## the suspicion meter can cool off without undoing staffed posts.
enum Tier { LOW, MEDIUM, HIGH }
const NAMES := ["LOW","MEDIUM","HIGH"]
const MEDIUM_AT := 5
const HIGH_AT := 15
const INCIDENT_WINDOW := 60.0
const MISSED_CALL_MARKS := 2
# Allow for the corners of the 2.6 m tower base plus the pawn radius.
const SITE_CLEARANCE := 2.3
var game
var points := 0
var tier: int:
	get:
		return Tier.HIGH if points>=HIGH_AT else (Tier.MEDIUM if points>=MEDIUM_AT else Tier.LOW)
var delayed := {}
var _applied := Tier.LOW
var _last_event := -INCIDENT_WINDOW
var _severity := 0
var _emergency := false
var _retry_at := 0.0

func _init(camp):
	game = camp

func response_active() -> bool:
	return game.clock.phase=="SEARCH" or (_emergency and game.clock.phase=="ROLL CALL")

func _incident(severity:int):
	# A stop, an alarm and multiple witnesses can all describe one incident.
	# Charge only its highest severity. Consecutive alerts from the very same
	# active roll call do not keep adding points.
	if response_active():
		return
	if _severity==0 or game.clock.elapsed-_last_event>=INCIDENT_WINDOW:
		_severity = 0
		_last_event = game.clock.elapsed
	if severity>_severity:
		points = mini(HIGH_AT,points+severity-_severity)
		_severity = severity

func alert():
	_incident(1)

func alarm():
	_incident(2)
	_emergency = true

func stand_down():
	_emergency = false

func missed(missing:int):
	# One penalty for the team when roll call turns into a search.
	if missing>0:
		points = mini(HIGH_AT,points+MISSED_CALL_MARKS)

func _occupied(cell:Vector3i) -> bool:
	if game.terrain.cells.get(cell,{}).get("open",false):
		return true
	var center:Vector3 = game.center(cell)
	for p in game.players.values():
		if p.position.y>-1.0 and center.distance_to(Vector3(p.position.x,0,p.position.z))<SITE_CLEARANCE:
			return true
	for guard in game.patrol.guards:
		if guard.pos.distance_to(center)<SITE_CLEARANCE:
			return true
	return false

func _layout():
	if game.world.set_security(tier,delayed) and game.link.host:
		game.patrol.invalidate_grid()

func apply():
	# Never append a reinforcement inside the guard iteration itself.
	var changed := _applied!=tier
	if not changed and (delayed.is_empty() or game.clock.elapsed<_retry_at):
		return
	_retry_at = game.clock.elapsed+0.5
	if changed:
		game.patrol.set_security(tier)
		_applied = tier
		game.tell("Security raised to %s! Reinforcements have arrived." % NAMES[tier],"dispatch")
	for slot in tier:
		var id:String = game.world.TOWER_ORDER[game.world.INITIAL_TOWERS+slot]
		if game.world.props.has(id):
			continue
		if _occupied(game.terrain.cell_at(game.world.tower_site(id))):
			delayed[id] = true
		else:
			delayed.erase(id)
	_layout()

func snapshot() -> Dictionary:
	return {"points":points,"response":_emergency,"delayed":delayed}

func record() -> Dictionary:
	var data := snapshot()
	data.event = _last_event
	data.severity = _severity
	return data

func receive(data:Dictionary):
	points = clampi(data.get("points",0),0,HIGH_AT)
	_emergency = data.get("response",false)
	var pending:Dictionary = data.get("delayed",{})
	if tier!=_applied or delayed!=pending:
		_applied = tier
		delayed = pending.duplicate()
		_layout()

func restore(data:Dictionary):
	receive(data)
	# Older camps earned reinforcements at two and five marks. Keep the
	# marks but only retry blocked tower sites earned under the new rules.
	for i in range(game.world.INITIAL_TOWERS+tier,game.world.TOWER_ORDER.size()):
		delayed.erase(game.world.TOWER_ORDER[i])
	_last_event = data.get("event",-INCIDENT_WINDOW)
	_severity = data.get("severity",0)
	_retry_at = 0.0
	game.patrol.set_security(tier)
