extends RefCounted
## Solo and host setup. Draft values live only in these controls until Start.

const Digging = preload("res://digging.gd")
const TOOLS := Digging.TOOLS
const FIELDS := [
	["cash", "Cash ($)", 5], ["wood", "Wood", 1],
	["scrap", "Scrap metal", 1], ["bones", "Bones", 1],
	["booze", "Drinks", 1], ["klink_seconds", "Klink (seconds)", 15]
]
const MAX_AMOUNT := 999999

var ui
var view: Control
var heading: Label
var tip: Label
var warning: Label
var start_button: Button
var fields := {}
var tool_buttons := {}
var kind: String
var tool: String

func setup(menu_ui):
	ui = menu_ui
	view = ui.layer()
	view.hide()
	var card = ui.panel(view,44,-322,506,644,Color("102a35f5"),0,0.5)
	heading = ui.label(card,"",29,19,444,25,14,ui.MINT,true)
	ui.label(card,"NEW CAMP",26,40,310,64,46,ui.GOLD,true)
	ui.button(card,"RESET",366,53,112,38,_reset,ui.PAPER)
	ui.label(card,"STARTING TOOL",29,108,448,22,14,ui.MINT,true)
	var group := ButtonGroup.new()
	# Draw focus outside the button so keyboard and mouse focus keep the
	# selected tool's gold background visible.
	var focus: StyleBoxFlat = ui.style(Color.TRANSPARENT,10)
	focus.border_color = ui.MINT
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(4)
	for key in TOOLS:
		var b: Button = ui.button(card,key.capitalize(),28+154*tool_buttons.size(),137,142,44,_select.bind(key),ui.PAPER)
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_stylebox_override("focus",focus)
		b.add_theme_stylebox_override("pressed",ui.style(ui.GOLD,7))
		b.add_theme_stylebox_override("hover_pressed",ui.style(ui.GOLD.lightened(0.1),7))
		b.add_theme_color_override("font_hover_pressed_color",ui.INK)
		tool_buttons[key] = b
	tip = ui.label(card,"",29,185,450,36,15)
	ui.panel(card,28,228,450,2,Color("30515a"))
	ui.label(card,"SHARED CAMP SETTINGS",29,240,450,24,14,ui.MINT,true)
	for i in FIELDS.size():
		var spec = FIELDS[i]
		_stepper(card,spec[0],spec[1],spec[2],28+(i%2)*236,269+(i/2)*84)
	warning = ui.label(card,"",29,517,450,35,15)
	ui.button(card,"BACK",28,565,142,50,cancel,ui.PAPER)
	start_button = ui.button(card,"",182,565,296,50,_start)

func _stepper(card:Panel,key:String,title:String,step:int,x:int,y:int):
	ui.label(card,title,x+1,y,214,25,17)
	ui.button(card,"−",x,y+29,41,40,_adjust.bind(key,-step),ui.MINT)
	var field: LineEdit = ui.field(card,"",x+47,y+29,120,str(MAX_AMOUNT).length())
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.select_all_on_focus = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.focus_exited.connect(_adjust.bind(key,0))
	field.text_submitted.connect(_adjust.bind(key,0).unbind(1))
	fields[key] = field
	ui.button(card,"+",x+173,y+29,41,40,_adjust.bind(key,step),ui.MINT)

func _adjust(key:String,delta:int):
	var field: LineEdit = fields[key]
	var minimum := 1 if key=="klink_seconds" else 0
	var amount := field.text.to_int() if field.text.is_valid_int() else minimum
	field.text = str(clampi(amount+delta,minimum,MAX_AMOUNT))

func _select(key:String):
	tool = key
	tool_buttons[key].button_pressed = true
	var stats = Digging.STATS[key]
	tip.text = "%s sec per block   ·   %d%% base visibility in hand" % [String.num(stats.seconds,2),ui.game.inventory.risk(key)]

func _reset():
	_select(ui.game.stock.start_tool)
	for key in fields:
		fields[key].text = str(ui.game.klink_seconds if key=="klink_seconds" else ui.game.stock[key])

func open(mode:String):
	if mode not in ["solo","host"] or ui.game.active or ui.game.link.deadline>0:
		return
	kind = mode
	heading.text = "SOLO   /   ONE PLAYER" if kind=="solo" else "HOST   /   CO-OP"
	heading.text += "     /     LOW SECURITY"
	start_button.text = "START SOLO" if kind=="solo" else "NEXT   /   HOST SETUP"
	var replacing := FileAccess.file_exists(ui.game.save_path)
	warning.text = "Starting a new camp replaces your last autosave." if replacing else "Your camp saves automatically every 45 seconds."
	warning.add_theme_color_override("font_color",ui.HOT if replacing else ui.PAPER)
	_reset()
	ui.menu.hide()
	view.show()

func visible() -> bool:
	return view.visible

func cancel():
	if visible():
		view.hide()
		ui.menu.show()

func _start():
	if not visible():
		return
	var settings := {"tool":tool}
	for key in fields:
		_adjust(key,0)
		settings[key] = fields[key].text.to_int()
	cancel()
	if kind=="host":
		ui.lobby.open_host(settings)
	else:
		ui.game.start(kind,settings)
