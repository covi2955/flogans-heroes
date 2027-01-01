extends RefCounted
## Show all the local prisoner's risks, separate from the shared alarm meter.
## Never sample vision or advance a guard's memory from the HUD.
const ROW_HEIGHT := 25
var ui
var game
var panel:Panel
var glance:Label
var rows := []
var count := 0
var pursuit := ""

func setup(owner):
	ui = owner
	game = ui.game
	panel = ui.panel(ui.hud,21,164,322,40)
	ui.label(panel,"YOUR RISKS",15,5,110,25,15,ui.GOLD,true)
	glance = ui.label(panel,"",125,5,182,25,14,ui.PAPER,false,2)
	panel.hide()

func _row(severity:String,cause:String,color:Color):
	if cause==pursuit and severity!="WANTED":
		return
	if count==rows.size():
		var y := 32+count*ROW_HEIGHT
		var badge = ui.panel(panel,13,y+2,84,21,Color.WHITE)
		rows.append({"badge":badge,
			"level":ui.label(panel,"",13,y,84,ROW_HEIGHT,13,ui.INK,true,1),
			"cause":ui.label(panel,"",108,y,204,ROW_HEIGHT,15,ui.PAPER)})
	var row = rows[count]
	row.badge.modulate = color
	row.level.text = severity
	row.cause.text = cause
	count += 1

func _hands(s):
	var risky := false
	for i in 2:
		var item:String = s.hands[i]
		var base:int = game.inventory.risk(item)
		if base==0:
			continue
		risky = true
		var hand := "Left" if i==0 else "Right"
		_row("%d%% BASE"%base,hand+"  ·  "+game.inventory.NAMES[item],ui.HOT if base>=50 else ui.GOLD)
	if risky and s.has("hand_glance"):
		var percent:float = s.hand_glance*100.0
		glance.text = "Last hand check  "+("<1%" if percent<1 else "%d%%"%roundi(percent))

func _collect(p):
	var s = p.state
	var clock = game.clock
	var patrol = game.patrol
	pursuit = s.get("wanted_for","Earlier offense") if s.wanted else ""
	if pursuit!="":
		_row("WANTED",pursuit,ui.HOT)
	if clock.phase=="SEARCH" and not s.present:
		_row("SEARCH","Missed roll call",ui.HOT)
	if s.get("soil_seen_until",0.0)>clock.elapsed:
		_row("SPOTTED","Scattering soil",ui.HOT)
	if s.peeking:
		_row("EXPOSED","Peeking through hatch",ui.GOLD)
		return
	if p.position.y < -0.7 or game.carts.concealed(p,null):
		return
	if not s.fence.is_empty():
		_row("CHASE","Lifting the fence",ui.HOT)
	var area:String = patrol.restricted_area(p.position)
	if area!="":
		_row("ALARM",area,ui.HOT)
	if s.task in game.inventory.PACKETS:
		_row("ALARM","Stealing intelligence",ui.HOT)
	if s.excavation.get("above",false):
		_row("RAID","Opening a shaft",ui.HOT)
	if s.emote!="" and not game.Casual.fits(p):
		_row("CONCERN",game.Casual.TITLES[s.emote]+" here",ui.GOLD)
	var village:bool = patrol.in_village(p.position)
	if village:
		_row("ALARM","Prisoner in village",ui.HOT)
	if s.get("trick",{}).get("kind")=="vehicle" and (village or game.inside(p.position)):
		_row("ALARM","Stolen vehicle",ui.HOT)
	if patrol.breaking_curfew(p):
		_row("ALERT","Out past curfew",ui.GOLD)
	if patrol.visibly_drunk(p) and (village or game.inside(p.position)):
		_row("ALERT","Visibly drunk",ui.GOLD)
	_hands(s)

func update(p,reading:bool):
	count = 0
	glance.text = "" if p.state.wanted else "If spotted"
	if (ui.mode=="game" and p.state.capture<=0 and p.state.jail<=0 and not reading
			and not ui.book.visible and not ui.intel_ui.brief.visible and not ui.district.visible):
		_collect(p)
	panel.visible = count>0
	for i in rows.size():
		for node in rows[i].values():
			node.visible = i<count
	panel.size.y = 41+ROW_HEIGHT*count
	# Keep the HUD column clear for the shop and the act-casual menu.
	var bottom := 164.0
	if panel.visible:
		bottom += panel.size.y+6
	ui.economy_ui.card.position.y = bottom
	ui.emote_menu.position.y = maxf(bottom, (ui.hud.size.y-ui.emote_menu.size.y)*0.5)
