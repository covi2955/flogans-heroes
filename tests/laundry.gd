extends SceneTree
## Run the real host actions, yard collision shapes and replicated item drops.
var game
var p
var rider
var checks := 0
var failures := 0
var c:Dictionary
const DT := 1.0/60

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func aim(pawn,offset:Vector3):
	pawn.warp(c.pos+offset+Vector3.UP*0.03)
	pawn.yaw = atan2(offset.x,offset.z)
	pawn.tilt = -0.31
	pawn.state.busy = 0.0

func use(id:int,key:String):
	game.players[id].state.busy = 0.0
	game.act(id,key)

func drive(steps:int,sprint:bool,lean:=0.0,axis:=Vector2.UP):
	for step in steps:
		game.set_move(1,axis,-PI/2,0.0,sprint,false)
		game.set_move(2,Vector2(lean,0),PI,0.0,false,false)
		game.carts.tick(DT)

func cargo():
	p.warp(Vector3.ZERO)
	use(1,"ride")
	check(not p.state.has("trick"),"cannot board remotely")
	aim(p,Vector3.LEFT*1.41)
	check(game.carts.hint(p).contains("Laundry"),"parked cart controls")
	p.state.hands = ["file","pick"]
	use(1,"use")
	check(not c.pusher,"need a free hand")
	use(1,"right")
	use(1,"left")
	check(c.items==["pick","file"] and p.state.hands==["",""],"both hands can stow items")
	p.state.hands[0] = "dossier"
	use(1,"right")
	check(c.items.size()==2 and p.state.hands[1]=="","cannot duplicate packets")
	p.state.hands[0] = ""
	use(1,"right")
	use(1,"left")
	check(c.items.is_empty() and p.state.hands==["pick","file"],"take items into either hand")
	for item in ["pick","file","rations","rum","bone","ammo","fruit"]:
		p.state.hands = [item,""]
		use(1,"left")
	check(c.items.size()==6 and p.state.hands[0]=="fruit","capacity never consumes refused item")
	aim(rider,Vector3.FORWARD*1.4)
	rider.state.hands = ["charge","shovel"]
	rider.state.wanted = true
	use(2,"ride")
	check(not c.rider,"active pursuit prevents hiding")
	rider.state.wanted = false
	use(2,"ride")
	check(c.rider==2 and game.carts.concealed(rider,game.patrol.guards[0]),"rider hidden")
	for guard in game.patrol.guards:
		game.patrol._observe(guard,rider)
	check(not rider.state.seen and not rider.state.wanted,"patrol and dogs overlook the passenger and held contraband")
	game._process(DT)
	check(not rider.model.visible and not rider.tag.visible,"hidden from other players")
	use(1,"ride")
	check(c.rider==2 and not p.state.has("trick"),"single rider per cart")
	use(1,"use")
	check(c.pusher==1,"pusher mounts from rear")
	game.patrol._observe(game.patrol.guards[0],p)
	check(p.state.seen,"the cart does not hide its driver")
	use(2,"drop_left")
	check(rider.state.hands[0]=="charge","rider cannot bypass restrictions")
	game._process(DT)
	var snapshot = bytes_to_var(var_to_bytes(game.snapshot()))
	check(snapshot.clock.carts[0].items.size()==6 and snapshot.players[2][4].trick.role=="rider","cart and seats replicated")

