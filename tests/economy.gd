extends SceneTree
## Host interactions from real sight lines, equipment progression and persistence.
const STAND := {"rations":Vector3(-14,0.02,-9),"ammo":Vector3(3.4,0.02,15.8),
	"scrap":Vector3(-15.9,0.02,2),"shop":Vector3(-9,0.02,-32)}
const BENCH := Vector3i(0,-1,0)
var g
var p
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok,description):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func act(key):
	p.state.busy = 0.0
	g.act(1,key)

func face(item:String,origin:=Vector3.ZERO):
	p.warp(STAND[item] if origin==Vector3.ZERO else origin)
	var d:Vector3 = g.world.props[item].pos-p.position-Vector3.UP*1.48
	p.yaw = atan2(-d.x,-d.z)
	p.tilt = asin(d.normalized().y)
	check(g.focus(p)==item,"reachable "+item)

func restore_player():
	var label:String = p.state.name
	g.remove_pow(1)
	g.resume_state.clear()
	check(g.load_game(),"reload save from disk")
	g.add_pow(1,label)
	g.me = g.players[1]
	p = g.me

func sources():
	var guard = g.patrol.guards[0]
	face("rations")
	guard.pos = p.position+Vector3.RIGHT
	guard.bribe = 0
	act("use")
	check(p.state.wanted and guard.chase=="startle","witness starts a chase")
	check(p.state.hands[1]=="" and g.stock.loot_at.rations==0,"blocked theft leaves supply intact")
	guard.bribe = 500
	g.patrol._end_chase(guard)
	p.state.wanted = false
	act("use")
	check(p.state.hands[1]=="rations" and g.stock.cash==0,"carrying food earns nothing yet")
	face("ammo")
	act("use")
	check(p.state.hands[1]=="rations" and g.stock.loot_at.ammo==0,"spoon and food occupy both hands")
	face("shop")
	act("right")
	check(p.state.hands[1]=="" and g.stock.cash==10 and g.stock.sales==10,"RMB sells food")
	face("ammo",Vector3(3.4,0.02,14.55))
	act("use")
	check(p.state.hands[1]=="","cannot grab ammo from the doorway")
	face("ammo")
	act("use")
	check(p.state.hands[1]=="ammo","inside bunker can take ammo")
	face("shop")
	act("right")
	check(p.state.hands[1]=="" and g.stock.cash==30 and g.stock.sales==30,"RMB sells ammunition")
	face("scrap")
	act("use")
	act("use")
	check(g.stock.scrap==3 and p.state.hands[1]=="","one salvage per refill, straight to shared stock")
	face("rations")
	g._schedule(44.9)
	act("use")
	check(p.state.hands[1]=="","restock deadline enforced")
	g._schedule(0.1)
	act("use")
	check(p.state.hands[1]=="rations","fresh stock at deadline")
	act("surrender")
	check(p.state.hands[1]=="" and p.state.capture>0,"capture seizes cargo")
	g._tick_pow(p,g.CAPTURE_SECONDS)
	g._tick_pow(p,1.1)

func stage(item:String):
	var cost = g.economy.GOODS[item]
	var job:Dictionary = g.machines[BENCH]
	act("recipe_"+item)
	for i in cost.wood:
		act("load_wood")
	for i in cost.scrap:
		act("load_scrap")
	check(job.input.get("wood",0)==cost.wood and job.input.get("scrap",0)==cost.scrap,"staged materials for "+item)

func produce(item:String):
	stage(item)
	var job:Dictionary = g.machines[BENCH]
	act("work_start")
	g.workshops.tick(5.0)
	act("work_stop")
	check(job.input.is_empty() and job.output.get(item,0)==1,"produced "+item)

