extends SceneTree
## Manual recipes, station input and output, compatibility and persistence.
const BENCH := Vector3i(0,-1,-3)
const STORE := Vector3(-9,0.02,-62)
var g
var p
var cells := {"bench":BENCH}
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func press(code:Key):
	p.state.busy = 0
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	g._input(event)

func use(action:String,id:=1):
	g.players[id].state.busy = 0
	g.act(id,action)

func store():
	p.warp(STORE)
	var delta:Vector3 = g.world.props.shop.pos-p.position-Vector3.UP*1.48
	g.yaw = atan2(-delta.x,-delta.z)
	g.tilt = asin(delta.normalized().y)
	p.yaw = g.yaw
	p.tilt = g.tilt
	check(g.focus(p)=="shop","standing at general store")

func visit(kind:String):
	p.warp(Vector3(cells[kind])*3.0)
	g.yaw = 0.0
	g.tilt = -0.3
	p.yaw = g.yaw
	p.tilt = g.tilt
	g.ui.update(0,p)

func field_book():
	g.ui.book.show()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	g._input(wheel)
	check(g.ui.recipes_page.visible and not g.ui.controls_page.visible,"scroll to recipes")
	for line in g.ui.recipes_page.get_children():
		var font = line.get_theme_font("font")
		for t in line.text.split("\n"):
			var width = font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,line.get_theme_font_size("font_size")).x
			check(width<=line.size.x,"recipe page fits "+t)
	g.ui.update(0,p)
	check(not g.ui.book.visible and g.ui.controls_page.visible and not g.ui.recipes_page.visible,"reopen to controls")

func construct():
	g.stock.wood = 50
	g.stock.scrap = 50
	g.stock.cash = 80
	p.state.hands = ["",""]
	visit("bench")
	press(KEY_H)
	check(g.economy.at_bench(p),"starter workbench")
	var bench:Dictionary = g.workshops.current(p)
	use("recipe_component")
	check(bench.recipe!="component","components cannot be crafted")
	use("recipe_chemist")
	for i in 2:
		use("load_wood")
		use("load_scrap")
	work(5)
	check(bench.input=={"wood":2,"scrap":2} and bench.output.is_empty() and bench.remaining==0,"no chemist without a town trip")
	for i in 2:
		use("in_wood")
		use("in_scrap")
	check(bench.input.is_empty() and g.stock.wood==47 and g.stock.scrap==50,"return unused materials to camp")
	store()
	use("shop_gunpress")
	check(g.stock.cash==80 and p.state.hands==["",""],"no direct purchase of bench-only recipes")
	press(KEY_6)
	press(KEY_6)
	check(g.stock.cash==0 and p.state.hands==["component","component"],"components cost $40 and occupy hands")
	for row in [["chemist",2,2],["gunpress",0,8],["spa",4,1],["bonepress",2,2],["still",3,3]]:
		var kit:String = row[0]
		visit("bench")
		var resources := Vector2i(g.stock.wood,g.stock.scrap)
		use("recipe_"+kit)
		for i in row[1]:
			use("load_wood")
		for i in row[2]:
			use("load_scrap")
		if kit=="chemist":
			use("put_left")
		g.workshops.tick(5)
		check(bench.output.is_empty() and bench.remaining==0,"unattended bench does not make "+kit)
		work(5)
		check(bench.input.is_empty() and bench.output.get(kit,0)==1,"bench box contains "+kit)
		use("out_"+kit)
		var slot:int = p.state.hands.find(kit)
		check(slot>=0,"received "+kit)
		check(resources-Vector2i(g.stock.wood,g.stock.scrap)==Vector2i(row[1],row[2]),"materials for "+kit)
		check(p.state.hands.count("component")==1,"spare component protected")
		use("left" if slot==0 else "right")
		check(kit in p.state.hands,"occupied room preserves "+kit)
		cells[kit] = BENCH+Vector3i.RIGHT*cells.size()
		g.terrain.dig(cells[kit],false)
		g.terrain.brace(cells[kit])
		visit(kit)
		use("left" if slot==0 else "right")
		check(g.workshops.current(p).get("kind","")==kit and kit not in p.state.hands,"assembly of "+kit)
	g._process(0.1)
	check(g.machine_views.size()==cells.size(),"all installed stations render")

func work(seconds:float):
	use("work_start")
	g.workshops.tick(seconds)
	use("work_stop")

func finish(kind:String,product:String):
	var job:Dictionary = g.machines[cells[kind]]
	use("work_start")
	g.workshops.tick(1)
	check(job.remaining>0 and job.get("product","")==product,"started "+product)
	g.workshops.tick(job.remaining)
	use("work_stop")
	check(job.output.get(product,0)==1,"output waits in "+kind)
	g.ui.update(0,p)
	use("out_"+product)
	check(product in p.state.hands and job.output.is_empty(),"collect "+product)

