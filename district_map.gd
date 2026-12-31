extends Control
## The field map reads replicated positions. A crash marks the clearing, not
## the pilot hiding in it. A lost dossier reveals the itinerary, not its spot.
const Region = preload("res://region.gd")
const Mail = preload("res://mail_run.gd")
const Visit = preload("res://visit.gd")
const CENTER := Vector2(298,316)
const SCALE := 2.45
const CREAM := Color("fff0ca")
const YELLOW := Color("ffc459")
const GREEN := Color("86ead4")
const RED := Color("ff9374")
const SLATE := Color("122b35")
const EDGE := Color("356163")
var game
var strong:Font
var regular:Font

func setup(ui):
	game = ui.game
	ui.rect(ui.hud,self,-535,-307,1070,614,0.5,0.5)
	strong = ui.button_font
	regular = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func update(ui):
	visible = (ui.mode=="game" and Input.is_physical_key_pressed(KEY_O) and not ui.book.visible
		and not ui.emote_menu.visible and not ui.intel_ui.brief.visible)
	if visible:
		queue_redraw()

func _pos(point:Vector3) -> Vector2:
	return CENTER+Vector2(point.x,point.z)*SCALE

func _text(at:Vector2,line:String,points:int,color:Color,bold:=false):
	draw_string(strong if bold else regular,at,line,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)

func _pin(point:Vector3,title:String):
	var at := _pos(point)
	var wide := strong.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12
	draw_rect(Rect2(at-Vector2(wide*.5,24),Vector2(wide,21)),SLATE)
	_text(at+Vector2(6-wide*.5,-8),title,14,CREAM,true)
	draw_circle(at,3,CREAM)

func _terrain():
	var area := Rect2(39,57,518,518)
	draw_rect(area,Color("376156"))
	for grid in range(-100,101,20):
		draw_line(_pos(Vector3(grid,0,-105)),_pos(Vector3(grid,0,105)),EDGE)
		draw_line(_pos(Vector3(-105,0,grid)),_pos(Vector3(105,0,grid)),EDGE)
	for road in Region.ROADS:
		draw_line(_pos(Vector3(road.x,0,road.y)),_pos(Vector3(road.z,0,road.w)),Color("b6ab76"),5,true)
	draw_rect(Rect2(_pos(Vector3(-24,0,-18)),Vector2(48,36)*SCALE),Color("b89060"))
	draw_rect(Rect2(_pos(Vector3(-24,0,-18)),Vector2(48,36)*SCALE),CREAM,false,1.3)
	for x in [-12,12]:
		for z in [-9,9]:
			draw_rect(Rect2(_pos(Vector3(x,0,z))-Vector2(14,10),Vector2(28,20)),SLATE)
	draw_rect(area,Color("74978c"),false,2.0)
	_pin(Region.CONTACT,"SPY  /  EXTRACTION")
	_pin(Region.TOWN,"VILLAGE")
	_pin(Region.DEPOT+Vector3(-8,0,-6),"DEPOT")
	_pin(Region.FARM,"FARM")
	_pin(Region.AIRPORT,"AIRFIELD")
	_pin(Region.MOTOR_POOL,"MOTOR POOL")
	_pin(Region.VIP,"SOUTH WOODS")
	_text(CENTER+Vector2(-30,64),"CAMP 47",14,CREAM,true)
	_text(Vector2(522,87),"↑ N",15,CREAM,true)

func _marker(at:Vector3,color:Color,radius:float):
	draw_circle(_pos(at),radius+2,SLATE)
	draw_circle(_pos(at),radius,color)

func _traffic():
	var mail:Dictionary = game.missions.mail.state()
	if not mail.is_empty():
		var last := _pos(Mail.ORIGIN)
		for row in game.missions.mail.schedule():
			for waypoint in row.road:
				draw_dashed_line(last,_pos(waypoint),YELLOW,2.3,6)
				last = _pos(waypoint)
	for id in game.world.targets:
		var at := _pos(game.world.targets[id].pos)
		var title:String = {"depot":"DEPOT","bunker":"BUNKER","bridge":"BRIDGE","hangar":"HANGAR"}[id]
		if game.clock.charges.has(id):
			title += " %ds"%maxi(0,ceili(game.clock.charges[id].at-game.clock.elapsed))
		var x := at.x+14 if id=="bridge" else at.x-strong.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x-14
		if id!="depot" or game.clock.charges.has(id):
			_text(Vector2(x,at.y+5),title,12,CREAM,true)
		if game.clock.destroyed.has(id):
			_text(at+Vector2(-6,6),"×",24,CREAM,true)
		else:
			draw_arc(at,10,0,TAU,32,RED,2.7,true)
	var visit:Dictionary = game.intel.visit.state()
	if not visit.is_empty():
		for i in range(1,Visit.TOUR.size()):
			draw_line(_pos(Visit.TOUR[i-1]),_pos(Visit.TOUR[i]),YELLOW,2,true)
		if visit.phase not in ["drive","depart"]:
			_marker(visit.pos,YELLOW,4)
	for car in game.clock.get("vehicles",{}).values():
		_marker(car.pos,GREEN if car.stolen else YELLOW,4)
	var rescue:Dictionary = game.clock.get("rescue",{})
	if not rescue.is_empty():
		var spot:Vector3 = rescue.site if rescue.leader=="" and rescue.kind=="pilot" and not rescue.get("found",false) else rescue.pos
		draw_arc(_pos(spot),23,.0,TAU,40,YELLOW,2.7,true)
		_pin(spot,"PILOT" if rescue.kind=="pilot" else "VIP")
	for p in game.players.values():
		if p!=game.me:
			_marker(p.position,GREEN,4)
	var here := _pos(game.me.position)
	var front := Vector2.UP.rotated(-game.yaw)
	draw_colored_polygon(PackedVector2Array([here+front*13,here+front.rotated(2.35)*10,here,here+front.rotated(-2.35)*10]),Color.WHITE)

