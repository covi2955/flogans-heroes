extends SceneTree
## General store key bindings, recipe costs, physical hands and station controls.
const BENCH := Vector3i(0,-1,-3)
const MUSIC := BENCH+Vector3i.RIGHT
const STORE := Vector3(-9,0.02,-62)
var g
var p
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func act(action:String):
	p.state.busy = 0
	g.act(1,action)

func press(key:Key):
	p.state.busy = 0
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	g._input(event)
	g.ui.update(0,p)

func fits(label:Label):
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	check(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=label.size.x,"label fits "+label.text)

func purchases():
	var hud = g.ui.economy_ui
	g.stock.cash = 100
	act("shop_guitar")
	check(g.stock.cash==100 and p.state.hands==["spoon",""],"no mail orders")
	p.warp(STORE)
	var delta:Vector3 = g.world.props.shop.pos-p.position-Vector3.UP*1.48
	g.yaw = atan2(-delta.x,-delta.z)
	g.tilt = asin(delta.normalized().y)
	p.yaw = g.yaw
	p.tilt = g.tilt
	g.ui.update(0,p)
	check(hud.card.visible and not hud.music_page,"looking at store opens main catalogue")
	press(KEY_M)
	check(hud.music_page and not hud.rows[5].key.visible,"show only the instruments")
	fits(hud.heading)
	fits(hud.page_hint)
	fits(hud.balance)
	fits(hud.footer)
	for item in g.economy.INSTRUMENTS:
		var spec:Dictionary = g.economy.INSTRUMENTS[item]
		var row:Dictionary = hud.rows[spec.key-1]
		check(row.name.text==g.inventory.NAMES[item] and row.cost.text=="$%d"%spec.cash,"store listing for "+item)
		g.stock.cash = spec.cash-1
		press(KEY_0+spec.key)
		check(g.stock.cash==spec.cash-1 and p.state.hands[1]=="","insufficient cash for "+item)
		g.stock.cash = spec.cash*2
		press(KEY_0+spec.key)
		press(KEY_0+spec.key)
		check(g.stock.cash==spec.cash and p.state.hands==["spoon",item],"charged once with one free hand for "+item)
		check(g.patrol.perception.hand_risk(g.patrol.guards[0],p)==0,"zero suspicion for "+item)
		fits(hud.slots[1].detail)
		g.inventory.take(p,1)
	press(KEY_M)
	check(not hud.music_page and hud.rows[5].key.visible,"toggle back to general goods")
	g.stock.cash = g.economy.GOODS.press.cash
	press(KEY_1)
	check(p.state.hands[1]=="press","ordinary store shortcuts still work")
	press(KEY_M)
	p.warp(Vector3(BENCH)*g.terrain.CELL)
	g.ui.update(0,p)
	check(not hud.card.visible and not hud.music_page,"leaving the shop resets the page")

func build(item:String,cost:Dictionary):
	var job:Dictionary = g.workshops.current(p)
	act("recipe_"+item)
	for part in cost:
		for i in cost[part]:
			act("load_"+part)
	var seconds:float = g.RECIPES[job.kind].time
	g.workshops.tick(seconds)
	check(job.input==cost and job.output.is_empty(),"waiting for operator to make "+item)
	act("work_start")
	g.workshops.tick(seconds)
	check(job.output=={item:1} and job.input.is_empty(),"made one "+item)
	act("out_"+item)
	check(p.state.hands==[item,""] and job.output.is_empty(),"collected "+item)

func workshop():
	p.state.hands = ["",""]
	g.stock.wood = 20
	g.stock.scrap = 20
	act("bench")
	act("recipe_guitar")
	check(g.machines[BENCH].recipe=="","ordinary bench cannot make instruments")
	build("musicbench",{"wood":3,"scrap":2})
	p.warp(Vector3(MUSIC)*g.terrain.CELL)
	act("left")
	var job:Dictionary = g.workshops.current(p)
	check(job.kind=="musicbench" and not job.geared and not job.auto,"assembled a manual instrument workshop")
	press(KEY_F)
	fits(g.ui.factory_ui.heading)
	check(g.ui.factory_ui.columns[0].rows.size()==5,"station offers all five recipes")
	press(KEY_F)
	for item in g.economy.INSTRUMENTS:
		build(item,g.economy.INSTRUMENTS[item].cost)
		check(g.workshops.accepts("bin",item),"can store "+item)
		g.inventory.take(p,0)
	g.inventory.give(p,"wrench")
	act("left")
	check(job.geared and job.auto and not job.powered,"automation upgrade requires external power")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.host_save = false
	g.set_process(false)
	g.set_physics_process(false)
	p = g.me
	for cell in [BENCH,MUSIC]:
		g.terrain.dig(cell,false)
		g.terrain.brace(cell)
	await physics_frame
	await physics_frame
	purchases()
	workshop()
	g.queue_free()
	await create_timer(0.3).timeout
	print("%d instrument shop checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
