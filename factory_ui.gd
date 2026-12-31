extends RefCounted
## Local station controls. Keep the work button alive while snapshots replace
## the station data, and send actions to the host just like using a hand.
const CARD := Color("203e49")
const ROW := Color("315563")
const BLUE := Color("99dcff")
const HEADING_SIZE := 29
var ui
var game
var shop
var layer: Control
var panel: Panel
var heading: Label
var badge: Label
var subtitle: Label
var columns := []
var controls := []
var work: Button
var mode: Button
var power: Label
var detail: Label
var gauge: Panel
var bar: Panel
var cell: Vector3i
var held := false
var key_held := false
var previous := {}

func setup(owner):
	ui = owner
	game = ui.game
	shop = game.workshops
	layer = ui.layer()
	layer.hide()
	panel = ui.panel(layer,-541,-230,1082,536,Color("102a35fc"),0.5,0.5)
	heading = ui.label(panel,"",24,11,362,45,HEADING_SIZE,ui.PAPER,true)
	badge = ui.label(panel,"",395,13,518,40,18,ui.MINT,true,2)
	_button(panel,"F   Close",932,15,126,36,close,ui.PAPER)
	subtitle = ui.label(panel,"",26,54,1030,26,16,ui.GOLD)
	for i in 3:
		var tint:Color = [ui.GOLD,BLUE,ui.MINT][i]
		var card = ui.panel(panel,22+350*i,93,338,323,CARD)
		var title = ui.label(card,"",14,8,310,31,17,tint,true)
		var scroll = ui.rect(card,ScrollContainer.new(),12,47,314,261)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation",6)
		scroll.add_child(list)
		columns.append({"title":title,"list":list,"scroll":scroll,"rows":[]})
	# These controls load one physical item or one unit of stock per click.
	for item in ["left","right","wood","scrap","dirt","goods","toys"]:
		var cmd:String = ("put_" if item in ["left","right"] else "load_")+item
		var b = _button(columns[1].list,"",0,0,300,31,_act.bind(cmd),BLUE)
		b.custom_minimum_size.y = 31
		controls.append({"item":item,"button":b})
	mode = _button(panel,"",22,437,338,43,_change_mode,ui.MINT)
	power = ui.label(panel,"",22,486,344,29,15,ui.PAPER,true,1)
	detail = ui.label(panel,"",374,433,334,35,16,ui.PAPER,true,1)
	gauge = ui.panel(panel,383,477,316,14,ROW)
	bar = ui.panel(gauge,0,0,0,14,ui.GOLD)
	work = _button(panel,"Hold to work    /    Space",722,437,338,58,_stop.bind(false),ui.GOLD)
	work.button_down.connect(_start.bind(false))
	work.button_up.connect(_stop.bind(false))

func _button(parent,text:String,x:int,y:int,w:int,h:int,action:Callable,tint:Color) -> Button:
	var b:Button = ui.button(parent,text,x,y,w,h,action,tint)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_color_override("font_disabled_color",Color("b7cbd1"))
	b.add_theme_stylebox_override("disabled",ui.style(ROW,7))
	return b

func _act(key:String):
	if ui.mode=="station":
		game.link.act(key)

func _start(keyboard:bool):
	if not held and not work.disabled and work.visible and ui.mode=="station":
		held = true
		key_held = keyboard
		_act("work_start")

func _stop(keyboard:bool):
	if held and key_held==keyboard:
		held = false
		_act("work_stop")

func _change_mode():
	_stop(key_held)
	var job:Dictionary = game.machines.get(cell,{})
	_act("mode" if job.get("geared",false) else "upgrade")

func handle(event:InputEvent):
	if event is InputEventKey and not event.echo:
		if event.pressed and (event.physical_keycode in [KEY_F,KEY_ESCAPE] or event.keycode==KEY_ESCAPE):
			close()
		elif event.physical_keycode==KEY_SPACE:
			if event.pressed:
				_start(true)
			else:
				_stop(true)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_stop(false)

func open(p) -> bool:
	if p.state.jail>0 or p.state.capture>0 or p.state.task!="" or p.ladder.active():
		return false
	var job:Dictionary = shop.current(p)
	if job.is_empty() or job.kind=="spa" or game.inventory.target(p) or game.use_hatch(p,game.shaft(p)):
		return false
	cell = game.terrain.cell_at(p.position)
	game.link.act("dig_stop")
	game.comms.talk(false)
	ui.mode = "station"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	previous.clear()
	for col in columns:
		col.scroll.scroll_vertical = 0
	layer.show()
	update(p)
	return true

