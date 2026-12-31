extends SceneTree
## Scripted traffic, theft and driving against real camp geometry.
var game
var v
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,message:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func approach(c:Dictionary):
	game.me.warp(c.pos+Vector3(-1.55,0.02,0))
	game.me.yaw = -PI/2
	game.me.tilt = -0.33
	game.me.state.busy = 0.0

func drive(axis:Vector2,count:int):
	for i in count:
		game.set_move(1,axis,0,-0.2,true,false)
		v.tick(1.0/60)

func run():
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.save_path = "user://vehicles-%d.save"%OS.get_process_id()
	game.ui.resume.button_pressed = false
	game.start("solo")
	v = game.vehicles
	await physics_frame
	await physics_frame
	var id:int = v.spawn("jeep",Vector3(0,0,-29),PI)
	var c:Dictionary = v.get_car(id)
	var route := [Vector3(0,0,-20),Vector3(0,0,-10)]
	check(v.autopilot(id,route,"general"),"general takes wheel")
	v.tick(1.25)
	game._process(0.05)
	check(c.pos==Vector3(0,0,-19) and c.route.size()==1 and route.size()==2,"NPC spends exactly 8m/s including corners")
	check(game.world.gate_open and c.driver=="general","gate opens for general")
	check(v._views[id]._driver.is_general,"general seated")
	approach(c)
	check(not v.action(1,game.me,"use"),"cannot steal moving vehicle")
	v.tick(1.2)
	check(c.driver=="" and c.route.is_empty() and not game.world.gate_open,"general parks and gets out")
	approach(c)
	game.act(1,"use")
	check(c.stolen and c.pilot==1 and game.me.state.trick.kind=="vehicle","F steals jeep")
	game._process(0.05)
	check(not game.hands.visible and v._views[id]._driver!=null,"chase camera and player at wheel")
	v.despawn(id)
	check(not v.get_car(id).is_empty() and not v.autopilot(id,route,"general"),"return trips never remove or reclaim a stolen jeep")
	drive(Vector2.DOWN,200)
	check(c.pos.z< -22 and c.speed<0,"reverse through gate")
	drive(Vector2.RIGHT,12)
	check(absf(c.steer)>0.1 and absf(c.yaw-PI)>0.1,"steer while reversing")
	game.act(1,"use")
	check(not game.me.state.has("trick") and c.pilot==0 and c.speed==0 and game.me.position.distance_to(c.pos)>1.1,"park and exit clear")
	var replacement:int = v.replace("jeep")
	check(replacement!=0 and v.get_car(replacement).pos==Vector3(7,0,-23),"first motor pool bay clear")
	var backup:int = v.replace("jeep")
	check(backup!=0 and v.get_car(backup).pos!=v.get_car(replacement).pos,"occupied bay skipped")
	v.despawn(replacement)
	v.despawn(backup)
	var bike:int = v.spawn("bike",Vector3(0,0,-48),PI)
	var b:Dictionary = v.get_car(bike)
	v.autopilot(bike,[Vector3(0,0,-42)],"courier",true)
	v.cargo(bike,true)
	v.tick(1.0)
	game._process(0.05)
	check(b.driver=="courier" and b.speed==0 and b.route.is_empty() and v._views[bike]._bags.visible,"courier pauses with satchels")
	approach(b)
	check(not v.action(1,game.me,"use"),"seated courier prevents theft")
	v.park(bike)
	game.act(1,"use")
	drive(Vector2.UP,80)
	check(b.speed>10 and b.pilot==1,"motorbike reaches road speed")
	var snap:Dictionary = bytes_to_var(var_to_bytes(game.snapshot()))
	check(snap.clock.vehicles[bike].pilot==1 and snap.clock.vehicles[id].stolen,"snapshot carries vehicle and driver")
	var exit:Vector3 = game.me.state.trick.exit
	game.save_game()
	game.remove_pow(1)
	check(b.pilot==0 and b.speed==0,"disconnect parks the bike")
	check(game.load_game(),"reload fleet")
	game.add_pow(1,game.link.nickname)
	game.me = game.players[1]
	b = v.get_car(bike)
	check(b.pilot==0 and b.speed==0 and game.me.position==exit and b.stolen and v.get_car(id).stolen,"saved stolen vehicles remain, former driver dismounts")
	approach(b)
	game.act(1,"use")
	v.destroy(bike)
	check(v.get_car(bike).is_empty() and not game.me.state.has("trick"),"destroyed bike no longer holds driver")
	var barrier:int = v.spawn("jeep",Vector3(-4.15,0,-9),0)
	var car:Dictionary = v.get_car(barrier)
	approach(car)
	v.action(1,game.me,"use")
	drive(Vector2.UP,150)
	check(car.pilot==1 and car.pos.z> -18 and car.speed==0,"solid fence stops vehicles outside the gate")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	print("%d vehicle checks, %d failures"%[checks,failures])
	game.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
