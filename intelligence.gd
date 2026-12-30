extends Node
## A single physical packet per source and per courier. Only the host changes
## ownership. A visit limits acquisition, never the life of a stolen packet.
const Visit = preload("res://visit.gd")
const Equipment = preload("res://signals_model.gd")
const VISITS := [450,720,960,1200]
const VALUES := {"file":100,"dossier":400}
const SPY_PAY := {"file":8,"dossier":25}
const NAMES := {"file":"Office packet","dossier":"Large packet"}
const COPY_TIME := {"file":1.2,"dossier":2.0}
const REFILL := 90.0
const SEND_TIME := 5.0
const RADIO_COST := 80
const RADIO_WOOD := 3
const MAST_COST := 8
const MAST_WOOD := 2
const CABLE := 18.0

# Zero isn't a terrain cell. The mast uses the first cell BELOW its site.
const EMPTY := {"score":0,"handed":0,"sent":0,"next_file":0.0,"claimed":-1,
	"radio":Vector3i.ZERO,"antenna":Vector3i.ZERO}
var data := EMPTY.duplicate()
var game
var visit = Visit.new()
var models := {}
var last_visit := -1
var last_warning := -1

func _ready():
	game = get_parent()
	add_child(visit)
	for kind in ["radio","antenna"]:
		var model = Equipment.new()
		add_child(model)
		model.build(kind)
		model.hide()
		models[kind] = model

func visit_start() -> int:
	for minute in VISITS:
		if game.clock.time >= minute and game.clock.time < minute + Visit.DURATION:
			return minute
	return -1

func visit_id() -> int:
	var start := visit_start()
	return -1 if start<0 else game.clock.day*1440 + start

func age() -> float:
	var start := visit_start()
	return -1.0 if start<0 else game.clock.time - start

func next_visit() -> int:
	for minute in VISITS:
		if minute > game.clock.time:
			return minute
	return VISITS[0]+1440

func general_offer() -> int:
	var number := visit_id()
	return -1 if number==data.claimed else number

func available() -> String:
	if general_offer()>=0:
		return "dossier"
	return "file" if game.clock.elapsed>=data.next_file else ""

func update_view(dt:float):
	visit.display(age())
	var packet := available()
	game.world.set_intel_available(packet=="file",packet=="dossier")
	var active := operator_id()!=0
	for kind in models:
		var cell:Vector3i = data[kind]
		var model = models[kind]
		model.visible = cell!=Vector3i.ZERO
		if model.visible:
			model.position = game.center(cell) if kind=="antenna" else Vector3(cell)*3+Vector3(0,0,-0.98)
			model.animate(dt,active)

func operator_id() -> int:
	for id in game.players:
		if game.players[id].state.task=="send":
			return id
	return 0

func at_radio(p) -> bool:
	return data.radio!=Vector3i.ZERO and game.terrain.cell_at(p.position)==data.radio and absf(p.position.y-data.radio.y*3)<0.45

func install_radio(id:int,p):
	var cell:Vector3i = game.terrain.cell_at(p.position)
	if data.radio!=Vector3i.ZERO:
		game.tell("The team already has a radio. Hold I to locate it.","error",id)
	elif not game.room_free(p,cell):
		game.tell("The radio needs an empty braced room without a ladder.","error",id)
	elif not _can_wire(cell):
		game.tell("No yard site within %dm. Move closer to camp or dig shallower." % CABLE,"error",id)
	elif game.stock.cash<RADIO_COST or game.stock.wood<RADIO_WOOD:
		game.tell("Field radio   /   $%d and %d wood" % [RADIO_COST,RADIO_WOOD],"error",id)
	else:
		game.stock.cash -= RADIO_COST
		game.stock.wood -= RADIO_WOOD
		data.radio = cell
		game.tell("Radio built! Use 7 to hide a mast in the yard within %dm." % CABLE,"hammer")

