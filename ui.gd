extends CanvasLayer

const INK = Color("142b35")
const PAPER = Color("fff1d2")
const GOLD = Color("ffc35a")
const MINT = Color("86ead4")
const HOT = Color("ff986f")
const SLATE = Color("142b35eb")
var game
var menu
var lobby = preload("res://lobby_panel.gd").new()
var new_camp = preload("res://new_camp.gd").new()
var hud
var inventory
var blackout
var glimpse
var book
var controls_page:Control
var recipes_page:Control
var factory_page:Control
var tricks_page
var disguise_label
var band_page
var security_page:Control
var security_title: Label
var security_marks := []
var spotlight: Label
var factory_ui = preload("res://factory_ui.gd").new()
var clipboard = preload("res://courier_board.gd").new()
var district = preload("res://district_map.gd").new()
var opportunities = preload("res://opportunities.gd").new()
var economy_ui = preload("res://economy_ui.gd").new()
var intel_ui = preload("res://intel_ui.gd").new()
var risks = preload("res://risk_ui.gd").new()
var emote_menu
var emote_title
var pause
var nickname
var code
var port
var address
var status
var resume
var host_btn
var join_btn
var start_buttons:Array[Button]
var header
var compass
var items
var event
var alert
var prompt
var hint
var dot
var feed
var feed_timer := 0.0
var sessions
var invite
var copy_ip
var cycle
var btn_voice
var button_font:FontVariation
var mode := "menu"
var settings := ConfigFile.new()
var _graphics_buttons: Array[Button] = []
var _fps: Label
var _last_security := -1
var _last_points := -1

func _ready():
	game = get_parent()
	settings.load("user://settings.cfg")
	game.graphics.setup(settings)
	game.music.gain = float(settings.get_value("audio","music",0.42))
	button_font = FontVariation.new()
	button_font.base_font = ThemeDB.fallback_font
	button_font.variation_embolden = 0.75
	_menu()
	new_camp.setup(self)
	lobby.setup(self)
	_hud()
	district.setup(self)
	clipboard.setup(self)
	factory_ui.setup(self)
	_pause()
	opportunities.setup(self)

func rect(parent,control,x,y,w,h,ax=0.0,ay=0.0):
	parent.add_child(control)
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.anchor_left = ax
	control.anchor_top = ay
	control.anchor_right = ax
	control.anchor_bottom = ay
	control.offset_left = x
	control.offset_top = y
	control.offset_right = x+w
	control.offset_bottom = y+h
	return control

func layer():
	var c = Control.new()
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func style(color,r=9):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(r)
	return s

func panel(parent,x,y,w,h,color=SLATE,ax=0.0,ay=0.0):
	var a = rect(parent,Panel.new(),x,y,w,h,ax,ay)
	a.add_theme_stylebox_override("panel",style(color))
	return a

func label(parent,line,x,y,w,h,size=18,tint=PAPER,bold=false,align=0,ax=0.0,ay=0.0):
	var l = rect(parent,Label.new(),x,y,w,h,ax,ay)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",size)
	if bold:
		l.add_theme_font_override("font",button_font)
	l.text = line
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.clip_text = true
	return l

func button(parent,line,x,y,w,h,callback,tint=GOLD):
	var b = rect(parent,Button.new(),x,y,w,h)
	b.text = line
	b.add_theme_font_override("font",button_font)
	b.add_theme_font_size_override("font_size",17)
	for state in ["normal","pressed","hover","focus","disabled"]:
		b.add_theme_stylebox_override(state,style(tint.lightened(0.24) if state in ["hover","focus"] else (tint.darkened(0.25) if state=="pressed" else tint),7))
	for n in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(n,INK)
	b.pressed.connect(callback)
	return b

func field(parent,value,x,y,w,max_len):
	var f = rect(parent,LineEdit.new(),x,y,w,40)
	f.max_length = max_len
	f.text = value
	f.add_theme_color_override("font_color",PAPER)
	f.add_theme_font_size_override("font_size",17)
	var s = style(Color("30515a"),6)
	s.content_margin_left = 10
	s.content_margin_right = 8
	f.add_theme_stylebox_override("normal",s)
	return f