func _entry(y:int,title:String,lines:Array,active:bool):
	_text(Vector2(590,y),title,18,YELLOW if active else GREEN,true)
	for i in lines.size():
		_text(Vector2(590,y+26+i*21),lines[i],15,CREAM)
	draw_line(Vector2(590,y-26),Vector2(1030,y-26),EDGE)

func _orders():
	var c:Dictionary = game.clock
	var intel = game.intel
	var v:Dictionary = intel.visit.state()
	var office := "Take a packet from the commandant’s back desk."
	if intel.available()=="":
		office = "New papers expected in %ds."%ceili(intel.data.next_file-c.elapsed)
	elif intel.data.has("issued"):
		office = "Take a file from the office in %ds."%maxi(0,ceili(intel.data.issued+intel.WINDOW-c.elapsed))
	_entry(88,"OFFICE    /    100", [office,"Take files to the spy or transmit at a radio."],intel.available()!="")
	var status := "Follow his jeep to the yard, then watch his tour."
	if not v.is_empty():
		status = {"taken":"Your team took the dossier. Deliver it for points.",
			"loose":"Dossier missing! Search the yellow tour route.",
			"carried":"He has his papers. Watch for a dropped folder.",
			"recovered":"He recovered his dossier."}[v.packet]
	_entry(191,"GENERAL    /    400", [game.ui.intel_ui._countdown(),status,
		"F takes papers or steals a parked vehicle."],not v.is_empty())
	var m:Dictionary = game.missions.mail.state()
	var dispatch := "Daily departures at 07:00 and 16:00."
	var timing := "Hold L at the stopped bike for the timetable."
	if not m.is_empty():
		var stops:Array = game.missions.mail.schedule()
		var stop:String = stops[m.index].title if m.index<stops.size() else "Exit"
		dispatch = "Heading to "+stop if m.phase!="post" else "%s    /    Leaves in %.1fs"%[stop,maxf(0,m.leave-c.elapsed)]
		if m.fuse>0:
			timing = "Timer running    /    %.1f seconds"%maxf(0,m.fuse-c.elapsed)
	_entry(314,"DAILY TARGETS    /    %d OF %d"%[c.destroyed.size(),game.world.targets.size()],
		[dispatch,timing,"[  ] sets seconds. Plant a Demo bomb at a site or bike.",
		"Red rings are targets. All repair at midnight."],not m.is_empty())
	var rescue:Dictionary = c.get("rescue",{})
	var heading := "No one awaiting extraction."
	if not rescue.is_empty():
		heading = "%s    /    %ds left"%[rescue.name,ceili(rescue.wait)]
		if rescue.leader!="":
			heading += "    /    Following "+rescue.leader
	_entry(460,"EXTRACTION    /    800 PILOT   •   600 VIP", [heading,"F to follow or crouch and stay. Avoid the patrols.",
		"Take them to the spy in the woods north of town."],not rescue.is_empty())

func _draw():
	draw_rect(Rect2(-global_position,get_viewport_rect().size),Color("061519a1"))
	draw_rect(Rect2(Vector2.ZERO,size),SLATE)
	draw_rect(Rect2(Vector2.ZERO,size),YELLOW,false,2)
	_text(Vector2(38,38),"DISTRICT  47    /    DAY  %02d"%game.clock.day,22,YELLOW,true)
	_text(Vector2(590,38),"FIELD ORDERS",22,CREAM,true)
	_text(Vector2(887,38),"%d INTEL"%game.intel.data.score,20,GREEN,true)
	_terrain()
	_traffic()
	_orders()
	_text(Vector2(41,598),"White   You      Mint   Friends and stolen rides      Gold   Events",14,CREAM)
	_text(Vector2(590,578),"Release O to close    •    Camp time keeps running",16,GREEN,true)