func _can_wire(room:Vector3i) -> bool:
	# Check before charging the team. Radio rooms can be dug at any depth.
	for x in range(-7,8):
		for z in range(-5,6):
			var cell := Vector3i(x,-1,z)
			if game.center(cell).distance_to(Vector3(room)*3)<=CABLE and _clear_site(cell):
				return true
	return false

func _clear_site(cell:Vector3i) -> bool:
	var spot:Vector3 = game.center(cell)
	if not game.inside(spot) or game.world.in_bunker(spot) or game.Disguises.zone(cell)!="Camp yard":
		return false
	return not game.terrain.cells.get(cell,{}).get("open",false) and game.can_open(cell)

func mast_site(p) -> String:
	var cell:Vector3i = game.terrain.cell_at(p.position)
	if absf(p.position.y)>0.4:
		return "Stand on open ground in the yard."
	if data.antenna!=Vector3i.ZERO:
		return "Pack up antenna" if cell==data.antenna else "Pack up the old mast first."
	if data.radio==Vector3i.ZERO:
		return "Build an underground radio first."
	var spot:Vector3 = game.center(cell)
	if not _clear_site(cell):
		return "Find open yard space clear of hatches."
	if spot.distance_to(Vector3(data.radio)*3)>CABLE:
		return "Out of cable. Get within %dm of the radio." % CABLE
	return ""

func install_mast(id:int,p):
	var cell:Vector3i = game.terrain.cell_at(p.position)
	var issue := mast_site(p)
	if data.antenna==cell and absf(p.position.y)<=0.4:
		if game.patrol.stop_theft(p):
			return
		data.antenna = Vector3i.ZERO
		game.stock.wood += MAST_WOOD
		game.stock.cash += MAST_COST
		game.tell("Antenna packed up. Materials recovered.","wood")
	elif issue!="":
		game.tell(issue,"error",id)
	elif game.stock.cash<MAST_COST or game.stock.wood<MAST_WOOD:
		game.tell("Antenna   /   $%d and %d wood" % [MAST_COST,MAST_WOOD],"error",id)
	elif not game.patrol.stop_theft(p):
		game.stock.cash -= MAST_COST
		game.stock.wood -= MAST_WOOD
		data.antenna = cell
		game.tell("Antenna up! Take the packet to the radio.","hammer")

func mast_visible(g,cell:Vector3i) -> bool:
	if cell==Vector3i.ZERO or g.dog:
		return false
	# Patrol.visible adds eye height. Check to the crosspiece above the box.
	return game.patrol.visible(g,game.center(cell)+Vector3.UP*0.74,11.0 if game.clock.phase=="SEARCH" else 7.0)

func inspect_mast(g):
	if not mast_visible(g,data.antenna):
		return
	var site = game.center(data.antenna)
	data.antenna = Vector3i.ZERO
	game.patrol.investigate(g,site,true)
	game.raise_alarm(24)
	game.tell(g.label+" spotted the antenna! The radio is offline.","whistle")

func discard(removed:Dictionary):
	if removed.has(data.radio):
		data.radio = Vector3i.ZERO
		game.tell("The field radio was buried!","collapse")

func connected() -> bool:
	return data.antenna!=Vector3i.ZERO and data.radio!=Vector3i.ZERO and game.center(data.antenna).distance_to(Vector3(data.radio)*3)<=CABLE

func in_view(p) -> bool:
	if not Visit.watching(age()) or not game.office_restricted(p.position):
		return false
	return game.clear_line(Vector3(12.65,1.48,-12.15),p.position+Vector3.UP*1.48)

func _watched(p) -> bool:
	if Visit.watching(age()):
		game.patrol.report(p,"The commandant saw the theft!")
		return true
	return game.patrol.stop_theft(p)

func pickup_problem(p) -> String:
	if game.inventory.packet(p)!="":
		return "One packet per courier. Deliver or drop yours first."
	if game.inventory.free_slot(p)<0:
		return game.inventory.FULL
	return ""

func take(id:int,p):
	var packet := available()
	var problem := pickup_problem(p)
	if problem!="":
		game.tell(problem,"error",id)
	elif packet=="":
		game.tell("The in-tray is empty.","error",id)
	elif not _watched(p):
		p.state.task = packet
		p.state.finish = game.clock.elapsed + COPY_TIME[packet]