func close():
	if ui.mode!="station":
		return
	_stop(key_held)
	layer.hide()
	ui.mode = "game"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _rows(index:int,title:String,rows:Array):
	var col:Dictionary = columns[index]
	col.title.text = title
	if col.rows==rows:
		return
	col.rows = rows
	var list:VBoxContainer = col.list
	for child in list.get_children():
		if child.has_meta("row"):
			list.remove_child(child)
			child.queue_free()
	for row in rows:
		var node:Control
		if row[1]=="":
			node = ui.label(list,row[0],0,0,297,40,15,ui.PAPER)
			node.clip_text = false
			node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			node.custom_minimum_size.y = 39
		else:
			var b := _button(list,row[0],0,0,294,38,_act.bind(row[1]),row[2])
			b.custom_minimum_size.y = 47 if "\n" in row[0] else 36
			b.add_theme_font_size_override("font_size",14)
			if row[2]==ROW:
				for state in ["font_color","font_hover_color","font_pressed_color"]:
					b.add_theme_color_override(state,ui.PAPER)
			node = b
		node.set_meta("row",true)

func _recipes(job:Dictionary):
	if previous.get("recipe")==job.recipe:
		return
	previous.recipe = job.recipe
	var rows := []
	var options:Dictionary = shop.recipes[job.kind]
	for key in options:
		var spec:Dictionary = options[key]
		var cost := PackedStringArray()
		for item in spec.cost:
			cost.append("%d × %s" % [spec.cost[item],shop.title(item).to_lower()])
		var product:String = shop.title(spec.product)
		if job.kind=="chemist":
			product += "   /   Sabotage" if spec.product=="demolition" else "   /   Distraction"
		if spec.amount>1:
			product = str(spec.amount)+" × "+product
		var text := product+"\n"+"  +  ".join(cost)
		rows.append([text,"recipe_"+key,ui.GOLD if job.recipe==key else ROW])
	_rows(0,"01    RECIPE      /      %d sec" % shop.STATIONS[job.kind].time,rows)

func _box(index:int,job:Dictionary,storage:bool):
	var input := index==1 and not storage
	var box:Dictionary = job.input if input or storage else job.output
	if previous.get(index)==box:
		return
	previous[index] = box.duplicate()
	var name := "02    INPUT" if input else "03    OUTPUT"
	var cap:int = shop.INPUT_SIZE if input else shop.OUTPUT_SIZE
	if storage:
		name = "STORED"
		cap = shop.BIN_SIZE
	var rows := []
	for item in box:
		rows.append(["Take    %s    × %d" % [shop.title(item),box[item]],("out_" if index==2 else "in_")+item,BLUE if input else ui.MINT])
	if rows.is_empty():
		var hint := "Finished batches appear here."
		if storage:
			hint = "Empty. Load items here or connect an incoming conveyor."
		elif input:
			hint = "No ingredients loaded yet."
		rows.append([hint,""])
	_rows(index,"%s      /      %d of %d" % [name,shop.count(box),cap],rows)

func _loads(p,job:Dictionary):
	for ctl in controls:
		var b:Button = ctl.button
		var item:String = ctl.item
		var slot := ["left","right"].find(item)
		var held_item:String = p.state.hands[slot] if slot>=0 else ""
		b.visible = job.kind!="boiler" and (slot>=0 or shop.accepts(job.kind,item))
		if not b.visible:
			continue
		if slot>=0:
			b.text = "%s    /    %s" % [item.capitalize(),shop.title(held_item) if held_item!="" else "Empty hand"]
			if shop.accepts(job.kind,held_item):
				b.text = "+  Load "+b.text.to_lower()
			b.disabled = not shop.can_load(job,held_item)
		else:
			var n:int = p.state.dirt if item=="dirt" else game.stock[item]
			b.text = "+  Load %s    /    %d left" % [shop.title(item).to_lower(),n]
			b.disabled = n==0 or not shop.can_load(job,item)

func _network():
	var rows := []
	for link in game.drive.links:
		if cell!=link.a and cell!=link.b:
			continue
		var other:Vector3i = link.b if link.a==cell else link.a
		var title:String = shop.STATIONS[game.machines[other].kind].title
		var what := "Belt" if link.kind=="belt" else ("To" if cell==link.a else "From")
		var state := "Blocked" if link.blocked else ("On" if link.powered else "Off")
		rows.append(["%s   •   %s   /   %s" % [what,title,state],""])
	if rows.is_empty():
		rows.append(["No connections. Use a wrench here and again at the other end.",""])
	_rows(2,"CONNECTIONS",rows)

func _auxiliary(job:Dictionary):
	var boiler:bool = job.kind=="boiler"
	mode.hide()
	gauge.hide()
	work.hide()
	detail.position.x = 380
	detail.size.x = 675
	detail.text = "Choose a source and destination with the wrench. Repeat to remove."
	power.position.y = 436
	subtitle.text = "Y   Switch drive belt / conveyor      •      K   Cancel connection      •      Close this panel to use a wrench"
	if boiler:
		_rows(0,"STEAM POWER",[
			["Each boiler supplies %d power." % game.drive.BOILER_POWER,""],
			["Connect extra boilers to the same line to combine their power.",""],
			["All machines on an overloaded line stop until you lower demand or add power.",""]])
		_rows(1,"LINE LOAD",[
			["Automatic bench    /    %d power" % game.drive.MACHINE_LOAD,""],
			["Outgoing conveyor    /    %d power" % game.drive.CONVEYOR_LOAD,""],
			["Manual benches and storage draw no power on their own.",""]])
	else:
		_box(0,job,true)
		_rows(1,"LOAD ONE ITEM",[["Click a stored item to take one. Bulk goods go back into camp stock.",""]])
	_network()

