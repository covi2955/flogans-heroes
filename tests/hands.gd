extends SceneTree
## Drive the mapped physical inputs, then check state across player and camp lifetimes.
var g
var p
var checks := 0
var failures := 0
const YARD := Vector3(0,0.02,-9)
const ROOM := Vector3i(0,-1,-3)

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func key(code:Key):
	p.state.busy = 0.0
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	g._input(event)

func mouse(button:MouseButton,down:=true):
	p.state.busy = 0.0
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	g._input(event)

func aim(at:Vector3,height:=1.61):
	var delta:Vector3 = at-p.position-Vector3.UP*height
	g.yaw = atan2(-delta.x,-delta.z)
	g.tilt = asin(delta.normalized().y)
	p.yaw = g.yaw
	p.tilt = g.tilt

func controls():
	p.warp(YARD)
	check(p.state.hands==["spoon",""],"one starter spoon")
	check(g.inventory.give(p,"pick") and not g.inventory.give(p,"ammo"),"two hands only")
	key(KEY_T)
	check(p.state.hands==["spoon","pick"],"no tool cycling")
	mouse(MOUSE_BUTTON_RIGHT)
	g.digging.tick(p,0.3)
	mouse(MOUSE_BUTTON_LEFT,false)
	check(p.state.excavation.get("slot")==1,"left release cannot interrupt right hold")
	key(KEY_E)
	g.digging.tick(p,2.0)
	check(p.state.hands==["spoon",""] and p.state.excavation.is_empty() and g.terrain.cells.is_empty(),"E interrupts pick without finishing")
	mouse(MOUSE_BUTTON_LEFT)
	check(p.state.excavation.get("tool")=="spoon","left starts spoon")
	key(KEY_Q)
	check(p.state.hands==["",""] and p.state.excavation.is_empty(),"Q interrupts spoon")
	check(g.inventory.drops.size()==2,"drops are independent")
	var pick:int = g.inventory.drops.keys()[0]
	var spoon:int = g.inventory.drops.keys()[1]
	check(g.inventory.drops[pick].item=="pick" and g.inventory.drops[spoon].item=="spoon","correct item per button")
	aim(g.inventory.drops[spoon].pos+Vector3.UP*0.09)
	mouse(MOUSE_BUTTON_RIGHT)
	check(p.state.hands==["","spoon"] and g.inventory.drops.size()==1,"click empty right to pick up spoon")
	aim(g.inventory.drops[pick].pos+Vector3.UP*0.09)
	key(KEY_F)
	check(p.state.hands==["pick","spoon"] and g.inventory.drops.is_empty(),"F takes remaining item in only free hand")

func pass_to_friend():
	g.yaw = 0
	key(KEY_Q)
	key(KEY_E)
	var id:int = g.inventory.drops.keys()[0]
	var point:Vector3 = g.inventory.drops[id].pos+Vector3.UP*0.09
	g.add_pow(2,"Dipper")
	var other = g.players[2]
	g.act(2,"pickup_right_%d"%id)
	check(other.state.hands==["spoon",""],"host checks pickup reach")
	other.warp(YARD)
	aim(point)
	other.yaw = g.yaw
	other.tilt = g.tilt
	other.state.busy = 0.0
	g.act(2,"pickup_right_%d"%id)
	p.state.busy = 0.0
	g.act(1,"pickup_use_%d"%id)
	check(other.state.hands==["spoon","pick"] and p.state.hands==["",""] and g.inventory.drops.size()==1,"first player wins the pickup only once")
	g.remove_pow(2)
	g.add_pow(3,"Dipper")
	check(g.players[3].state.hands==["spoon","pick"],"held items survive reconnect")
	var label:String = p.state.name
	g.save_game()
	g.remove_pow(1)
	g.inventory.drops.clear()
	g.resume_state.clear()
	check(g.load_game(),"load hand save")
	g.add_pow(1,label)
	p = g.players[1]
	g.me = p
	check(p.state.hands==["",""],"no free duplicate on empty-handed reconnect")
	check(g.inventory.drops.size()==1 and g.inventory.drops.values()[0].item=="spoon","one loose spoon survives save")

func mess():
	p.warp(YARD)
	g.act(1,"spare_spoon")
	check(p.state.hands==["",""],"spares require counter")
	p.warp(Vector3(-12,0.02,-5.3))
	aim(g.world.props.mess.pos,1.48)
	check(g.focus(p)=="mess","at mess counter")
	key(KEY_5)
	check(p.state.hands==["spoon",""],"recover a lost tool at the mess")
	key(KEY_F)
	check(p.state.hands==["spoon","bone"],"normal interaction still takes a bone")

func underground():
	g.terrain.dig(ROOM,false)
	await physics_frame
	await physics_frame
	p.warp(Vector3(ROOM)*3)
	g.yaw = 0
	key(KEY_E)
	check(g.inventory.drops.size()==2,"drop in buried room")
	p.warp(YARD)
	g._destroy({ROOM:true},true)
	check(g.inventory.drops.size()==1 and g.inventory.drops.values()[0].item=="spoon","raid removes only underground loot")

func legacy():
	var before:int = g.inventory.drops.size()
	var old := {"pos":YARD,"s":{"name":"Old timer","tool":"pick","cargo":"mill","packet":"file"}}
	g.resume_state[old.s.name] = old
	g.add_pow(4,old.s.name)
	var s = g.players[4].state
	check(s.hands==["file","mill"] and not s.has("packet") and not s.has("tool") and not s.has("cargo"),"older couriers retain both valuables")
	check(g.inventory.drops.size()==before+1 and g.inventory.drops.values()[-1].item=="pick","excess tool placed beside returning owner")
	g.remove_pow(4)
	g.add_pow(5,old.s.name)
	check(g.inventory.drops.size()==before+1,"migration runs once")

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://hands-%d.save"%OS.get_process_id()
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
	controls()
	pass_to_friend()
	mess()
	await underground()
	legacy()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d hand checks, %d failures" % [checks,failures])
	g.queue_free()
	await create_timer(0.5).timeout
	quit(1 if failures else 0)
