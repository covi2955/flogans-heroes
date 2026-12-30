extends SceneTree
## Exercise the actual panel, keyboard focus, pointer capture and release.
const CELL := Vector3i(0,-1,-3)
var g
var panel
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(condition:bool,what:String):
	checks += 1
	if not condition:
		failures += 1
		push_error(what)

func key(code:Key,pressed:=true):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event,true)
	g.ui.update(0,g.me)

func point(button:Button,down:bool):
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center() if button else Vector2(3,3)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)
	g.ui.update(0,g.me)

func click(button:Button):
	point(button,true)
	point(button,false)

func layout():
	await process_frame
	await process_frame

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.host_save = false
	g.set_process(false)
	g.set_physics_process(false)
	g.stock.wood = 6
	g.stock.scrap = 5
	g.terrain.dig(CELL,false)
	g.terrain.brace(CELL)
	g.me.warp(Vector3(CELL)*3.0)
	g.me.state.hands = ["",""]
	panel = g.ui.factory_ui
	await layout()
	key(KEY_H)
	check(g.machines.has(CELL),"H builds workbench")
	var job:Dictionary = g.machines[CELL]
	key(KEY_F)
	await layout()
	check(g.ui.mode=="station" and panel.layer.visible,"F opens station")
	check(not job.geared and not job.auto and panel.work.disabled,"starts manual and requires a recipe")
	var recipes:VBoxContainer = panel.columns[0].list
	for b in recipes.get_children():
		if b.text.begins_with("Wrench"):
			click(b)
			break
	check(job.recipe=="wrench","select with pointer")
	for item in panel.controls:
		if item.item=="scrap":
			click(item.button)
			click(item.button)
	check(job.input=={"scrap":2} and g.stock.scrap==3 and not panel.work.disabled,"load two scrap through stock buttons")
	point(panel.work,true)
	g.workshops.tick(1.0)
	check(job.worker!="" and job.remaining==4.0,"press and hold begins manual batch")
	point(null,false)
	g.workshops.tick(0.75)
	check(job.worker=="" and job.remaining==4.0,"release outside button pauses work")
	key(KEY_SPACE)
	g.workshops.tick(1.5)
	key(KEY_SPACE,false)
	check(job.remaining==2.5 and job.input.is_empty() and job.worker=="","Space uses same paid batch and pauses on release")
	key(KEY_SPACE)
	key(KEY_ESCAPE)
	check(g.ui.mode=="game" and not panel.layer.visible and job.worker=="","escape stops work and closes panel")
	key(KEY_SPACE,false)
	key(KEY_F)
	key(KEY_SPACE)
	g.workshops.tick(3)
	key(KEY_SPACE,false)
	await layout()
	check(job.output=={"wrench":1},"finished item waits in output")
	var take = panel.columns[2].list.get_child(0)
	if take is Button:
		click(take)
	check(job.output.is_empty() and g.me.state.hands==["wrench",""],"click to collect tool")
	click(panel.mode)
	check(job.geared and job.auto and g.stock.scrap==1 and panel.work.disabled,"upgrade button uses two scrap")
	click(panel.mode)
	check(job.geared and not job.auto,"gear stays fitted switching to manual")
	key(KEY_F)
	g.me.state.busy = 0
	key(KEY_Y)
	check(g.me.state.wire_kind=="conveyor","wrench switches to conveyor")
	point(panel.work,true)
	point(panel.work,false)
	check(g.me.state.has("wiring"),"click the hand to choose a connection")
	key(KEY_K)
	check(not g.me.state.has("wiring"),"cancel pending selection")
	key(KEY_F)
	g.cave_in(CELL)
	g.ui.update(0,g.me)
	check(g.ui.mode=="game" and not panel.layer.visible,"collapsed room closes station")
	g.queue_free()
	await create_timer(0.3).timeout
	print("%d station interface checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
