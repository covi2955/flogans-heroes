extends RefCounted
## Each scoring opportunity supplies its own rules for when it is available.
## Its window returns the start in elapsed host seconds, or -1 when closed.
## Sources read replicated host state, so joining or resuming needs no replay.

const DISPLAY_SECONDS := 6.0
const WIDTH := 514
const HEIGHT := 102

class Offer:
	var key: String
	var title: String
	var objective: String
	var location: String
	var reward: int
	var duration: float
	var caption: String
	var window: Callable
	var start := -1

var offers: Dictionary = {}
var waiting: Array[String] = []
var current := ""
var age := 0.0
var ui
var top := 9.0
var original_y := {}
var card: Panel
var heading: Label
var detail: Label
var time_left: Label
var points: Label
var line: ColorRect

func register(key:String, title:String, objective:String, location:String, reward:int,
		duration:float, window:Callable, caption:=""):
	assert(key!="" and not offers.has(key) and duration>0 and window.is_valid())
	var offer := Offer.new()
	offer.key = key
	offer.title = title
	offer.objective = objective
	offer.location = location
	offer.reward = reward
	offer.duration = duration
	offer.window = window
	offer.caption = caption
	offers[key] = offer

func setup(owner):
	ui = owner
	for label in [ui.compass,ui.event,ui.feed]:
		original_y[label] = label.position.y
	# A separate, non-interactive layer stays visible in the online session
	# menu, briefing and Klink. Gameplay retains all controls.
	var overlay = ui.layer()
	overlay.name = "CampEvents"
	card = ui.panel(overlay,-WIDTH/2,9,WIDTH,HEIGHT,Color("102a35fa"),0.5)
	card.name = "Opportunity"
	var border = ui.style(Color("102a35fa"),10)
	border.border_color = Color("c88d41")
	border.set_border_width_all(2)
	card.add_theme_stylebox_override("panel",border)
	var tab = ui.panel(card,16,11,142,23,ui.GOLD)
	ui.label(tab,"CAMP EVENT",23,0,115,23,14,ui.INK,true,1)
	var star := Polygon2D.new()
	tab.add_child(star)
	star.position = Vector2(18,11.5)
	star.color = ui.INK
	var vertices := PackedVector2Array()
	for i in 10:
		vertices.append(Vector2.UP.rotated(i*PI/5.0)*(8.5 if i%2==0 else 4.0))
	star.polygon = vertices
	time_left = ui.label(card,"",170,10,198,25,15,ui.MINT,true)
	heading = ui.label(card,"",16,34,366,34,23,ui.PAPER,true)
	detail = ui.label(card,"",17,67,364,23,15,ui.PAPER)
	var stamp = ui.panel(card,390,12,110,75,Color("254954"))
	points = ui.label(stamp,"",2,6,106,39,27,ui.GOLD,true,1)
	ui.label(stamp,"REWARD",2,42,106,24,14,ui.PAPER,true,1)
	line = ui.rect(card,ColorRect.new(),10,HEIGHT-5,WIDTH-20,3)
	line.color = ui.GOLD
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in overlay.find_children("*","Control",true,false):
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.hide()

func set_paused(paused:bool):
	# Leave space for the title of the pause menu even in online games,
	# where new events can start while the player is copying an address.
	top = 2.0 if paused else 9.0
	card.pivot_offset = Vector2(WIDTH/2,0)
	card.scale = Vector2.ONE*(0.73 if paused else 1.0)
	card.position.y = top

func _close():
	current = ""
	card.hide()
	for label in original_y:
		label.position.y = original_y[label]

func _fit(label:Label, text:String, size:int):
	var font := label.get_theme_font("font")
	while size>13 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>label.size.x:
		size -= 1
	label.add_theme_font_size_override("font_size",size)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = text

func _open(offer:Offer):
	current = offer.key
	age = 0.0
	_fit(heading,offer.title,23)
	_fit(detail,offer.objective+"   •   "+offer.location,15)
	_fit(points,"%d pts" % offer.reward,27)
	card.show()
	ui.compass.position.y = top+HEIGHT+2
	ui.event.position.y = ui.compass.position.y+ui.compass.size.y
	ui.feed.position.y = ui.event.position.y+ui.event.size.y
	ui.game.sounds.play("dispatch")

func update(dt:float):
	var clock = ui.game.clock
	var now:float = clock.elapsed
	# Only enqueue a new occurrence. Drop offers claimed or expired while
	# waiting, and never let a routine feed message overwrite this banner.
	for offer:Offer in offers.values():
		var start:int = offer.window.call()
		if start<0 or now<start or now>=start+offer.duration:
			start = -1
		if start==offer.start:
			continue
		offer.start = start
		waiting.erase(offer.key)
		if current==offer.key:
			_close()
		if start>=0:
			waiting.append(offer.key)
	if current!="":
		age += dt
		if age>=DISPLAY_SECONDS:
			_close()
	if current=="" and not waiting.is_empty():
		_open(offers[waiting.pop_front()])
	if current=="":
		return
	var active:Offer = offers[current]
	var remaining := active.start+active.duration-now
	var seconds := ceili(remaining)
	# The general can recover his dossier early and a delivery can end
	# anywhere on the route. Only advertise a deadline for timed offers.
	time_left.text = active.caption if active.caption!="" else "%d:%02d LEFT" % [int(seconds/60),seconds%60]
	time_left.add_theme_color_override("font_color",ui.HOT if remaining<=10 else ui.MINT)
	line.size.x = (WIDTH-20)*(clampf(remaining/active.duration,0,1) if active.caption=="" else 1.0)
	var reveal := smoothstep(0.0,0.24,age)
	card.position.y = top-16*(1-reveal)
	card.modulate.a = (0.55+0.45*reveal)*smoothstep(0,0.32,DISPLAY_SECONDS-age)