func save_and_exit():
	var exit:Vector3 = rider.state.trick.exit
	game.save_game()
	game.remove_pow(2)
	check(c.rider==0 and not rider.state.has("trick") and rider.position==exit,"disconnect dismounts in a safe spot")
	game.remove_pow(1)
	check(c.pusher==0,"pusher disconnected")
	check(game.load_game(),"resume camp")
	c = game.clock.carts[0]
	game.add_pow(1,game.link.nickname)
	p = game.players[1]
	game.me = p
	game.add_pow(2,"Badger")
	rider = game.players[2]
	check(c.rider==0 and c.pusher==0 and c.speed==0.0 and c.items.size()==6,"cargo persists without occupants or runaway carts")
	check(not rider.state.has("trick") and rider.position==exit and rider.state.hands[1]=="shovel","save restores passenger next to cart")
	aim(rider,Vector3.FORWARD*1.4)
	aim(p,Vector3.LEFT*1.41)
	use(2,"ride")
	use(1,"use")
	drive(12,false,1.0)
	check(c.lean>0 and c.yaw< -PI/2,"rider can lean to steer")
	use(1,"use")
	var previous:Vector3 = c.pos
	drive(6,false)
	check(not c.pusher and c.pos!=previous,"released cart coasts")
	drive(80,false)
	check(is_zero_approx(c.speed),"coasting slows to rest")
	use(2,"use")
	game._process(DT)
	check(not c.rider and rider.model.visible and not game.carts.concealed(rider,{}),"dismount restores visibility")
	check(game.inventory.drops.is_empty() and c.items.size()==6,"normal release preserves cargo")

func crash():
	c.pos = Vector3(-7.5,0,2.6)
	aim(p,Vector3.LEFT*1.41)
	aim(rider,Vector3.FORWARD*1.4)
	use(1,"use")
	use(2,"ride")
	drive(28,false)
	check(c.pos.x> -7.2 and c.speed>3.0,"walk the cart")
	var guard:Dictionary = game.patrol.guards[0]
	guard.pos = Vector3(2,0,6)
	# The solid roll call sign lies directly ahead. Even a large physics step
	# must stop short of it and conserve each of the eight hidden items.
	game.set_move(1,Vector2.UP,-PI/2,0,true,false)
	game.carts.tick(1.5)
	check(c.pos.x<4.5 and c.speed==0 and c.has("burst"),"sprint impacts the sign")
	check(not c.rider and not c.pusher and rider.state.get("trick",{}).get("role")=="toss","crash throws the rider and releases driver")
	check(c.items.is_empty() and rider.state.hands==["",""] and game.inventory.drops.size()==8,"cargo and passenger items spill once")
	check(guard.alert>0,"noise draws nearby patrol")
	game._process(DT)
	drive(16,false)
	game._process(DT)
	check(rider.position.y>0.8 and rider.model.visible,"passenger visibly flies out")
	drive(68,false)
	game._process(DT)
	check(not rider.state.has("trick") and rider.position.y<0.1 and rider.position.distance_to(c.pos)>1,"passenger lands clear")
	for key in game.inventory.drops:
		var item = game.inventory.drops[key]
		check(game.inventory.drop_model(key).position.distance_to(item.pos)<0.01 and game.clear_line(c.pos+Vector3.UP,item.pos+Vector3.UP*0.20),"loose item rests on the accessible side of the obstacle")

func derby():
	var other:Dictionary = game.clock.carts[1]
	other.pos = Vector3(-1,0,3)
	other.items = ["bone"]
	c.pos = Vector3(-8,0,3)
	c.items = ["rum"]
	var count:int = game.inventory.drops.size()
	aim(p,Vector3.LEFT*1.4)
	use(1,"use")
	drive(105,false)
	check(c.speed==0.0 and c.pusher==1 and not c.has("burst"),"slow bumps stop the cart without spilling")
	drive(90,false,0.0,Vector2.DOWN)
	check(c.pos.x< -5.0,"reverse away from a collision")
	drive(90,true)
	check(c.has("burst") and other.has("burst"),"derby collision shakes both carts")
	check(c.items.is_empty() and other.items.is_empty() and game.inventory.drops.size()==count+2,"both loads spill exactly once")

func run():
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.save_path = "user://derby-%d.save"%OS.get_process_id()
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.add_pow(2,"Badger")
	await physics_frame
	await physics_frame
	p = game.me
	rider = game.players[2]
	c = game.clock.carts[0]
	cargo()
	save_and_exit()
	crash()
	derby()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	print("%d laundry checks, %d failures"%[checks,failures])
	await create_timer(1.15).timeout  # Let the crash effects finish before teardown.
	game.queue_free()
	await create_timer(0.25).timeout
	quit(1 if failures else 0)