func _menu():
	menu = layer()
	var m = panel(menu,44,-322,451,644,Color("102a35f5"),0,0.5)
	label(m,"FOX HEARTH GAMES     /     PLAYTEST  "+ProjectSettings.get_setting("application/config/version"),30,19,400,26,14,MINT,true)
	label(m,"FLOGAN’S",27,42,415,76,62,PAPER,true)
	label(m,"HEROES",27,101,415,85,74,GOLD,true)
	label(m,"Keep your head down. Mind the floor.",32,188,390,32,18)
	panel(m,30,235,390,2,Color("30515a"))
	label(m,"CALL SIGN",32,254,390,22,14,MINT,true)
	nickname = field(m,settings.get_value("net","name","Spoons"),30,282,390,16)
	resume = rect(m,CheckBox.new(),26,331,400,35)
	resume.text = "Continue saved camp" if FileAccess.file_exists(game.save_path) else "New camp  /  autosave enabled"
	resume.disabled = not FileAccess.file_exists(game.save_path)
	resume.add_theme_color_override("font_disabled_color",Color("b1c4c6"))
	resume.button_pressed = not resume.disabled
	resume.tooltip_text = "Host or solo only. A new game replaces your last autosave."
	var solo = button(m,"PLAY SOLO",30,386,390,49,begin.bind("solo"),PAPER)
	host_btn = button(m,"HOST A CAMP",30,448,188,49,begin.bind("host"))
	join_btn = button(m,"FIND A CAMP",232,448,188,49,lobby.open_browser,MINT)
	var direct = button(m,"DIRECT IP",30,510,390,41,lobby.open_direct,PAPER)
	start_buttons = [solo,host_btn,join_btn,direct]
	status = label(m,"Playing together? Host a camp and share the invite code from the Esc menu.",31,560,390,73,15,PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var picker = FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.title = "Choose your local theme"
	picker.add_filter("*.mp3","MP3 music")
	menu.add_child(picker)
	picker.file_selected.connect(func(path):
		status.text = "Music saved locally. Adjust it in camp with Esc." if game.music.load_mp3(path,true) else "Choose a valid MP3 smaller than 48 MB.")
	var display := _graphics_button(menu,0,24,266)
	display.anchor_left = 1
	display.anchor_right = 1
	display.position.x = menu.size.x-580
	var score_btn = button(menu,"LOAD MUSIC",0,0,156,42,func(): picker.popup_centered_ratio(0.72),PAPER)
	score_btn.anchor_left = 1
	score_btn.anchor_right = 1
	score_btn.position = Vector2(menu.size.x-300,24)
	var exit = button(menu,"QUIT",0,0,100,42,func(): get_tree().quit(),PAPER)
	exit.anchor_left = 1
	exit.anchor_right = 1
	exit.position.x = menu.size.x-130
	exit.position.y = 24

func _process(_dt):
	if pause.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if menu.visible:
		var connecting:bool = game.link.deadline>0
		if host_btn.disabled!=connecting:
			for action in start_buttons:
				action.disabled = connecting

func begin(kind:String):
	if game.link.deadline>0 or game.active:
		return
	if not resume.button_pressed:
		new_camp.open(kind)
	elif kind=="host":
		lobby.open_host()
	else:
		game.start(kind)

func remember():
	settings.set_value("net","name",nickname.text)
	settings.set_value("net","ip",address.text)
	settings.set_value("net","port",port.text)
	settings.save("user://settings.cfg")

func _graphics_button(parent, x:int, y:int, width:int) -> Button:
	var control: Button = button(parent,"",x,y,width,42,_next_graphics,MINT)
	control.add_theme_font_size_override("font_size",15)
	control.tooltip_text = "Click to change graphics on this device. Performance is best for Chromebooks."
	_graphics_buttons.append(control)
	_graphics_labels()
	return control

func _graphics_labels():
	for control in _graphics_buttons:
		control.text = "GRAPHICS   /   "+game.graphics.mode.to_upper()

func _next_graphics():
	var graphics = game.graphics
	var next: int = (graphics.MODES.find(graphics.mode)+1)%graphics.MODES.size()
	graphics.apply(graphics.MODES[next])
	_graphics_labels()
	settings.set_value("video","preset",graphics.mode)
	settings.save("user://settings.cfg")

func _pause():
	pause = layer()
	var m = panel(pause,-264,-280,528,560,Color("102a35fa"),0.5,0.5)
	label(m,"SESSION",26,19,130,43,24,GOLD,true)
	_fps = label(m,"",149,19,86,43,15,MINT,true)
	_graphics_button(m,239,19,263)
	sessions = label(m,"",26,68,475,58,16,MINT)
	sessions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	invite = button(m,"COPY CODE",26,139,148,44,func():
		DisplayServer.clipboard_set(game.lobbies.invite)
		invite.text = "COPIED!",MINT)
	copy_ip = button(m,"COPY IP",184,139,135,44,func():
		DisplayServer.clipboard_set(game.lan_address())
		copy_ip.text = "COPIED!")
	cycle = button(m,"NEXT ADAPTER",329,139,173,44,func():
		game.lan_choice += 1
		session_info(),PAPER)
	var help = label(m,"",26,194,476,129,16)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.name = "Guide"
	pause.set_meta("guide",help)
	btn_voice = button(m,"MUTE VOICE",26,331,225,42,func():
		game.comms.muted = not game.comms.muted
		btn_voice.text = "UNMUTE VOICE" if game.comms.muted else "MUTE VOICE",PAPER)
	button(m,"TURN MYSELF IN",266,331,236,42,func():
		game.link.act("surrender")
		toggle_pause(),HOT)
	button(m,"BACK TO CAMP",26,389,476,53,toggle_pause,MINT)
	button(m,"LEAVE SESSION",26,457,476,44,func(): game.leave("Session ended."),PAPER)
	label(m,"MUSIC",26,510,80,32,15,MINT,true)
	var volume = rect(m,HSlider.new(),107,512,390,28)
	volume.max_value = 100
	volume.value = round(game.music.gain*100)
	volume.value_changed.connect(func(value):
		game.music.gain = value/100.0
		settings.set_value("audio","music",game.music.gain)
		settings.save("user://settings.cfg"))
	pause.hide()

func toggle_pause():
	if not game.active:
		return
	mode = "game" if mode=="pause" else "pause"
	pause.visible = mode=="pause"
	opportunities.set_paused(pause.visible)
	hud.visible = not pause.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pause.visible else Input.MOUSE_MODE_CAPTURED
	session_info()
	if pause.visible:
		game.link.act("dig_stop")
		game.link.act("fence_stop")
		game.comms.talk(false)

func session_info():
	var hosting:bool = game.link.host and game.link.online
	var internet:bool = game.lobbies.scope=="internet"
	invite.visible = hosting and not game.lobbies.invite.is_empty()
	invite.text = "COPY CODE"
	copy_ip.visible = hosting and not internet
	copy_ip.text = "COPY IP"
	cycle.visible = copy_ip.visible and game.addresses().size()>1
	var guide:Label = pause.get_meta("guide")
	if not game.link.online:
		guide.text = "Time stands still while this menu is open. Hold Tab in camp for controls and recipes. Trapped underground? Turn yourself in to get back to camp with a penalty.

Leave to save and return to the title screen."
		sessions.text = "SOLO   /   Paused   •   Autosaves locally"
		return
	var region := "INTERNET" if internet else "LAN  /  IP"
	sessions.text = "%s   •   %s   •   %d here" % ["HOST" if hosting else "GUEST",region,game.players.size()]
	guide.text = "The host saves the camp. When the host leaves, this session ends for everyone. Opening this menu keeps the game running."
	if hosting:
		if invite.visible:
			sessions.text += "\nInvite code   %s" % game.lobbies.invite
			var network := "Internet" if internet else "LAN"
			guide.text = "Friends can enter your code under Find a Camp → %s. Share any password separately. The game keeps running while this menu is open." % network
		if not internet:
			sessions.text += ("     •     " if invite.visible else "\n")+game.lan_address()
			guide.text += " Use Direct IP with your LAN or VPN address if discovery fails."

func _hud():
	hud = layer()
	hud.hide()
	glimpse = ColorRect.new()
	hud.add_child(glimpse)
	glimpse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glimpse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader = Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 point = abs(UV - vec2(0.5)) * 2.0;
	float lip = point.y + point.x*point.x*0.30;
	float shade = smoothstep(0.49,1.10,lip)*0.62 + smoothstep(0.89,0.96,lip)*0.38;
	COLOR = vec4(0.055,0.038,0.031,shade*COLOR.a);
}"""
	glimpse.material = ShaderMaterial.new()
	glimpse.material.shader = shader
	glimpse.modulate.a = 0.0
	var top = panel(hud,21,20,322,77)
	header = label(top,"",16,7,296,28,18,PAPER,true)
	alert = label(top,"",16,39,294,28,16,GOLD,true)
	var watch = panel(hud,21,101,322,28)
	security_title = label(watch,"",16,0,182,28,15,MINT,true)
	var pitch := floori(112.0/game.security.HIGH_AT)
	for i in game.security.HIGH_AT:
		security_marks.append(panel(watch,200+i*pitch,8,pitch-2,12,PAPER))
	spotlight = label(hud,"IN SPOTLIGHT",-170,49,340,24,16,HOT,true,1,0.5)
	spotlight.add_theme_color_override("font_outline_color",INK)
	spotlight.add_theme_constant_override("outline_size",5)
	spotlight.hide()
	inventory = panel(hud,-368,20,347,77,SLATE,1)
	items = label(inventory,"",14,6,320,62,16,PAPER,true,2)
	compass = label(hud,"",-170,19,340,32,18,PAPER,true,1,0.5)
	event = label(hud,"",-270,68,540,56,20,GOLD,true,1,0.5)
	feed = label(hud,"",-435,125,870,34,18,PAPER,true,1,0.5)
	dot = label(hud,"+",-12,-14,24,28,22,PAPER,true,1,0.5,0.5)
	prompt = label(hud,"",-450,-134,900,43,21,GOLD,true,1,0.5,1)
	hint = label(hud,"",-580,-79,1160,59,17,PAPER,true,1,0.5,1)
	disguise_label = label(hud,"",22,132,322,26,15,GOLD,true)
	disguise_label.hide()
	for l in [dot,compass,feed,prompt,hint,event,disguise_label]:
		l.add_theme_color_override("font_outline_color",Color("14232de8"))
		l.add_theme_constant_override("outline_size",6)
	emote_menu = panel(hud,21,-124,288,248,Color("102a35f5"),0,0.5)
	emote_title = label(emote_menu,"",17,11,258,34,17,GOLD,true)
	for i in game.Casual.OPTIONS.size():
		var choice = game.Casual.OPTIONS[i]
		label(emote_menu,str(i+1),19,51+i*36,30,28,17,MINT,true)
		label(emote_menu,game.Casual.TITLES[choice],54,51+i*36,209,28,17,PAPER,true)
	label(emote_menu,"Z   Close     /     Move to stop",17,203,260,29,15,MINT)
	emote_menu.hide()
	economy_ui.setup(self)
	risks.setup(self)
	intel_ui.setup(self)
	book = panel(hud,-522,-250,1044,502,Color("102a35fa"),0.5,0.5)
	var entries = [
		["01   /   TWO HANDS","LMB uses the left item. RMB uses the right.\nQ drops left. E drops right. F picks up or interacts.\nWASD moves. Shift runs. Ctrl sneaks. Space jumps."],
		["02   /   DIG & HIDE","Hold the tool button to dig. T braces. B fits a door.\nR grabs a ladder. W / S climbs. F peeks or opens.\nC picks a disguise. U fits it. F closes the hatch."],
		["03   /   WORK UNDERGROUND","F for planks at bunks and scrap outside barracks.\nH builds a bench for 3 wood in a braced room.\nClick kits to install. F opens the station."],
		["04   /   GO NORTH","F takes rations in the mess or ammo in the bunker.\nClick loot at the west store. 6 buys a component.\nHold O to find the spy north of the village."],
		["05   /   STAY IN LINE","Roll call at 09:00 and 18:00 or on high suspicion.\nReach the yard circle or patrols hunt for tunnels.\nKeep out of sight. Drop suspect items if challenged."],
		["06   /   PLAY INNOCENT","9 draws a bone. 0 draws a drink. Click to use.\nZ acts casual. X whistles. F bribes guards.\nG scatters soil. Hold V for voice. Esc if trapped."]]
	controls_page = _book_page("THE FIELD BOOK","Mouse wheel    /    Recipes & supplies    ›",entries)
	recipes_page = _book_page("RECIPES & SUPPLIES","Mouse wheel    /    Automation    ›",_recipes())
	factory_page = _book_page("AUTOMATION","Mouse wheel    /    Camp band    ›",_factory_guide())
	security_page = _book_page("CAMP SECURITY","Mouse wheel    /    Controls    ›",_security_guide())
	band_page = _book_page("CAMP BAND","Mouse wheel    /    Hijinks    ›",_band_guide())
	tricks_page = _book_page("CAMP HIJINKS","Mouse wheel    /    Camp security    ›",_tricks_guide())
	tricks_page.hide()
	band_page.hide()
	security_page.hide()
	factory_page.hide()
	recipes_page.hide()
	book.hide()
	blackout = ColorRect.new()
	hud.add_child(blackout)
	blackout.color = Color.BLACK
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blackout.modulate.a = 0.0

func _book_page(title:String,next:String,entries:Array) -> Control:
	var page:Control = rect(book,Control.new(),0,0,1044,502)
	label(page,title,28,16,560,54,32,GOLD,true)
	label(page,next,575,21,435,40,16,MINT,true,2)
	for i in entries.size():
		var x = 30+int(i/3)*505
		var y = 83+(i%3)*132
		label(page,entries[i][0],x,y,484,25,17,MINT,true)
		label(page,entries[i][1],x,y+28,485,80,16)
	return page

func _tricks_guide() -> Array:
	return [
		["01   /   BORROW A UNIFORM","L at either laundry rack north of the yard steals a suit.\nClick to wear it. P returns it to a free hand.\nAt a workbench, make a fake mustache for 1 wood."],
		["02   /   FOOL A PATROL","Click the mustache while in uniform. Guards need\nto get within 3 m instead of 5.5 m to suspect you.\nDogs and witnesses to a theft can still catch you."],
		["03   /   TWO-MAN GENERAL","Tailor a stolen uniform with 2 scrap at a workbench.\nClick the coat. A friend faces you and presses F.\nSteer below, salute above. Both hold Ctrl at doors."],
		["04   /   LAUNDRY DERBY","F pushes a cart. W drives. Shift sprints. S brakes.\nL hides a rider. A / D leans. F jumps out.\nClick a hand to load or take cargo. Crashes spill it!"],
		["05   /   FLOWERPOT PERISCOPE","Workbench • 1 wood + 2 scrap. Plant below intact\nground in an empty first room. F to look or exit.\nCtrl + F packs it. F waters it from above."],
		["06   /   ROLL-CALL DUMMY","Workbench • 2 wood + 1 scrap. Click in the circle.\nHold F during roll call to cover an absent friend.\nRelease when the hand goes up or the arm snaps!"]]

func _band_guide() -> Array:
	return [
		["01   /   SHOP IN TOWN","Face the west store counter. M opens instruments.\nUse 1–5 to buy. Leave one hand free.\nAll five instruments have zero base risk."],
		["02   /   MAKE YOUR OWN","Make a music bench kit at a workbench.\nInstall it in a braced tunnel. F opens the recipes.\nLoad materials and hold Space or hook up power."],
		["03   /   STRIKE UP","N picks a tune while the camp is quiet. Hold the\nmouse button for the hand with your instrument.\nRelease to stop. Q or E drops it for a friend."],
		["04   /   PLAY TOGETHER","The first musician sets the tune for the whole camp.\nJoin at any time. Your part comes in on the beat.\nThe last player to stop ends the tune."],
		["05   /   DRAW A CROWD","Play where a passing guard can hear and see you.\nHe walks over and claps. More players nearby\nmake it easier for a friend to slip past."],
		["06   /   KEEP A LOOKOUT","Music narrows a guard’s view. He can still catch\nyou up close. Dogs and guards already on alert\nwon’t join in. Roll call ends the distraction."]]

func _recipes() -> Array:
	var prices = game.economy.PRICES
	return [
		["01   /   IN THE WOODS","Search east and west of camp. F picks nuts and fruit.\nNuts make nut juice ($%d). Fruit makes prison wine ($%d).\nCheck hollow stumps for bones." % [prices.nutjuice,prices.wine]],
		["02   /   NORTHEAST FARM","The farm has wheat, potatoes and fruit trees.\nWheat → prison beer ($%d). Potatoes → moonshine ($%d).\nUse F at a still. Load, select a drink and hold Space." % [prices.beer,prices.moonshine]],
		["03   /   THE GOOD STUFF","Steal raw sugar at the back right of the office.\nSell it for $%d or make rum worth $%d at the still.\nA hot soak or nut juice helps you sober up." % [prices.sugar,prices.rum]],
		["04   /   TOWN TRADES","Click a bottle or gun at the west counter to sell it.\n6 buys a $%d component there. Carry two for a radio\nor one for a chemist kit. Hold I for radio details." % game.economy.GOODS.component.cash],
		["05   /   DOG TREATS","Search the bins behind the mess hall or use the\nbone press with food. Click the bone near a dog.\nIt stops following trails and checking entrances."],
		["06   /   MAKE SOME NOISE","Gun press   /   %d scrap to stun a guard or earn $%d.\nChemist   /   Bone + alcohol → throwable alarm clock.\nClock + %d scrap → demo bomb for targets or the bike." % [game.RECIPES.gunpress.scrap,prices.gun,game.workshops.recipes.chemist.demolition.cost.scrap]]]

func _factory_guide() -> Array:
	var boiler = game.economy.GOODS.boiler
	return [
		["01   /   MANUAL WORK","F opens a station. Choose a recipe and load items.\nHold Space or the work button for one batch. Release\nto pause. Click an item in either box to take one."],
		["02   /   ADD A GEAR","Make a wrench from %d scrap at a workbench.\nClick the wrench at a station to fit a gear for %d scrap.\nF lets you switch between automatic and manual." % [game.economy.GOODS.wrench.scrap,game.workshops.GEAR_COST]],
		["03   /   STEAM POWER","Craft a boiler with %d scrap and %d town components.\nEach boiler adds %d power. Each automatic station\nuses %d. Overloaded lines stop until demand fits." % [boiler.scrap,boiler.components,game.drive.BOILER_POWER,game.drive.MACHINE_LOAD]],
		["04   /   LINK THE GEARS","Click the wrench at two gears to fit a drive belt.\nRun straight through up to %d rooms on one floor.\nRepeat to disconnect. K cancels your first pick." % game.drive.MAX_SPAN],
		["05   /   STORAGE","J builds a %d-item bin for %d wood. Bins have gears.\nConnect each source to power with drive belts.\nClosed bulkheads stop lines that run through them." % [game.workshops.BIN_SIZE,game.economy.BIN_WOOD]],
		["06   /   MOVE THE GOODS","Y switches the wrench to conveyors. Click the source\nthen the target. Each conveyor draws %d at the source.\nMachines accept only the selected recipe by belt." % game.drive.CONVEYOR_LOAD]]

func _security_guide() -> Array:
	return [
		["01   /   LOW PROFILE","Each camp starts with two guards, two towers and\none dog in the kennel. Bruno patrols the village.\nSuspicion fades. Security stays up across days."],
		["02   /   RAISING SECURITY","An alert adds one mark. An alarm counts as two.\nOnly the worst incident in %ds counts. Your risks\nshow what can get you spotted, one per line." % int(game.security.INCIDENT_WINDOW)],
		["03   /   REINFORCEMENTS","Medium at %d marks. High at %d. Each increase\nadds a guard, a watchtower and a kennel dog.\nHold F between fence posts to slip under unseen." % [game.security.MEDIUM_AT,game.security.HIGH_AT]],
		["04   /   NIGHT WATCH","Look for the sweeping light on the ground.\nA guard can recognize what you carry more easily\nin the beam. Use solid cover or wait for it to pass."],
		["05   /   KENNEL","Alert guards call dogs out. At High security even a\nconcerned guard nearby can fetch one. Click a bone\nnear a dog to distract it and stop it sniffing."],
		["06   /   MISSING AT ROLL CALL","A missed call adds %d marks for the whole team.\nDogs search until everyone checks in. After dark,\nyou have %ds to return to barracks after roll call." % [game.security.MISSED_CALL_MARKS,game.ROLL_CALL_GRACE]]]

func _watch_status(p):
	var level:int = game.security.tier
	var color:Color = [MINT,GOLD,HOT][level]
	if level!=_last_security or _last_points!=game.security.points:
		_last_security = level
		_last_points = game.security.points
		security_title.text = "SECURITY    "+game.security.NAMES[level]
		security_title.add_theme_color_override("font_color",color)
		for i in security_marks.size():
			security_marks[i].modulate = color if i<game.security.points else Color("455e67")
	spotlight.visible = mode=="game" and p.state.jail<=0 and p.state.capture<=0 and game.night() and game.world.in_spotlight(p.position+Vector3.UP*(0.74 if p.sneak else 0.96))

func turn_page(direction:=1):
	var pages := [controls_page,recipes_page,factory_page,band_page,tricks_page,security_page]
	var current := pages.find_custom(func(page): return page.visible)
	pages[current].hide()
	pages[posmod(current+direction,pages.size())].show()

func notice(line:String):
	feed.text = line
	feed_timer = 3.3

func _hatch_prompt(p,cell:Vector3i):
	var h = game.terrain.cells[cell]
	var tier = h.get("disguise",0)
	var nameplate = game.Disguises.title(cell,tier)
	var active = p.ladder.active()
	var above = p.position.y >= (cell.y+1)*game.terrain.CELL-0.45
	var motion = "W / S   Climb   •   Release to hold   •   A / D   Step off" if active else "Push into ladder or R to grab"
	var extra = ""
	if tier<3 and not game.patrol.claimed(cell):
		var next = game.next_cover(p,cell)
		var cost = game.Disguises.cost(next)-game.Disguises.cost(tier)
		var cycle = "C   Change   •   " if tier<2 else ""
		extra = "\n%sU   %s %s   /   %d wood   /   Hidden %d" % [cycle,"Upgrade to" if tier else "Fit", game.Disguises.title(cell,next),cost,game.Disguises.rating(next)]
	hint.text = motion+extra
	if game.patrol.claimed(cell):
		prompt.text = "Shaft discovered!   /   Seal your bulkheads"
	elif p.state.peeking:
		prompt.text = "PEEKING     •     F   Open     /     S   Duck back down"
		hint.text = nameplate+"   /   Hidden %d   •   Watch where the guards are looking." % game.Disguises.rating(tier)
	elif h.hidden:
		var how = "F   Open" if above else ("F   Peek" if p.ladder.can_peek() else "Climb to the hatch to peek")
		prompt.text = "%s     •     %s   /   Hidden %d" % [how,nameplate,game.Disguises.rating(tier)]
	elif p.ladder.blocks_cover(cell):
		prompt.text = "W   Up     /     S   Down     •     Ctrl   Climb slowly"
	elif tier>0:
		prompt.text = "F   Close "+nameplate
	else:
		prompt.text = "F   Conceal shaft   •   "+game.Disguises.zone(cell)

func _count(amount:int,unit:String) -> String:
	return str(amount)+" "+unit+("" if amount==1 else "s")

func update(dt,p):
	var c = game.clock
	var s = p.state
	var b = game.stock
	blackout.modulate.a = s.fade
	glimpse.modulate.a = move_toward(glimpse.modulate.a,1.0 if s.peeking else 0.0,dt*6.0)
	inventory.visible = s.jail<=0
	dot.visible = mode!="station"
	book.visible = mode=="game" and Input.is_key_pressed(KEY_TAB) and s.jail<=0
	if not book.visible and not controls_page.visible:
		controls_page.show()
		recipes_page.hide()
		factory_page.hide()
		security_page.hide()
		band_page.hide()
		tricks_page.hide()
	_watch_status(p)
	feed_timer -= dt
	feed.visible = feed_timer>0
	header.text = "DAY %02d    %02d:%02d    /    %s"%[c.day,int(c.time/60),int(c.time)%60,"LIGHTS OUT" if c.time>=1260 else ("REVEILLE" if game.night() else "CAMP  47")]
	alert.text = "CAMP SUSPICION   %02d%%   /   %s"%[c.alarm,"SEEN" if s.seen else "HIDDEN"]
	var halted := false
	for guard in game.patrol.guards:
		if guard.get("inspection","")==s.name and s.jail<=0 and s.capture<=0:
			halted = true
			alert.text = guard.label.to_upper()+"   /   HALT! SHOW YOUR HANDS"
			break
	if s.wanted:
		alert.text = "WANTED    /    PATROL IN PURSUIT"
	alert.modulate = HOT if halted or s.wanted or c.alarm>=70 else Color.WHITE
	var totals := "$%d   •   %d wood   %d scrap   %d/8 soil\n%s   %s   %s   %s" % [
		b.cash,b.wood,b.scrap,s.dirt,_count(b.bones,"bone"),_count(b.booze,"drink"),_count(b.goods,"brick"),_count(b.toys,"toy")]
	if totals!=items.text:
		items.text = totals
		var widest := maxi(totals.get_slice("\n",0).length(),totals.get_slice("\n",1).length())
		items.add_theme_font_size_override("font_size",clampi(605/widest,12,16))
	var heading = ["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(-p.yaw/(PI/4)),8)]
	compass.text = "%s   /   %s   /   %s"%[heading,"%.0f m down"%(-p.position.y) if p.position.y < -1 else ("Camp" if game.inside(p.position) else "Country"),"MIC" if game.comms.speaking else str(game.players.size())+" POW"]
	event.text = ""
	if s.jail>0:
		var seconds = ceili(s.jail)
		event.text = "THE KLINK    /    %d:%02d" % [int(seconds/60),seconds%60]
	elif c.phase!="FREE":
		event.text = "%s   %s\n%s"%[c.phase,str(ceili(c.wait))+"s" if c.wait>0 else "", "Accounted for" if s.present else "Yard circle   •   %dm"%p.position.length()]
	elif s.duty>0:
		event.text = "EXTRA DUTY   /   Office NE   •   %ds"%ceili(s.duty)
	elif game.patrol.curfew_applies(p) and game.patrol.return_time(p)>0 and not s.wanted:
		event.text = "BACK TO BARRACKS   /   %ds"%ceili(game.patrol.return_time(p))
	elif s.drunk>0:
		event.text = "HICCUPS   /   %ds"%ceili(s.drunk)
	var warning = game.search.raid_warning()
	event.add_theme_color_override("font_color",HOT if warning!="" else GOLD)
	if warning!="" and s.jail<=0:
		event.text = warning + ("\n"+event.text.replace("\n","  •  ") if event.text!="" else "")
	opportunities.update(dt)
	var here = game.terrain.cell_at(p.position)
	var below = p.position.y < -1
	var cell = game.terrain.cells.get(here,{})
	var ladder = game.shaft(p)
	var focus:String = game.focus(p)
	prompt.text = game.describe(focus,p)
	var job:Dictionary = game.workshops.current(p)
	if not job.is_empty() and not game.use_hatch(p,ladder):
		prompt.text = game.workshops.hint(p,job)
	var offer_bone:bool = game.search.nearby(p)
	var station:bool = offer_bone or game.intel.at_radio(p)
	var show_hatch = ladder!=Vector3i.ZERO and (game.use_hatch(p,ladder) or (prompt.text=="" and not station))
	if focus=="" and not station and not show_hatch and s.task=="" and s.fence.is_empty():
		var panel:Dictionary = game.fence.target(p)
		if not panel.is_empty():
			prompt.text = panel.get("problem","Hold F   Lift fence and slip under")
	if prompt.text=="" and b.dug==0 and not game.band.has_instrument(p) and not s.wanted and game.inventory.packet(p)=="" and s.emote=="":
		prompt.text = "Find planks in the supply chest or take one from a bed."
	if below and not cell.is_empty():
		var dest = game.dig_target(p)
		var text = "UP" if dest.y>here.y else ("DOWN" if dest.y<here.y else "AHEAD")
		var edge = game.bulkhead_target(p)
		var bulkhead = "B   Bulkhead"
		if edge!=Vector3i.ZERO:
			if game.tunnels.doors.has(edge):
				bulkhead = "B   Open disguised bulkhead" if game.tunnels.doors[edge] else "B   Shut bulkhead"
			else:
				bulkhead = "B   Fit bulkhead (%d wood)" % game.tunnels.COST
		var support := "BRACED"
		if game.terrain.is_entrance(here):
			support = "LADDER   /   Safe from cave-ins"
		elif not cell.braced:
			support = "Foot traffic risk   /   T   Brace" if game.terrain.has_support(here) else "Hourly + foot traffic risk   /   T   Brace"
		hint.text = support+"     •     Dig "+text+"     •     TAB   Field book\nH   Bench    J   Bin    /    3 wood each      R   Ladder      "+bulkhead
	else:
		var scatter := "G   Scatter soil" + (" unseen!" if s.dirt>0 and game.inside(p.position) else "")
		hint.text = "F   Interact     T   Brace     %s     TAB   Field book\n9   Take bone     0   Take drink     X   Whistle     ESC   Session"%scatter
	if show_hatch:
		_hatch_prompt(p,ladder)
	if s.capture>0 or s.jail>0:
		emote_menu.hide()
		intel_ui.hide_all()
	else:
		intel_ui.update(dt,p,focus,show_hatch)
		if emote_menu.visible:
			emote_title.text = "ACT CASUAL   /   "+game.Casual.area(p.position).to_upper()
		if not book.visible and not intel_ui.brief.visible and s.task=="":
			if offer_bone and not show_hatch:
				prompt.text = game.bone_hint(p)
			elif s.emote!="":
				var effect = "Blending in" if game.Casual.fits(p) else ("Guard investigating" if s.noticed else "Looks out of place")
				if s.wanted:
					effect = "Already identified!"
				prompt.text = "%s   /   %s     •     Z   Stop" % [game.Casual.TITLES[s.emote],effect]
			elif game.world.in_bunker(p.position) or game.office_restricted(p.position):
				if focus=="" and not show_hatch:
					prompt.text = "OFF LIMITS   /   Stay out of sight"
	if s.jail>0:
		prompt.text = game.balls.hint(p)
		hint.text = "A friend can post $6 bail at the door." if game.link.online else "Aim at the wall. Catch the rebound before it hits the floor."
	elif s.capture>0:
		prompt.text = ""
		hint.text = ""
		event.text = "CAUGHT"
	if book.visible:
		prompt.text = ""
		hint.text = "Release Tab to close   •   The camp clock keeps running"
	if not show_hatch and not station and job.get("kind","")!="bin":
		_music_hint(p)
	economy_ui.update(p,focus,show_hatch)
	_trick_hint(p,focus)
	factory_ui.update(p)
	district.update(self)
	var reading:bool = (mode=="game" and Input.is_physical_key_pressed(KEY_L) and not district.visible
		and not book.visible and not intel_ui.brief.visible and not p.state.has("trick")
		and not emote_menu.visible and game.missions.mail.near(p))
	clipboard.update(reading,p)
	risks.update(p,reading)
	feed.offset_top = 665 if mode=="station" else (125 if opportunities.current=="" else event.position.y+event.size.y)
	feed.offset_bottom = feed.offset_top+34

func _trick_hint(p,focus:String):
	var s = p.state
	disguise_label.visible = s.get("uniform",false) and mode=="game" and not book.visible and not intel_ui.brief.visible
	if disguise_label.visible:
		disguise_label.text = "UNIFORM + MUSTACHE    /    P   Remove" if s.get("mustache",false) else "GUARD UNIFORM    /    P   Remove"
	if mode!="game" or book.visible or intel_ui.brief.visible or emote_menu.visible or s.jail>0 or s.capture>0:
		return
	var line := ""
	if s.has("trick"):
		line = game.tricks[s.trick.kind].hint(p)
	elif s.task=="" and s.emote=="" and s.excavation.is_empty() and s.fence.is_empty() and not p.ladder.active() and not game.inventory.target(p):
		line = game.missions.hint(p)
		if line=="":
			line = game.Wardrobe.rack_hint(game,focus)
		if line=="":
			for system in game.tricks.values():
				if system==game.coat and s.get("uniform",false):
					continue
				line = system.hint(p)
				if line!="":
					break
	if line!="":
		prompt.text = line.get_slice("\n",0)
		hint.text = line.get_slice("\n",1) if line.contains("\n") else ""

func _music_hint(p):
	var s = p.state
	if mode!="game" or book.visible or intel_ui.brief.visible or emote_menu.visible:
		return
	if s.task!="" or s.emote!="" or not s.excavation.is_empty() or not s.fence.is_empty():
		return
	if not p.ladder.active() and game.band.has_instrument(p):
		var song:Dictionary = game.band.song(p)
		var button:String = game.inventory.button(0 if s.hands[0] in game.economy.INSTRUMENTS else 1)
		if s.play_slot>=0:
			prompt.text = "♪    %s    /    %s" % [song.title,game.inventory.NAMES[s.hands[s.play_slot]]]
			hint.text = "Release %s to stop    •    Friends can join in" % game.inventory.button(s.play_slot)
		elif game.clock.has("band"):
			hint.text = "♪    %s     /     Hold %s to join" % [song.title,button]
		else:
			hint.text = "♪    %s     /     N   Change tune     •     Hold %s to play" % [song.title,button]
