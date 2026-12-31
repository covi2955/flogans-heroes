extends RefCounted
## Local readout of the host's intelligence state. No timers or awards run here.
const Visit = preload("res://visit.gd")
const DIRECTIONS := ["N","NE","E","SE","S","SW","W","NW"]
var ui
var game
var intel
var strip: Panel
var score: Label
var tracker: Panel
var visit_line: Label
var cargo: Label
var route: Label
var progress: Panel
var fill: ColorRect
var brief: Panel
var totals: Label
var sections := {}


func setup(owner):
	ui = owner
	game = ui.game
	intel = game.intel
	strip = ui.panel(ui.hud,-368,101,347,28,ui.SLATE,1)
	score = ui.label(strip,"",13,0,123,28,15,ui.GOLD,true)
	ui.label(strip,"Hold I   Briefing     O   Map",124,0,209,28,13,ui.MINT,true,2)
	# The notification feed has its own full-width row above this card.
	tracker = ui.panel(ui.hud,-368,164,347,88,ui.SLATE,1)
	visit_line = ui.label(tracker,"",14,4,320,25,15,ui.GOLD,true)
	cargo = ui.label(tracker,"",14,30,320,25,15,ui.MINT,true)
	route = ui.label(tracker,"",14,55,320,25,15)
	progress = ui.panel(ui.hud,-180,-146,360,12,ui.INK,0.5,1)
	fill = ui.rect(progress,ColorRect.new(),4,3,0,6)
	fill.color = ui.MINT
	brief = ui.panel(ui.hud,-516,-248,1032,496,Color("102a35fa"),0.5,0.5)
	ui.label(brief,"ALLIED INTELLIGENCE",27,14,474,56,30,ui.GOLD,true)
	totals = ui.label(brief,"",506,20,495,42,17,ui.PAPER,true,2)
	_section("office","COMMANDANT’S DESK",28,80)
	_section("visit","THE GENERAL",28,215)
	_section("spy","AMERICAN SPY",28,350)
	_section("radio","FIELD RADIO",530,80)
	_section("mast","ANTENNA",530,215)
	_section("stealth","ACT CASUAL",530,350)
	hide_all()


func _section(key:String,title:String,x:int,y:int):
	ui.label(brief,title,x,y,218,28,17,ui.MINT,true)
	sections[key] = {
		"info":ui.label(brief,"",x+216,y,252,28,16,ui.GOLD,true,2),
		"body":ui.label(brief,"",x,y+31,473,53,16),
		"status":ui.label(brief,"",x,y+84,473,27,16,ui.MINT,true),
	}


func _write(key:String,info:String,lines:String,status:String,warning:=false):
	var row = sections[key]
	row.info.text = info
	row.body.text = lines
	row.status.text = status
	row.status.add_theme_color_override("font_color",ui.HOT if warning else ui.MINT)


func hide_all():
	strip.hide()
	tracker.hide()
	progress.hide()
	brief.hide()


func _bearing(p,point:Vector3) -> String:
	var delta := Vector2(point.x-p.position.x,point.z-p.position.z)
	if delta.length() < 1.25:
		return "Here"
	var heading:String = DIRECTIONS[posmod(roundi(atan2(delta.x,-delta.y)/(PI/4)),8)]
	return "%s  %dm" % [heading,roundi(delta.length())]


func _countdown() -> String:
	var visit:Dictionary = intel.visit.state()
	if visit.is_empty():
		var wait:float = ceilf(game.missions.next_general())
		return "No visit scheduled" if not is_finite(wait) else "Due in %d:%02d" % [int(wait/60),ceili(wait)%60]
	return {"drive":"Arriving","brief":"At the desk","tour":"On tour","search":"Retracing steps",
		"waiting":"At the jeep","replacement":"New jeep","pool":"At motor pool","depart":"Leaving"}.get(visit.phase,"")


func _packet(name:String) -> String:
	return "%s   •   %d intel" % [intel.NAMES[name],intel.VALUES[name]]


func _button(p,packet:String) -> String:
	return game.inventory.button(p.state.hands.find(packet))


