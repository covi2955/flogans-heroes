extends SceneTree
## Read the actual HUD controls after the same update as a playable frame.
var g
var p
var ui
var risks
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func fits(label:Label) -> bool:
	var font = label.get_theme_font("font")
	var size = label.get_theme_font_size("font_size")
	return font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=label.size.x

func displayed() -> Dictionary:
	ui.update(0.01,p)
	var result := {}
	for row in risks.rows:
		if row.cause.is_visible_in_tree():
			result[row.cause.text] = row.level.text
			check(fits(row.level) and fits(row.cause),"fits row "+row.cause.text)
	return result

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	ui = g.ui
	risks = ui.risks
	ui.resume.button_pressed = false
	g.host_save = false
	g.start("solo")
	g.set_physics_process(false)
	g.set_process(false)
	p = g.me
	await physics_frame
	await physics_frame
	var s = p.state
	g.clock.time = 720.0
	p.warp(Vector3(1,0,0))
	s.seen = true
	s.heat = 80.0
	s.dirt = 8
	s.hands = ["spoon","bone"]
	check(displayed().is_empty() and not risks.panel.visible,"innocent hands and old heat don't warn")
	check(ui.alert.modulate==Color.WHITE and fits(ui.alert),"being seen alone does not turn the meter red")
	check(ui.security_marks.back().get_rect().end.x<=ui.security_marks.back().get_parent().size.x,"all security marks fit")

	p.warp(Vector3(12,0,-10))
	s.hands = ["pick","rations"]
	s.emote = "jacks"
	var list := displayed()
	check(list.size()==4 and list.get("Left  ·  Pick")=="75% BASE" and list.get("Right  ·  Ration pack")=="5% BASE","both items have individual risk percentages")
	check(list.get("Commandant’s office")=="ALARM" and list.get("Jumping jacks here")=="CONCERN","location and action are visible with both hand risks")
	s.hands[1] = ""
	s.emote = ""
	s.task = "file"
	s.finish = g.clock.elapsed+1
	list = displayed()
	check(list.size()==3 and list.get("Stealing intelligence")=="ALARM","copying a file stacks with the room and the remaining item")
	s.task = ""
	g.clock.time = 1320.0
	s.drunk = 55.0
	s.uniform = true
	ui.emote_menu.show()
	list = displayed()
	check(list.get("Visibly drunk")=="ALERT" and list.get("Out past curfew")=="ALERT","two simultaneous ongoing offenses")
	check(ui.disguise_label.get_rect().end.y<=risks.panel.position.y and risks.panel.get_rect().end.y<=ui.emote_menu.position.y,"list clears uniform and emote menu")
	ui.emote_menu.hide()
	s.erase("uniform")
	s.drunk = 0.0
	p.warp(Vector3.ZERO)
	g.roll_call()
	list = displayed()
	check(list.size()==1 and list.has("Left  ·  Pick"),"attendance suppresses curfew, not a pick")
	s.hands = ["spoon",""]
	g._schedule(0.02)
	check(displayed().is_empty() and ui.event.text.ends_with("25s"),"warnings give way to a curfew countdown")
	s.duty = 2.0
	g.roll_call()
	g._tick_pow(p,0.5)
	check(s.duty==2.0,"extra duty clock pauses during assembly")
	g._schedule(0.01)
	s.duty = 0.0
	g.clock.time = 720.0
	s.hands = ["shovel",""]
	p.warp(Vector3(0,-3,0))
	check(displayed().is_empty(),"hands underground are hidden")
	p.warp(Vector3.ZERO)
	s.trick = {"kind":"cart","role":"rider"}
	risks.update(p,false)
	check(not risks.panel.visible,"cart rider's hands are concealed")
	s.erase("trick")
	s.hands = ["spoon",""]
	g.patrol._accuse(g.patrol.guards[0],p,false,"Stealing wood")
	g._schedule(0.02)
	list = displayed()
	check(list.size()==1 and list.get("Stealing wood")=="WANTED","original pursuit reason survives a roll call")
	g.punish(p,"Caught")
	check(displayed().is_empty() and not s.has("wanted_for"),"capture clears pursuit and warnings")
	g._capture(p,0.9)
	g._capture(p,0.9)
	g.clock.time = 1320.0
	g.clock.grace = 0.0
	g._tick_pow(p,s.jail)
	check(displayed().is_empty() and ui.event.text.ends_with("15s"),"nighttime release gives a safe return period")
	g.clock.elapsed += 15.1
	check(displayed().get("Out past curfew")=="ALERT","curfew resumes after release grace")
	print("%d personal risk HUD checks, %d failures"%[checks,failures])
	await create_timer(1.1).timeout
	quit(1 if failures else 0)
