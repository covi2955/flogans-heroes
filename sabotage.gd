extends Node3D
## One damage ledger for deliveries and charges a player sets by hand.
const Gear = preload("res://gear.gd")
const RANGE := 9.0
const DEFAULT_TIMER := 30
const MAX_TIMER := 180
var game
var markers := {}
var _previous := {}

func _init(owner):
	game = owner

func _ready():
	restore()
	for id in game.world.targets:
		var data:Dictionary = game.world.targets[id]
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 34
		label.outline_size = 8
		label.pixel_size = .005
		label.position = data.pos+Vector3.UP*.9
		add_child(label)
		var alarm := Node3D.new()
		add_child(alarm)
		var art := Gear.new()
		art.equipment(alarm,"demolition")
		art.finish()
		alarm.rotation.y = data.yaw
		alarm.position = data.pos + alarm.basis.z * .24 - Vector3.UP * .21
		alarm.scale = Vector3.ONE*1.65
		alarm.hide()
		label.hide()
		markers[id] = {"label":label,"alarm":alarm}

func restore():
	var c:Dictionary = game.clock
	if not c.has("destroyed"):
		c.destroyed = {}
	if not c.has("charges"):
		c.charges = {}
	_sync()

func _sync():
	var down:Dictionary = game.clock.destroyed
	if _previous==down:
		return
	game.world.update_targets(down)
	if game.link.host:
		game.patrol.invalidate_grid()
	_previous = down.duplicate()

func new_day():
	game.clock.destroyed.clear()
	_sync()

func selected(p) -> int:
	return p.state.get("mail_timer",DEFAULT_TIMER)

func adjust(p,key:String) -> bool:
	var change:int = {"timer_down":-1,"timer_up":1,"timer_less":-10,"timer_more":10}.get(key,0)
	if not change:
		return false
	p.state.mail_timer = clampi(selected(p)+change,1,MAX_TIMER)
	return true

func targeted(p) -> String:
	var eye:Vector3 = p.position+Vector3.UP*(1.18 if p.sneak else 1.61)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	for id in game.world.targets:
		var point:Vector3 = game.world.targets[id].pos
		if eye.distance_to(point)<=3.1 and eye.direction_to(point).dot(aim)>.61 and (game.clock.destroyed.has(id) or game.clear_line(eye,point)):
			return id
	return ""

func hint(p) -> String:
	var id := targeted(p)
	if id=="":
		return ""
	if game.clock.destroyed.has(id):
		return "Already destroyed   •   Repairs at midnight"
	if game.clock.charges.has(id):
		return "Demo bomb set   •   %.1fs"%maxf(0,game.clock.charges[id].at-game.clock.elapsed)
	var slot:int = p.state.hands.find("demolition")
	var info:Dictionary = game.world.targets[id]
	if slot<0:
		return "%s   •   %d intel\nBring a Demo bomb from the chemist station."%[info.title,info.points]
	return "%s   Place Demo bomb on %s\n[  ]   Set timer   %ds    •    Shift for 10s steps"%[game.inventory.button(slot),info.title,selected(p)]

func action(id:int,p,key:String) -> bool:
	var slot := ["left","right"].find(key)
	if slot>=0 and p.state.hands[slot]!="demolition":
		return false
	var target := targeted(p)
	if target=="":
		return false
	if slot<0:
		return adjust(p,key)
	if game.clock.destroyed.has(target) or game.clock.charges.has(target):
		game.tell("Already hit or armed. Save your bomb!","error",id)
	elif not game.patrol.stop_theft(p,"Planting a bomb"):
		game.inventory.take(p,slot)
		game.clock.charges[target] = {"at":game.clock.elapsed+selected(p)}
		game.tell("%s armed   /   %ds"%[game.world.targets[target].title,selected(p)],"ping")
	return true

# One shared event at the actual detonation, even on a near miss. Never
# use the thrown alarm clock's delayed lure or a second puff at the target.
func blast(point:Vector3):
	game.patrol._event("demolition",PackedVector3Array([point]))
	game.patrol.noise(point,32.0)
	for id in game.world.targets:
		var data:Dictionary = game.world.targets[id]
		if game.clock.destroyed.has(id) or point.distance_to(data.pos)>RANGE:
			continue
		game.clock.destroyed[id] = true
		game.clock.charges.erase(id)
		game.intel.data.score += data.points
		game.tell("%s down! +%d team intel"%[data.title,data.points],"")
		_sync()
		return
	game.tell("Off target! Patrols heard the blast.","")

func tick():
	for id in game.clock.charges.keys():
		if game.clock.elapsed>=game.clock.charges[id].at:
			game.clock.charges.erase(id)
			blast(game.world.targets[id].pos)

func render():
	_sync()
	for id in markers:
		var marker:Dictionary = markers[id]
		var data:Dictionary = game.world.targets[id]
		var timer:Dictionary = game.clock.charges.get(id,{})
		var label:Label3D = marker.label
		marker.alarm.visible = not timer.is_empty()
		label.visible = (not game.clock.destroyed.has(id) and game.me.position.distance_to(data.pos)<17
			and game.me.position.y>-.45)
		if label.visible:
			label.modulate = Color("ffca68") if timer.is_empty() else Color("ff9171")
			label.text = "◆ "+data.title+"   /   "+("%d pts"%data.points if timer.is_empty() else "%.1fs"%maxf(0,timer.at-game.clock.elapsed))