func drinks():
	var table := {"nuts":"nutjuice","potatoes":"moonshine","wheat":"beer","fruit":"wine","sugar":"rum"}
	for ingredient in table:
		var product:String = table[ingredient]
		visit("still")
		p.state.hands = ["fruit",ingredient]
		var job:Dictionary = g.workshops.current(p)
		use("put_right")
		check(p.state.hands==["fruit",""] and job.input.get(ingredient,0)==1,"load the intended hand")
		use("recipe_"+ingredient)
		g.workshops.tick(30)
		check(job.remaining==0 and job.output.is_empty(),"choosing "+product+" does not run the still")
		work(11)
		check(job.remaining==14 and job.input.is_empty(),"only working time counts")
		g.workshops.tick(30)
		check(job.remaining==14 and job.output.is_empty(),"releasing the control pauses "+product)
		work(13)
		check(job.remaining==1 and job.output.is_empty(),"no early collection")
		p.state.hands[1] = "wheat"
		work(1)
		use("out_"+product)
		check(job.output.get(product,0)==1 and p.state.hands==["fruit","wheat"],"full hands leave output intact")
		p.state.hands[1] = ""
		use("out_"+product)
		check(p.state.hands==["fruit",product] and job.output.is_empty(),"collected "+product)
		p.state.drunk = 0.0
		use("right")
		check(p.state.hands[1]=="" and p.state.drunk==maxi(0,g.workshops.DRINKS[product]),"drank "+product)
	check(p.state.drunk==45,"one rum causes maximum wobble")
	p.state.drunk = 0
	for item in ["sugar","gun","nutjuice","moonshine","beer","wine","rum"]:
		store()
		p.state.hands = [item,"spoon"]
		var cash:int = g.stock.cash
		use("left")
		check(g.stock.cash-cash==g.economy.PRICES[item] and p.state.hands==["","spoon"] and p.state.drunk==0,"trade takes priority over use for "+item)
	check(g.economy.PRICES.gun>g.economy.PRICES.ammo and g.economy.PRICES.rum>g.economy.PRICES.sugar,"premium sales")

func production():
	visit("bonepress")
	p.state.hands = ["ammo","rations"]
	use("put_left")
	check(g.workshops.current(p).input.is_empty() and p.state.hands[0]=="ammo","ammo is not food")
	use("right")
	check(g.workshops.current(p).input=={"rations":1} and p.state.hands[1]=="","hand click deposits the food")
	use("recipe_rations")
	finish("bonepress","bone")
	visit("chemist")
	p.state.hands[0] = "nutjuice"
	use("put_left")
	check(p.state.hands==["nutjuice","bone"] and g.workshops.current(p).input.is_empty(),"soft drinks cannot make clocks")
	p.state.hands[0] = "wine"
	use("left")
	use("put_right")
	use("recipe_wine")
	check(p.state.hands==["",""] and p.state.drunk==0,"chemist loads both items without drinking")
	finish("chemist","charge")
	var lab:Dictionary = g.workshops.current(p)
	use("recipe_demolition")
	var scrap:int = g.stock.scrap
	use("left")
	use("load_scrap")
	work(1)
	check(lab.input=={"charge":1,"scrap":1} and lab.remaining==0,"load the clock instead of throwing it, then wait for enough scrap")
	use("load_scrap")
	finish("chemist","demolition")
	check(lab.input.is_empty() and g.stock.scrap==scrap-2 and g.inventory.risk("demolition")>g.inventory.risk("charge"),"heavier bomb takes a clock and two scrap and attracts more attention")
	g.inventory.give(p,"charge")
	visit("gunpress")
	var hud = g.ui.economy_ui.slots
	check(hud[0].title.text=="Demo bomb" and hud[1].title.text=="Alarm clock" and hud[1].detail.text.begins_with("Throw"),"two distinct bomb types on the HUD")
	use("left")
	check(p.state.hands==["demolition","charge"] and g.clock.get("antics",[]).is_empty(),"clicking off target cannot throw the demo bomb")
	g.inventory.take(p,1)
	g.stock.scrap = 3
	use("recipe_gun")
	for i in 4:
		use("load_scrap")
	work(1)
	var job:Dictionary = g.workshops.current(p)
	check(g.stock.scrap==0 and job.input.get("scrap",0)==3 and job.remaining==0,"partial batch stays in the box")
	g.stock.scrap = 5
	use("load_scrap")
	finish("gunpress","gun")
	check(g.stock.scrap==4 and job.input.is_empty(),"four scrap once per gun")
	check(p.state.hands==["demolition","gun"],"collect both manufactured items")
	visit("spa")
	p.state.heat = 70.0
	p.state.drunk = 45.0
	g.add_pow(2,"Friend")
	var friend = g.players[2]
	friend.warp(p.position)
	friend.state.drunk = 35.0
	friend.state.heat = 50.0
	friend.state.wanted = true
	use("use")
	g.workshops.tick(3)
	check(p.state.drunk==30 and p.state.heat==58 and friend.state.drunk==20,"hot soak benefits room occupants")
	check(friend.state.heat==50 and friend.state.wanted,"spa does not pardon")
	friend.warp(STORE)
	g.workshops.tick(30)
	check(p.state.drunk==0 and p.state.heat==30 and friend.state.drunk==20,"effect ends on exit or timer")

