extends SceneTree
## Verify physical controls, the chalk circle, bystander sight and saved equipment.
var g
var p
var pal
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func key(code:Key,pressed:=true):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	p.state.busy = 0.0
	g._input(event)

func hand():
	p.state.busy = 0.0
	g.act(1,"right")

func yard():
	p.warp(Vector3(0,0.02,1.8))
	g.yaw = 0
	g.tilt = -0.22
	p.yaw = g.yaw
	p.tilt = g.tilt

func rack():
	p.warp(Vector3(-4,0.02,-10.4))
	g.yaw = 0
	g.tilt = -0.2
	p.yaw = g.yaw
	p.tilt = g.tilt
	check(g.focus(p)=="rack_-1","aim at a real rack")
	g.ui.update(0,p)
	check("Steal guard uniform" in g.ui.prompt.text,"rack offers the suit alongside wood")
	key(KEY_L)
	g._process(.02)
	check(p.state.hands[1]=="uniform" and not g.world._loot["rack_-1"].visible,"stock changes on screen")
	hand()
	g._process(.02)
	check(p.state.get("uniform",false) and g.hands.uniform and p.state.hands[1]=="","equip from right hand")
	key(KEY_L)
	check(p.state.hands[1]=="","one uniform per wash")
	g.inventory.give(p,"mustache")
	hand()
	g.save_game()
	check(g.load_game(),"save while dressed")
	check(g.resume_state[p.state.name].s.get("mustache",false) and g.resume_state[p.state.name].s.uniform,"save contains both layers")
	g._process(.02)
	check(g.ui.disguise_label.visible and "MUSTACHE" in g.ui.disguise_label.text,"wearer knows both layers are on")
	key(KEY_P)
	check(p.state.hands[1]=="mustache" and p.state.uniform and not p.state.has("mustache"),"remove the whiskers first")
	key(KEY_P)
	check(p.state.uniform,"full hands cannot lose clothing")

func scrutiny():
	var otto = g.patrol.guards[0]
	otto.pos = Vector3(0,0,0)
	otto.bribe = 0
	p.warp(Vector3(0,0,-6))
	g.patrol._observe(otto,p)
	check(otto.alert==0 and not p.state.seen,"ordinary patrol ignores distant uniform")
	p.warp(Vector3(0,0,-4))
	g.patrol._observe(otto,p)
	check(g.patrol.level(otto)==g.patrol.Level.CONCERNED,"nearer guard wants a look")
	g.patrol.dismiss(otto)
	hand()
	g.patrol._observe(otto,p)
	check(otto.alert==0,"mustache passes the very same witness")
	p.warp(Vector3(0,0,-2))
	g.patrol._observe(otto,p)
	check(otto.alert>0,"even a fine mustache fails at close range")
	check(not g.Wardrobe.blends(g.patrol,g.patrol.guards[2],p),"dog relies on scent")
	g.patrol.dismiss(otto)
	otto.bribe = 300
	key(KEY_P)
	g.inventory.take(p,1)
	key(KEY_P)
	check(not p.state.has("uniform") and p.state.hands[1]=="uniform","return jacket to a free hand")

func understudy():
	p.state.hands = ["spoon","dummy"]
	p.warp(Vector3(-9,0,0))
	hand()
	check(p.state.hands[1]=="dummy","reject placements outside the yard")
	yard()
	hand()
	check(p.state.hands[1]=="" and g.clock.dummies.size()==1,"set out a straw prisoner")
	g.roll_call()
	g._schedule(.05)
	key(KEY_F)
	check(p.state.get("trick",{}).get("kind")=="dummy","F catches the string")
	g._schedule(.35)
	key(KEY_F,false)
	check(not pal.state.present,"short pull does not count")
	key(KEY_F)
	g._schedule(2.1)
	g.dummies.tick(.01)
	g._process(.02)
	var doll:Dictionary = g.clock.dummies[1]
	check(doll.has("broken") and not pal.state.present and not p.state.has("trick"),"overpull snaps the arm and leaves a prisoner missing")
	key(KEY_F,false)
	g.stock.scrap = 1
	key(KEY_F)
	check(not doll.has("broken") and g.stock.scrap==0,"repair uses one scrap")
	key(KEY_F)
	g._schedule(1.0)
	g._process(.02)
	check("RELEASE" in g.ui.prompt.text,"prompt reflects the timed release window")
	key(KEY_F,false)
	check(pal.state.present and doll.answered==pal.state.name,"one dummy answers for one missing ally")
	g._schedule(.02)
	check(g.clock.phase=="FREE","the search is averted")
	g.roll_call()
	g._schedule(.02)
	key(KEY_F)
	g.save_game()
	check(g.load_game() and not g.clock.dummies[1].has("operator"),"a save keeps the dummy without a phantom operator")
	g.dummies.leave(p)
	g.clock.phase = "SEARCH"
	key(KEY_F)
	check(not pal.state.present and p.state.hands[1]=="dummy","the search cannot be undone with a string")
	g.clock.phase = "FREE"
	p.state.uniform = true
	p.state.mustache = true
	g.punish(p,"Busted")
	check(not p.state.has("uniform") and not p.state.has("mustache"),"capture confiscates both disguises")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.resume.button_pressed = false
	g.save_path = "user://understudy-%d.save"%OS.get_process_id()
	g.start("solo")
	p = g.me
	g.add_pow(2,"Pockets")
	pal = g.players[2]
	for guard in g.patrol.guards:
		guard.bribe = 300.0
	await physics_frame
	await physics_frame
	for item in ["dummy","greatcoat","mustache","periscope"]:
		check(g.workshops.recipes.bench.has(item),"bench offers "+item)
	rack()
	scrutiny()
	understudy()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(.25).timeout
	g.queue_free()
	await create_timer(.15).timeout
	print("%d costume and roll-call checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
