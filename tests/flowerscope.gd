extends SceneTree
## The camera visits the surface, the prisoner's body and belongings do not.
const ROOM := Vector3i(0,-1,-2)
const FLOOR := Vector3(0,-2.98,-6)
var g
var p
var friend
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func press(id:int,key:String):
	g.players[id].state.busy = 0.0
	g.act(id,key)

func place():
	p.state.hands = ["spoon","periscope"]
	press(1,"right")
	check(p.state.hands[1]=="periscope","no surface deployment")
	p.warp(FLOOR+Vector3.DOWN*3)
	press(1,"right")
	check(p.state.hands[1]=="periscope","a deep cell cannot sight the surface")
	p.warp(Vector3(0,-2.98,-3))
	press(1,"right")
	check(p.state.hands[1]=="periscope","no periscope alongside a shaft")
	p.warp(FLOOR)
	g.intel.data.antenna = ROOM
	press(1,"right")
	check(p.state.hands[1]=="periscope","a radio mast blocks installation")
	g.intel.data.antenna = Vector3i.ZERO
	check(g.room_free(p,ROOM) and g.can_open(ROOM),"fixture starts with clear ground")
	press(1,"right")
	check(g.scope.installed(ROOM) and p.state.hands==["spoon",""],"only the installed item is consumed")
	check(not g.room_free(p,ROOM) and not g.can_open(ROOM),"shafts and machines cannot overlap the eyepiece")
	p.tilt = 1.2
	press(1,"left")
	check(p.state.excavation.is_empty(),"digging up into the pot is blocked")

func look():
	press(1,"use")
	check(p.state.has("trick"),"F below engages the lens")
	p.yaw = 0.43
	p.tilt = 0.11
	p.axis = Vector2.UP
	g.yaw = p.yaw
	g.tilt = p.tilt
	g._tick_pow(p,0.1)
	g.scope.tick(0.1)
	g._process(0.1)
	check(p.position==FLOOR and g.cam.position.y>1 and not g.hands.visible,"camera alone goes to the surface")
	check(g.scope._mask.visible and is_equal_approx(g.cam.rotation.y,0.43),"mask and mouse look")
	press(1,"drop_left")
	press(1,"left")
	check(p.state.hands[0]=="spoon" and p.state.excavation.is_empty(),"surface camera cannot use items or drop them")
	friend.warp(FLOOR+Vector3.RIGHT)
	press(2,"use")
	check(not friend.state.has("trick"),"two operators cannot share one eyepiece")
	friend.sneak = true
	press(2,"use")
	check(g.scope.installed(ROOM),"cannot remove an occupied periscope")
	friend.sneak = false

func water():
	friend.warp(g.center(ROOM)+Vector3(0,.02,4))
	press(2,"use")
	check(not g.clock.scopes[ROOM].has("pour"),"cannot water from too far")
	friend.warp(g.center(ROOM)+Vector3(0,.02,1.4))
	friend.yaw = PI
	press(2,"use")
	check(not g.clock.scopes[ROOM].has("pour"),"must face the blossom")
	friend.yaw = 0
	friend.tilt = -.32
	check(g.scope.hint(friend).contains("Water"),"surface watering prompt")
	var poured:float = g.clock.elapsed
	press(2,"use")
	g.clock.elapsed += .52
	g.scope.render(.1)
	check(g.scope._models[ROOM].can.visible,"surface can pours water")
	check(g.scope._mask.material.get_shader_parameter("fog")>.95,"operator sees the splash")
	var copy:Dictionary = bytes_to_var(var_to_bytes(g.snapshot()))
	check(copy.clock.scopes[ROOM].yaw==p.yaw and copy.clock.scopes[ROOM].has("pour") and copy.players[1][4].trick.cell==ROOM,"shared view, watering, and occupancy")
	press(2,"use")
	check(g.clock.scopes[ROOM].pour==poured,"cooldown prevents continuous pouring")
	g.clock.elapsed += g.scope.WATER_SECONDS
	g.scope.render(.1)
	check(g.scope._mask.material.get_shader_parameter("fog")==0.0,"lens dries")
	press(1,"use")
	g._process(.1)
	check(not p.state.has("trick") and g.cam.position.y<0 and g.hands.visible and not g.scope._mask.visible,"withdrawal restores the tunnel view")

func cleanup():
	p.sneak = true
	g.inventory.give(p,"bone")
	press(1,"use")
	check(g.scope.installed(ROOM) and p.state.hands==["spoon","bone"],"no loss if both hands are full")
	g.inventory.take(p,1)
	press(1,"use")
	check(not g.scope.installed(ROOM) and p.state.hands[1]=="periscope","Ctrl+F packs up the fixture")
	p.sneak = false
	press(1,"right")
	press(1,"use")
	var label:String = p.state.name
	g.save_game()
	g.remove_pow(1)
	check(g.scope._viewer(ROOM)==null,"disconnect frees the seat")
	check(g.load_game(),"load save with occupied scope")
	g.add_pow(1,label)
	p = g.players[1]
	g.me = p
	check(g.scope.installed(ROOM) and not p.state.has("trick") and not g.clock.scopes[ROOM].has("pour"),"only the fixture survives reload")
	press(1,"use")
	g.cave_in(ROOM)
	g.scope.render(.1)
	check(not p.state.has("trick") and not g.scope.installed(ROOM) and not g.scope._models.has(ROOM),"cave-in removes flower, eyepiece and viewing state")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.save_path = "user://flowerscope-%d.save"%OS.get_process_id()
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.add_pow(2,"Gardener")
	p = g.me
	friend = g.players[2]
	g.terrain.dig(ROOM,false)
	g.terrain.brace(ROOM)
	g.terrain.dig(ROOM+Vector3i.BACK,true)
	g.terrain.dig(ROOM+Vector3i.DOWN,false)
	await physics_frame
	await physics_frame
	place()
	look()
	water()
	cleanup()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.queue_free()
	await create_timer(.3).timeout
	print("%d flowerpot checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