func _production(p,job:Dictionary):
	_recipes(job)
	_box(1,job,false)
	_box(2,job,false)
	mode.show()
	gauge.show()
	work.show()
	power.position.y = 486
	detail.position.x = 374
	detail.size.x = 334
	var option:Dictionary = shop.selected(job)
	var name:String = shop.title(job.get("product",option.get("product","")))
	subtitle.text = "Choose a recipe, then load ingredients. Click any item in a box to take one."
	if not option.is_empty():
		var needs := PackedStringArray()
		for item in option.cost:
			needs.append("%s  %d loaded / %d needed" % [shop.title(item),job.input.get(item,0),option.cost[item]])
		subtitle.text = name+"     •     "+("Next batch     " if job.remaining>0 else "")+"     •     ".join(needs)
		if option.product in game.economy.PRICES:
			subtitle.text += "      /      Sells for $%d"%game.economy.PRICES[option.product]
	if job.geared:
		mode.text = "Switch to manual" if job.auto else "Switch to automatic"
		mode.disabled = false
	else:
		mode.text = "Fit gear    /    Wrench + %d scrap"%shop.GEAR_COST
		mode.disabled = "wrench" not in p.state.hands or game.stock.scrap<shop.GEAR_COST
		power.text = "Use a wrench to automate this station"
	var issue:String = shop.blocked(job)
	var status := "Ready"
	if job.remaining>0:
		status = "%s     %.1fs" % ["Working" if job.running else "Paused",job.remaining]
	elif issue!="":
		status = issue
	detail.text = status
	bar.size.x = 316.0*(1.0-job.remaining/float(shop.STATIONS[job.kind].time)) if job.remaining>0 else 0.0
	bar.visible = bar.size.x>0
	work.disabled = job.auto or (job.worker!="" and job.worker!=p.state.name) or issue!=""
	if job.auto:
		work.text = "Automatic" if issue=="" else issue
	elif job.worker!="":
		work.text = "Working…" if job.worker==p.state.name else job.worker+" is working"
	else:
		work.text = "Hold to work    /    Space"

func _wrench_hint(p,job:Dictionary):
	if "wrench" not in p.state.hands or p.position.y>=-1 or ui.book.visible or ui.intel_ui.brief.visible:
		return
	var s = p.state
	var kind:String = s.get("wire_kind","belt")
	var name := "DRIVE BELT" if kind=="belt" else "CONVEYOR"
	var how := "Click the wrench at the source"
	if s.has("wiring"):
		how = "Click at destination   /   K cancels"
		if not job.is_empty():
			var here:Vector3i = game.terrain.cell_at(p.position)
			var issue:String = game.drive.problem(s.wiring,here,kind)
			how = "Click to connect or remove" if issue=="" else issue
			if here==s.wiring:
				how = "Source selected   /   Click again to cancel"
	elif job.get("kind","") in shop.recipes and not job.geared:
		how = "Click wrench to fit gear   /   %d scrap"%shop.GEAR_COST
	ui.hint.text = "%s     •     Y   Switch     •     K   Cancel\n%s" % [name,how]

func update(p):
	var job:Dictionary = shop.current(p)
	if ui.mode!="station":
		_wrench_hint(p,job)
		return
	if job.is_empty() or p.state.jail>0 or p.state.capture>0 or p.ladder.active() or game.terrain.cell_at(p.position)!=cell:
		close()
		return
	ui.dot.hide()
	ui.prompt.text = ""
	ui.hint.text = ""
	var title:String = shop.STATIONS[job.kind].title.to_upper()
	if title!=heading.text:
		heading.text = title
		var font := heading.get_theme_font("font")
		var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,HEADING_SIZE).x
		heading.add_theme_font_size_override("font_size",floori(HEADING_SIZE*minf(1.0,heading.size.x/width)))
	var tint:Color = ui.HOT if job.get("overloaded",false) else ui.MINT
	badge.add_theme_color_override("font_color",tint)
	power.add_theme_color_override("font_color",tint)
	var line := "%d demand    /    %d power" % [job.get("load",0),job.get("supply",0)]
	power.text = line
	var mode_name := "AUTOMATIC" if job.auto else "MANUAL"
	if job.kind in ["boiler","bin"]:
		mode_name = "GEAR"
	var state := "OVERLOAD" if job.get("overloaded",false) else ("POWERED" if job.get("powered",false) else "NO POWER")
	badge.text = mode_name+"     /     "+state if job.geared else mode_name
	_loads(p,job)
	if job.kind in shop.recipes:
		_production(p,job)
	else:
		_auxiliary(job)