func _track(p):
	var carried:String = game.inventory.packet(p)
	var visit:Dictionary = intel.visit.state()
	var soon:bool = game.missions.next_general()<=25
	visit_line.visible = (not visit.is_empty() or soon) and ui.opportunities.current!="general"
	if not visit.is_empty():
		var label:String = {"taken":"Taken","carried":"Watch him","loose":"Dossier lost!","recovered":"Recovered"}[visit.packet]
		visit_line.text = "General   /   %s   •   %s" % [_countdown(),label]
		visit_line.add_theme_color_override("font_color",ui.PAPER if visit.packet=="taken" else ui.GOLD)
	elif soon:
		visit_line.text = "General due in %ds   /   North gate" % ceili(game.missions.next_general())
		visit_line.add_theme_color_override("font_color",ui.GOLD)
	tracker.visible = visit_line.visible or carried!=""
	cargo.visible = carried!=""
	route.visible = cargo.visible
	tracker.size.y = 35 if not cargo.visible else (86 if visit_line.visible else 60)
	if cargo.visible:
		cargo.position.y = 30 if visit_line.visible else 4
		route.position.y = cargo.position.y+24
		cargo.text = _button(p,carried)+"   /   "+_packet(carried)
		route.text = "Spy  "+_bearing(p,game.world.props.spy.pos)
		if intel.connected():
			route.text += "     •     Radio  "+_bearing(p,game.center(intel.data.radio))


func _lookout(p) -> String:
	for g in game.patrol.guards:
		if game.patrol.witnesses(g,p):
			return g.label+" can see you"
	return ""


func _timing() -> String:
	var age:float = intel.age()
	if age<0:
		return "No officers at the desk"
	var left := Visit.until_turn(age)
	if Visit.watching(age):
		return "Watched   •   Officers turn away in %.1fs" % left
	return "Officers facing away for %.1fs" % left


func _office(p):
	var packet:String = intel.available()
	var problem:String = intel.pickup_problem(p)
	if problem!="":
		ui.prompt.text = problem
		return
	if packet=="":
		ui.prompt.text = "Next office packet in %ds" % ceili(intel.data.next_file-game.clock.elapsed)
		return
	var cost:float = intel.COPY_TIME[packet]
	ui.prompt.text = "F   Take %s   /   %.1fs" % [_packet(packet),cost]
	var witness := _lookout(p)
	var age:float = intel.age()
	if Visit.watching(age):
		ui.prompt.text = "Desk watched   /   Taking files will raise the alarm"
		ui.hint.text = _timing()
	elif witness!="":
		ui.hint.text = witness+"!   •   Wait for the patrol to pass."
	elif age<0:
		ui.hint.text = "Stay still and keep the packet in sight."
	elif Visit.until_turn(age)<=cost:
		ui.hint.text = "Too little time. Wait for the next opening."
	else:
		ui.hint.text = _timing()+"   •   Stay still and keep looking at the packet."


func _task(p):
	var task:String = p.state.task
	var sending := task=="send"
	var duration:float = intel.SEND_TIME if sending else intel.COPY_TIME[task]
	var remaining := maxf(0.0,p.state.finish-game.clock.elapsed)
	progress.show()
	fill.size.x = (progress.size.x-8)*clampf(1.0-remaining/duration,0,1)
	var action:String = "Transmitting to the Allies" if sending else "Taking "+intel.NAMES[task].to_lower()
	ui.prompt.text = "%s   /   %.1fs" % [action,remaining]
	ui.hint.text = ("Stay by the radio" if sending else "Stay still and keep the packet in sight")+"     •     F   Cancel"


func _stations(p,focus:String):
	var packet:String = game.inventory.packet(p)
	if focus=="intel":
		_office(p)
	elif focus=="spy":
		ui.prompt.text = "%s   Hand over %s   /   +$%d" % [_button(p,packet),_packet(packet),intel.SPY_PAY[packet]] if packet!="" else "American spy   /   Bring a packet from the commandant’s desk."
	elif intel.at_radio(p):
		if not intel.connected():
			ui.prompt.text = "Radio offline   /   Hold I to check the antenna"
		elif intel.operator_id()!=0:
			ui.prompt.text = "Radio in use"
		elif packet=="":
			ui.prompt.text = "Radio ready   /   Bring a packet from the commandant’s desk."
		else:
			ui.prompt.text = "%s   Transmit %s   /   %ds" % [_button(p,packet),_packet(packet),intel.SEND_TIME]
	elif intel.data.antenna!=Vector3i.ZERO and intel.data.antenna==game.terrain.cell_at(p.position) and absf(p.position.y)<=0.4:
		if focus=="":
			ui.prompt.text = "7   Pack up antenna   /   Recover parts"
		else:
			ui.hint.text = "7   Pack up antenna   /   Recover parts"
	if intel.in_view(p):
		ui.hint.text = "Step back! The commandant can see you.   •   Officers turn away in %.1fs" % Visit.until_turn(intel.age())