func send(id:int,p):
	var packet:String = game.inventory.packet(p)
	if packet=="":
		game.tell("Bring a packet from the commandant’s desk.","error",id)
	elif not connected():
		game.tell("No signal. Use 7 to set up the antenna within %dm." % CABLE,"error",id)
	elif operator_id()!=0:
		game.tell("The radio is in use.","error",id)
	else:
		p.state.task = "send"
		p.state.finish = game.clock.elapsed + SEND_TIME
		# A transmission belongs to the original packet in the original hand.
		p.state.transmission = {"item":packet,"slot":p.state.hands.find(packet)}
		game.tell("Sending to the Allies. Stay by the set.","radio",id)

func deliver(id:int,p,via_radio:bool):
	var packet:String = game.inventory.packet(p)
	if packet=="":
		game.tell("The American spy wants files from the northeast office.","ping",id)
		return
	game.inventory.take(p,p.state.hands.find(packet))
	data.score += VALUES[packet]
	data["sent" if via_radio else "handed"] += 1
	var route := "radioed the Allies" if via_radio else "reached the American spy"
	var bonus := ""
	if not via_radio:
		game.stock.cash += SPY_PAY[packet]
		bonus = "   +$%d" % SPY_PAY[packet]
	game.tell("%s %s!   +%d intel%s   /   Team %d" % [p.state.name,route,VALUES[packet],bonus,data.score],"coin")

func cancel(p):
	p.state.task = ""
	p.state.finish = 0.0
	p.state.erase("transmission")

func _progress(id:int,p):
	var s = p.state
	var task:String = s.task
	if task=="":
		return
	var sending := task=="send"
	var done:bool = game.clock.elapsed>=s.finish
	if s.capture>0 or s.jail>0 or p.ladder.active():
		cancel(p)
	elif sending:
		if not s.has("transmission") or s.hands[s.transmission.slot]!=s.transmission.item:
			cancel(p)
			game.tell("Transmission stopped. Keep the packet in hand.","error",id)
		elif not at_radio(p) or not connected():
			cancel(p)
			game.tell("Transmission interrupted. You still have the packet.","error",id)
		elif done:
			cancel(p)
			deliver(id,p,true)
	elif available()!=task:
		cancel(p)
		game.tell("That packet is gone.","error",id)
	elif game.focus(p)!="intel" or Vector2(p.velocity.x,p.velocity.z).length()>0.1:
		cancel(p)
		game.tell("Stay at the desk and keep the files in sight.","error",id)
	elif _watched(p):
		cancel(p)
	elif done:
		cancel(p)
		# Recheck capacity before consuming the one-off visit or desk refill.
		var problem := pickup_problem(p)
		if problem!="":
			game.tell(problem,"error",id)
			return
		if not game.inventory.give(p,task):
			return
		if task=="dossier":
			data.claimed = visit_id()
		else:
			data.next_file = game.clock.elapsed+REFILL
		game.tell("%s took the %s! Get it to the spy or radio." % [s.name,NAMES[task].to_lower()],"wood")

func tick(dt:float):
	var number := visit_id()
	if number!=last_visit:
		if number<0 and last_visit!=data.claimed:
			game.tell("The general left with the large packet.","error")
		last_visit = number
	var upcoming := next_visit()
	var stamp:int = game.clock.day*1440+upcoming
	if stamp!=last_warning and upcoming-game.clock.time<=25:
		last_warning = stamp
		game.tell("General due in %ds. Watch the commandant’s desk." % ceili(upcoming-game.clock.time),"ping")
	for id in game.players:
		var p = game.players[id]
		var s = p.state
		if in_view(p) and s.capture<=0 and s.jail<=0 and not s.wanted:
			s.seen = true
			s.exposure += dt
			if s.exposure>=1.5:
				game.patrol.report(p,"Spotted in the commandant’s office!")
		else:
			s.exposure = 0.0
		_progress(id,p)
