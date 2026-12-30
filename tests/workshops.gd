extends SceneTree
## Exercise station shortcuts, physical ingredients and the lifetime of each tray.
const BENCH := Vector3i(0,-1,-3)
const STORE := Vector3(-9,0.02,-32)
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
	var available:int = g.stock.scrap
	use("bench_component")
	press(KEY_9)
	check(p.state.hands==["",""] and g.stock.scrap==available,"no components or chemist without a town trip")
	store()
	use("shop_gunpress")
	check(g.stock.cash==80 and p.state.hands==["",""],"no direct purchase of bench-only recipes")
	press(KEY_6)
	press(KEY_6)
	check(g.stock.cash==0 and p.state.hands==["component","component"],"components cost $40 and occupy hands")
	for row in [["chemist",KEY_9,2,2],["gunpress",KEY_5,0,8],["spa",KEY_6,4,1],["bonepress",KEY_7,2,2],["still",KEY_2,3,3]]:
		var kit:String = row[0]
		visit("bench")
		var resources := Vector2i(g.stock.wood,g.stock.scrap)
		press(row[1])
		var slot:int = p.state.hands.find(kit)
		check(slot>=0,"received "+kit)
		check(resources-Vector2i(g.stock.wood,g.stock.scrap)==Vector2i(row[2],row[3]),"materials for "+kit)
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

func finish(kind:String,product:String):
	var job:Dictionary = g.machines[cells[kind]]
	check(job.remaining>0 and job.get("product","")==product,"started "+product)
	g.workshops.tick(job.remaining)
	check(job.get("ready","")==product,"output waits in "+kind)
	g.ui.update(0,p)
	press(KEY_F)
	check(product in p.state.hands and not job.has("ready"),"collect "+product)

func drinks():
	var table := {"nuts":"nutjuice","potatoes":"moonshine","wheat":"beer","fruit":"wine","sugar":"rum"}
	for ingredient in table:
		var product:String = table[ingredient]
		visit("still")
		p.state.hands = ["fruit",ingredient]
		var job:Dictionary = g.workshops.current(p)
		press(KEY_F)
		check(job.remaining==0 and p.state.hands==["fruit",ingredient],"two inputs need explicit choice")
		use("right")
		use("left")
		check(p.state.hands==["fruit",""],"only selected ingredient spent while busy")
		g.workshops.tick(24)
		check(job.remaining==1 and not job.has("ready"),"no early collection")
		p.state.hands[1] = "wheat"
		g.workshops.tick(1)
		press(KEY_F)
		check(job.ready==product and p.state.hands==["fruit","wheat"],"cannot lose full tray")
		p.state.hands[1] = ""
		press(KEY_F)
		check(p.state.hands==["fruit",product] and not job.has("ready"),"collected "+product)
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
	use("left")
	check(g.workshops.current(p).remaining==0 and p.state.hands[0]=="ammo","ammo is not food")
	use("right")
	finish("bonepress","bone")
	visit("chemist")
	p.state.hands[0] = "nutjuice"
	press(KEY_F)
	check(p.state.hands==["nutjuice","bone"] and g.workshops.current(p).remaining==0,"soft drinks cannot make charges")
	p.state.hands[0] = "wine"
	use("left")
	check(p.state.hands==["",""] and p.state.drunk==0,"chemist uses both items without drinking")
	finish("chemist","charge")
	visit("gunpress")
	g.stock.scrap = 3
	press(KEY_F)
	check(g.stock.scrap==3 and g.workshops.current(p).remaining==0,"insufficient scrap")
	g.stock.scrap = 8
	press(KEY_F)
	press(KEY_F)
	check(g.stock.scrap==4,"four scrap once per gun")
	finish("gunpress","gun")
	check(p.state.hands==["charge","gun"],"collect both manufactured items")
	visit("spa")
	p.state.heat = 70.0
	p.state.drunk = 45.0
	g.add_pow(2,"Friend")
	var friend = g.players[2]
	friend.warp(p.position)
	friend.state.drunk = 35.0
	friend.state.heat = 50.0
	friend.state.wanted = true
	press(KEY_F)
	g.workshops.tick(3)
	check(p.state.drunk==30 and p.state.heat==58 and friend.state.drunk==20,"hot soak benefits room occupants")
	check(friend.state.heat==50 and friend.state.wanted,"spa does not pardon")
	friend.warp(STORE)
	g.workshops.tick(30)
	check(p.state.drunk==0 and p.state.heat==30 and friend.state.drunk==20,"effect ends on exit or timer")

func persist():
	visit("still")
	p.state.hands = ["sugar",""]
	use("left")
	g.workshops.tick(10)
	g.save_game()
	g.machines.clear()
	check(g.load_game(),"resume batch from disk")
	check(g.workshops.current(p).remaining==15 and g.workshops.current(p).product=="rum","timed recipe survived")
	g.workshops.tick(15)
	g.save_game()
	g.machines.clear()
	check(g.load_game() and g.workshops.current(p).ready=="rum","finished tray survived")
	g.players[2].warp(p.position)
	use("use",2)
	use("use",1)
	check("rum" in g.players[2].state.hands and "rum" not in p.state.hands,"only one teammate can collect")
	g.machines[cells.still] = {"kind":"still","remaining":2.0}
	g.workshops.tick(2)
	check(g.workshops.current(p).ready=="bottle","old running still pays out one final bottle")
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
	persist()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d workshop checks, %d failures" % [checks,failures])
	await create_timer(1.1).timeout
	g.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