func capacity_and_handoff():
	# A brick press needs two free spaces. Never debit for a partial batch.
	var cell := BENCH+Vector3i.DOWN
	g.terrain.dig(cell,false)
	g.terrain.brace(cell)
	g.machines[cell] = {"kind":"press","remaining":0.0}
	p.warp(Vector3(cell)*3)
	var press_job:Dictionary = g.workshops.current(p)
	var cap:int = g.workshops.OUTPUT_SIZE
	press_job.output.goods = cap-1
	p.state.dirt = 2
	use("load_dirt")
	use("load_dirt")
	use("work_start")
	check(press_job.remaining==0 and press_job.input.dirt==2,"wait until whole brick batch will fit")
	use("out_goods")
	g.add_pow(3,"Digger")
	g.players[3].warp(p.position)
	use("work_start",3)
	g.workshops.tick(2)
	g.remove_pow(3)
	g.workshops.tick(15)
	check(press_job.remaining==10 and press_job.worker=="" and press_job.input.dirt==1,"disconnect releases the batch")
	use("work_start")
	g.workshops.tick(10)
	check(press_job.output.goods==cap and press_job.input.dirt==1,"new worker finishes without a second charge")
	use("work_start")
	check(press_job.remaining==0 and press_job.input.dirt==1,"full box stops a second job")
	use("in_dirt")
	check(p.state.dirt==1 and press_job.input.is_empty(),"return unused soil to the operator")

func persist():
	visit("still")
	p.state.hands = ["sugar","fruit"]
	use("put_left")
	use("put_right")
	use("recipe_sugar")
	use("work_start")
	g.players[2].warp(p.position)
	use("recipe_fruit",2)
	use("work_start",2)
	use("work_stop",2)
	check(g.workshops.current(p).worker==p.state.name,"a teammate cannot take over or cancel an active batch")
	g.workshops.tick(10)
	visit("bench")
	g.workshops.tick(30)
	check(g.machines[cells.still].remaining==15,"walking away pauses manual work")
	visit("still")
	use("work_start")
	# A prior-version lab can have a paid clock batch still on the line.
	var lab:Dictionary = g.machines[cells.chemist]
	lab.recipe = "wine"
	lab.product = "charge"
	lab.amount = 1
	lab.remaining = 3.0
	lab.output = {"charge":1,"demolition":1}
	g.save_game()
	g.machines.clear()
	check(g.load_game(),"resume batch from disk")
	lab = g.machines[cells.chemist]
	check(g.workshops.selected(lab).product=="charge" and lab.product=="charge" and lab.remaining==3.0,"old lab jobs remain alarm clocks")
	check(lab.output=={"charge":1,"demolition":1},"clock and bomb stacks persist separately")
	var still:Dictionary = g.workshops.current(p)
	g.workshops.tick(1)
	check(still.remaining==15 and still.product=="rum" and still.recipe=="sugar","timed recipe survived")
	check(not still.running and still.worker=="","loading a save does not restore a worker")
	check(still.input=={"fruit":1},"only the selected input was consumed")
	work(15)
	g.save_game()
	g.machines.clear()
	check(g.load_game() and g.workshops.current(p).output=={"rum":1},"finished box survived")
	g.players[2].warp(p.position)
	use("out_rum",2)
	use("out_rum",1)
	check("rum" in g.players[2].state.hands and "rum" not in p.state.hands,"only one teammate can collect")
	g.machines[cells.still] = {"kind":"still","remaining":0.0,"ready":"beer"}
	g.workshops.normalize(g.machines[cells.still])
	g.workshops.normalize(g.machines[cells.still])
	check(g.workshops.current(p).output=={"beer":1},"older tray migrates once")
	g.machines[cells.still] = {"kind":"still","remaining":2.0}
	g.workshops.normalize(g.machines[cells.still])
	work(2)
	check(g.workshops.current(p).output=={"bottle":1},"old running still pays out one final bottle")
	g._destroy({cells.still:true},true)
	check(not g.machines.has(cells.still),"raid removes waiting product with station")

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://workshops-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	g.set_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 500
	await physics_frame
	await physics_frame
	g.terrain.dig(BENCH,false)
	g.terrain.brace(BENCH)
	field_book()
	construct()
	drinks()
	production()
	capacity_and_handoff()
	persist()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d workshop checks, %d failures" % [checks,failures])
	await create_timer(1.1).timeout
	g.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