func _site(p,cell:Vector3i) -> String:
	if cell==Vector3i.ZERO:
		var issue:String = intel.mast_site(p)
		if issue!="":
			return issue
		cell = game.terrain.cell_at(p.position)
		var witness := _lookout(p)
		if witness!="":
			return witness+". Wait to build."
	for g in game.patrol.guards:
		if intel.mast_visible(g,cell):
			return g.label+" can see this mast site."
	return ""


func _briefing(p):
	var data = intel.data
	totals.text = "%d by hand     /     %d by radio     /     %d team intel" % [data.handed,data.sent,data.score]
	var packet:String = intel.available()
	var tray := _packet(packet) if packet!="" else "New file in %ds" % ceili(data.next_file-game.clock.elapsed)
	_write("office",_bearing(p,game.world.props.intel.pos),
		"F at the back desk with one free hand.\nStand still and keep your eyes on the files.",tray)
	var v:Dictionary = intel.visit.state()
	var general := "Follow his jeep and camp tour. Use F to take the\ndossier before he comes back for it."
	if v.get("packet")=="taken":
		general = "Your team got the dossier. Deliver it by hand or\nradio, even after the general leaves."
	elif v.get("packet")=="loose":
		general = "He dropped his dossier! Search the route on O.\nHe’ll retrace his steps when he notices."
	_write("visit",_countdown(),general,_timing() if intel.age()>=0 else "400 intel   •   One dossier per visit",Visit.watching(intel.age()))
	var carried:String = game.inventory.packet(p)
	var button := _button(p,carried) if carried!="" else "Use the packet"
	_write("spy",_bearing(p,game.world.props.spy.pos),
		"%s at the blue mailbox north of town.\nSpy pays $%d per file or $%d per large packet." % [button,intel.SPY_PAY.file,intel.SPY_PAY.dossier],
		"Carrying   /   "+_packet(carried) if carried!="" else "No packet in hand")
	var radio:String = "Unbuilt"
	if data.radio!=Vector3i.ZERO:
		radio = "%s   •   %dm deep" % [_bearing(p,game.center(data.radio)),-data.radio.y*game.terrain.CELL]
	var status := "%s in the radio room   •   %ds" % [button,intel.SEND_TIME] if intel.connected() else "Offline   /   Link a radio and antenna"
	_write("radio",radio,
		"6   Use %d scrap and hold %d town components.\nUse an empty braced room without a ladder." % [intel.RADIO_SCRAP,intel.RADIO_COMPONENTS],status,not intel.connected())
	var mast:String = "Unbuilt" if data.antenna==Vector3i.ZERO else _bearing(p,game.center(data.antenna))
	var risk := _site(p,data.antenna)
	_write("mast",mast,
		"7   Build in the yard with %d scrap.\nStay within %dm of the radio. Press 7 to pack up." % [intel.MAST_SCRAP,intel.CABLE],
		risk if risk!="" else "Out of sight now. Watch for patrols.",risk!="")
	var witness := "Step back! The commandant can see you." if intel.in_view(p) else _lookout(p)
	_write("stealth","Ctrl   Sneak     /     Z   Blend in",
		"Carrying files draws attention. Salute in the office\nor read the paper in town. A capture costs the files.",
		witness if witness!="" else "No patrol watching you right now",witness!="")


func update(_dt:float,p,focus:String,show_hatch:bool):
	brief.visible = ui.mode!="station" and Input.is_physical_key_pressed(KEY_I) and not ui.book.visible and not ui.emote_menu.visible
	strip.visible = not brief.visible and not ui.book.visible
	progress.hide()
	if brief.visible:
		_briefing(p)
		ui.prompt.text = ""
		ui.hint.text = "Release I to close   •   The camp clock keeps running"
	if not strip.visible:
		tracker.hide()
		return
	score.text = "INTEL   %d" % intel.data.score
	_track(p)
	if p.state.task!="":
		_task(p)
	elif not show_hatch:
		_stations(p,focus)