func progression():
	g.stock.cash = 100
	g.stock.wood = 20
	g.stock.scrap = 20
	act("shop_press")
	act("recipe_press")
	act("load_wood")
	act("work_start")
	check(p.state.hands[1]=="" and g.stock.cash==100 and g.stock.wood==20,"cannot order remotely")
	face("shop")
	act("shop_pick")
	check(g.stock.start_tool=="spoon" and g.stock.cash==100,"store requires shovel before pick")
	g.terrain.dig(BENCH,false)
	p.warp(Vector3(BENCH)*3)
	act("bench")
	check(g.machines.is_empty() and g.stock.wood==20,"unbraced room rejected")
	g.terrain.brace(BENCH)
	act("bench")
	check(g.economy.at_bench(p) and g.stock.wood==17,"build workbench from three planks")
	stage("pick")
	act("work_start")
	g.workshops.tick(5)
	var bench:Dictionary = g.machines[BENCH]
	check(bench.remaining==0 and bench.output.is_empty() and not g.stock.pick_ready,"crafting requires shovel before pick")
	for i in g.economy.GOODS.pick.wood:
		act("in_wood")
	for i in g.economy.GOODS.pick.scrap:
		act("in_scrap")
	act("bench_shovel")
	check(p.state.hands==["spoon",""] and g.stock.scrap==20,"obsolete shortcut cannot bypass the bench")
	produce("shovel")
	act("out_shovel")
	check(p.state.hands==["spoon","shovel"] and g.stock.pick_ready,"shovel is a separate physical tool")
	produce("pick")
	act("out_pick")
	check(p.state.hands==["spoon","shovel"] and g.machines[BENCH].output.get("pick",0)==1,"full hands leave pick in box")
	act("drop_left")
	act("out_pick")
	check(p.state.hands==["pick","shovel"] and g.stock.scrap==14 and g.stock.wood==14,"both tools stay equipped")
	act("drop_right")
	check(p.state.hands==["pick",""] and g.inventory.drops.size()==2,"two physical tools on floor")
	for station in ["shop","bench"]:
		for item in ["press","still","mill"]:
			if station=="shop":
				face("shop")
			else:
				p.warp(Vector3(BENCH)*3)
			var cost = g.economy.GOODS[item]
			var before = g.stock.duplicate()
			if station=="bench":
				produce(item)
				act("out_"+item)
				act("out_"+item)
			else:
				act("shop_"+item)
				act("shop_"+item)
			check(p.state.hands[1]==item,"receive kit "+item)
			check(before.cash-g.stock.cash==(cost.cash if station=="shop" else 0),"charge cash once at store")
			check(before.wood-g.stock.wood==(cost.wood if station=="bench" else 0),"charge wood once at bench")
			check(before.scrap-g.stock.scrap==(cost.scrap if station=="bench" else 0),"charge scrap once at bench")
			if station=="shop" and item=="press":
				g.save_game()
				restore_player()
				check(p.state.hands[1]==item and g.stock.loot_at.rations>g.clock.elapsed,"reload kit and cooldown")
			act("right")
			check(p.state.hands[1]==item,"assembly at counter or occupied bench rejected")
			var room := Vector3i(g.machines.size(),-1,0)
			g.terrain.dig(room,false)
			g.terrain.brace(room)
			p.warp(Vector3(room)*3)
			act("mill" if item=="press" else "press")
			check(p.state.hands[1]==item and not g.machines.has(room),"wrong kit rejected")
			act("right")
			check(p.state.hands[1]=="" and g.machines.get(room,{}).get("kind")==item,"assemble "+item)
			if station=="bench" and item=="mill":
				toys()

func toys():
	var mill:Dictionary = g.workshops.current(p)
	act("recipe_toys")
	act("load_wood")
	act("load_wood")
	act("work_start")
	g.workshops.tick(20)
	act("work_stop")
	g.workshops.tick(20)
	check(mill.input=={"wood":1} and mill.output=={"toys":1} and g.stock.toys==0,"one manual batch leaves the next plank untouched")
	act("out_toys")
	act("out_toys")
	check(mill.output.is_empty() and g.stock.toys==1,"collect the toy for export only once")

func migrate():
	g.save_game()
	var old = FileAccess.open(g.save_path,FileAccess.READ).get_var(false)
	old.stock = {"cash":13,"shovel":true}
	old.players[p.state.name].s = {"name":p.state.name,"dig":0.2}
	var file = FileAccess.open(g.save_path,FileAccess.WRITE)
	file.store_var(old)
	file.close()
	restore_player()
	check(g.stock.start_tool=="shovel" and p.state.hands==["shovel",""] and g.stock.cash==13,"legacy shovel retained")
	check(g.stock.scrap==0 and g.stock.loot_at.ammo==0 and p.state.hands[1]=="" and not p.state.has("dig"),"legacy defaults")

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://economy-%d.save" % OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo",{"klink_seconds":1})
	g.set_physics_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 500
	await physics_frame
	await physics_frame
	sources()
	progression()
	migrate()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d economy checks, %d failures" % [checks,failures])
	g.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
