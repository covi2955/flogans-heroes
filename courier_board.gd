extends Control
## Read-only field post copy of the host's schedule. Clock times are local
## camp time, while travel, dwell and timer settings are real seconds.
const PAPER := Color("fff1d2")
const INK := Color("142b35")
const MINT := Color("86ead4")
const GOLD := Color("ffc35a")
const TEAL := Color("086559")
const RUST := Color("a13e25")
const FADED := Color("7b7467")
const RULE := Color("d7c7a6")
const WIDTH := 1000
const HEIGHT := 632
const COLUMNS := [340,443,544,641,765,891]
const HEADINGS := ["ARRIVAL","DUE IN","TRAVEL","STAY","FUSE NOW","INTEL"]
var game
var _strong:Font
var _regular:Font
var _styles := {}
var _player

func setup(ui):
	game = ui.game
	_strong = ui.button_font
	_regular = ThemeDB.fallback_font
	ui.rect(ui.hud,self,-WIDTH/2,-HEIGHT/2,WIDTH,HEIGHT,0.5,0.5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 8
	hide()

func update(show_board:bool,p):
	visible = show_board
	_player = p if show_board else null
	if visible:
		queue_redraw()

func _box(rect:Rect2,color:Color,radius:=0):
	if not radius:
		draw_rect(rect,color)
		return
	var key := Vector2i(color.to_rgba32(),radius)
	if not _styles.has(key):
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(radius)
		box.bg_color = color
		_styles[key] = box
	draw_style_box(_styles[key],rect)

func _text(x:float,y:float,line:String,px:int,color:Color,bold:=false,centered:=false):
	var font := _strong if bold else _regular
	if centered:
		x -= font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	draw_string(font,Vector2(roundf(x),roundf(y)),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _paper():
	# Backboard, duplicate sheet and a sprung steel clip.
	var view := get_viewport_rect()
	_box(Rect2(-global_position,view.size),Color("061519a1"))
	_box(Rect2(5,18,WIDTH,HEIGHT-9),Color("10191a99"),16)
	_box(Rect2(0,9,WIDTH,HEIGHT-9),Color("593a2b"),16)
	_box(Rect2(0,8,WIDTH,HEIGHT-16),Color("966442"),16)
	_box(Rect2(24,31,954,580),Color("52382c"),3)
	_box(Rect2(24,26,954,581),Color("d2bc92"),3)
	_box(Rect2(20,23,958,581),PAPER,3)
	_box(Rect2(427,1,146,42),INK,7)
	_box(Rect2(430,0,140,39),Color("95a7a2"),6)
	_box(Rect2(431,1,138,5),Color("dfe4cc"),3)
	_box(Rect2(458,10,84,14),Color("40565a"),7)
	_box(Rect2(421,30,158,8),Color("c5d0bc"),4)
	for x in [442,558]:
		draw_circle(Vector2(x,16),4,Color("425456"))
		draw_line(Vector2(x-2,18),Vector2(x+2,14),Color("c5d0bc"),1.5,true)

func _time(minutes:float) -> String:
	# The simulation advances directly from midnight to reveille.
	var start:float = game.missions.START
	var clock := floori(start+fposmod(minutes-start,1440.0-start))
	return "%02d:%02d" % [clock/60,clock%60]

func _heading(c:Dictionary):
	# A winged envelope doubles as the field post insignia.
	for i in 3:
		_box(Rect2(45+i*5,63+i*6,22-i*5,3),TEAL)
	_box(Rect2(69,57,44,32),TEAL,3)
	draw_polyline(PackedVector2Array([Vector2(71,60),Vector2(91,76),Vector2(111,60)]),PAPER,2.5,true)
	_text(128,57,"FIELD POST    /    MOTORCYCLE SERVICE",13,TEAL,true)
	_text(126,90,"Courier timetable",29,INK,true)
	_text(721,77,"CAMP TIME",14,TEAL,true)
	_text(819,80,_time(c.time),23,INK,true)
	_box(Rect2(896,55,55,31),INK,5)
	_text(923,77,"L",19,PAPER,true,true)
	_text(924,101,"Release",13,INK,false,true)
	_box(Rect2(44,112,910,33),INK,4)
	_text(61,134,"LOCATION",14,PAPER,true)
	for i in HEADINGS.size():
		_text(COLUMNS[i],134,HEADINGS[i],14,GOLD if i==4 else PAPER,true,true)

func _window(start:float,end:float,now:float) -> String:
	# The timer accepts only whole seconds. Exclude departure itself so a
	# displayed setting cannot fall on the wrong side of a stop.
	var first := maxi(1,ceili(start-now))
	var last := mini(game.sabotage.MAX_TIMER,ceili(end-now)-1)
	if first>180:
		return "> 180s"
	if first>last:
		return "—"
	return "%ds"%first if first==last else "%d–%ds"%[first,last]

func _row(stop:Dictionary,index:int,top:float,height:float,previous:float,impact:float) -> bool:
	var c:Dictionary = game.clock
	var now:float = c.elapsed
	var gone:bool = now>=stop.until
	var here:bool = not gone and now>=stop.at
	var target:bool = stop.target!=""
	var available:float = stop.at
	if c.get("destroyed",{}).get(stop.target,false):
		available = maxf(available,now+(1440.0-c.time)/game.missions.RATE)
	var destroyed:bool = target and available>=stop.until
	var matches:bool = target and impact>=available and impact<stop.until
	var accent := TEAL if matches else RUST
	var ink := FADED if gone else INK
	var y := top+height*0.5+6
	if here or matches:
		_box(Rect2(44,top,910,height),Color("ffe0a0") if here else Color("c0edda"))
	elif index%2:
		_box(Rect2(44,top,910,height),Color("f6e7c7"))
	draw_line(Vector2(44,top+height),Vector2(954,top+height),RULE)
	_text(60,y,"%02d"%(index+1),14,FADED,true)
	_text(93,y,stop.title,17,ink,true)
	_text(COLUMNS[0],y,_time(c.time+(stop.at-now)*game.missions.RATE),17,ink,false,true)
	var eta := "Passed" if gone else ("Here" if here else "%ds"%ceili(stop.at-now))
	_text(COLUMNS[1],y,eta,16,ink,here,true)
	var leg := "—" if index==0 else "%.1fs"%maxf(0.0,stop.at-previous)
	_text(COLUMNS[2],y,leg,16,ink,false,true)
	var stay := "%ds left"%ceili(stop.until-now) if here else "%ds"%roundi(stop.until-stop.at)
	_text(COLUMNS[3],y,stay,16,ink,here,true)
	var fuse := "—"
	var reward := "—"
	if target:
		reward = "Hit" if destroyed else "+%d"%stop.points
		if not destroyed and not gone:
			fuse = _window(available,stop.until,now)
		if matches:
			_box(Rect2(COLUMNS[4]-63,top+4,126,height-8),TEAL,5)
		ink = FADED if gone or destroyed else accent
	_text(COLUMNS[4],y,fuse,17,PAPER if matches else ink,target,true)
	_text(COLUMNS[5],y,reward,17,ink,target,true)
	return matches

func _footer(planted:bool,remaining:float,match_title:String):
	_box(Rect2(44,492,910,72),INK,6)
	_text(115,515,"TICKING" if planted else "TIMER",14,MINT,true,true)
	var timer := "%.1fs"%remaining if planted else "%ds"%roundi(remaining)
	_text(115,548,timer,27,GOLD,true,true)
	draw_line(Vector2(185,504),Vector2(185,552),Color("416369"),2.0)
	var slot:int = _player.state.hands.find("demolition")
	var action:String = "Bring a Demo bomb" if slot<0 else game.inventory.button(slot)+"   Plant Demo bomb"
	if planted:
		action = "Demo bomb planted"
	var forecast := "No target at this time" if match_title=="" else match_title
	_text(208,521,action,18,PAPER,true)
	_text(208,547,forecast,16,GOLD if match_title=="" else MINT,true)
	if planted:
		_text(617,535,"The timer is locked.",17,PAPER)
	else:
		_text(617,521,"[  ]   Adjust by 1s    •    1–180s",17,PAPER,true)
		_text(617,547,"Shift + [  ]   Adjust by 10s",16,MINT,true)
	var note := "The timer keeps running. Hold O to follow the courier on the map." if planted else "Fuse times count from now. Plant while the timer matches a stop."
	_text(48,589,note,15,INK)
	_text(716,589,"Targets reset at midnight.",15,TEAL,true)

func _draw():
	var mail = game.missions.mail
	var rows:Array = mail.schedule()
	if rows.is_empty():
		return
	var c:Dictionary = game.clock
	var fuse:float = mail.state().get("fuse",-1)
	var planted := fuse>0
	var impact:float = fuse if planted else c.elapsed+game.sabotage.selected(_player)
	_paper()
	_heading(c)
	var height := 334.0/rows.size()
	var previous := 0.0
	var match_title := ""
	for i in rows.size():
		var stop:Dictionary = rows[i]
		if _row(stop,i,145+height*i,height,previous,impact):
			match_title = "%s   /   +%d intel"%[stop.title,stop.points]
		previous = stop.until
	_footer(planted,maxf(0,impact-c.elapsed),match_title)
