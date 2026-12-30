extends SceneTree
## Exercise real sight lines, the same replicated timers read by guests, and
## the recovery path through an interrupted underground raid.
const SHAFT := Vector3i(0,-1,-2)
const EXIT := Vector3i(-1,-1,-8)
var g
var p
var patrol
var guard
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func aim(at:Vector3):
	var look:Vector3 = at-p.position-Vector3.UP*1.61
	p.yaw = atan2(-look.x,-look.z)
	p.tilt = asin(look.normalized().y)

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://dizzy-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	g.set_process(false)
	p = g.me
	patrol = g.patrol
	guard = patrol.guards[0]
	for other in patrol.guards:
		other.bribe = 400
	guard.bribe = 0
	await physics_frame
	await physics_frame
	patrol.tick(0.01)
	sight()
	knockout()
	distraction()
	await underground()
	await dogs()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(0.75).timeout
	print("%d knockout and distraction checks, %d failures"%[checks,failures])
	g.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)

func sight():
	p.state.hands = ["gun","charge"]
	p.warp(Vector3(-4,0.02,8))
	guard.pos = Vector3(-12,0,8)
	aim(guard.pos+Vector3.UP)
	patrol.fire(1,p,0)
	check(not patrol.unconscious(guard),"cannot pop through barracks")
	p.warp(Vector3(0,0.02,2))
	guard.pos = Vector3(0,0,-13)
	aim(guard.pos+Vector3.UP)
	patrol.fire(1,p,0)
	check(not patrol.unconscious(guard),"limited range")
	var pickles = patrol.guards[2]
	pickles.pos = Vector3(3,0,2)
	aim(pickles.pos+Vector3.UP*0.5)
	patrol.fire(1,p,0)
	check(not patrol.unconscious(pickles),"dogs ignore the gun")
	guard.pos = Vector3(0,0,-2)
	aim(guard.pos+Vector3.UP)
	patrol.fire(1,p,1)
	check(not patrol.unconscious(guard),"wrong hand cannot shoot")

func knockout():
	var next = patrol.guards[1]
	next.pos = Vector3(0,0,-5)
	next.bribe = 0.0
	guard.yaw = PI
	patrol._accuse(guard,p)
	guard.chase = "run"
	p.state.busy = 0.0
	g.act(1,"left")
	check(patrol.unconscious(guard) and guard.chase=="" and not patrol.unconscious(next),"nearest guard drops out of a chase")
	check(p.state.wanted and g.clock.phase=="ROLL CALL","no free pardon")
	check(next.alert>0,"nearby patrol heard the pop")
	next.bribe = 400
	check(not patrol.witnesses(guard,p) and not patrol.stop_theft(p),"unconscious witness cannot stop theft")
	check(p.state.hands==["gun","charge"],"reusable gun")
	var before:Vector3 = guard.pos
	patrol.tick(1.0)
	patrol.noise(guard.pos,15)
	check(guard.pos==before and guard.alert==0 and guard.chase=="","no tracking or hearing during knockout")
	g._process(0.02)
	var actor = g.guard_models[0]
	var stars = actor.get_node_or_null("Dizzy")
	check(stars!=null and stars.visible and stars.get_child_count()==4,"four visible stars")
	check(actor.get_node("Root/Head").global_position.y<0.55,"guard lies down")
	var snap = bytes_to_var(var_to_bytes(g.snapshot()))
	check(patrol.unconscious(snap.guards[0]),"late guest sees knockout")
	g.save_game()
	guard.dizzy = 0.0
	check(g.load_game() and guard.dizzy==patrol.STUN_TIME-1,"knockout survives reload")
	patrol.tick(guard.dizzy)
	check(not patrol.unconscious(guard) and patrol.level(guard)==patrol.Level.ALERT,"guard wakes alert")
	g._process(0.02)
	check(not stars.visible and actor.get_node("Root/Head").global_position.y>1.35,"stars clear on recovery")
	p.state.wanted = false
	g.clock.phase = "FREE"
	g.clock.alarm = 0.0

func distraction():
	patrol.dismiss(guard)
	guard.pause = 8
	guard.pos = Vector3(5,0,0)
	guard.yaw = -PI/2
	p.warp(Vector3(0,0.02,4))
	aim(Vector3(0,0,-6))
	p.state.busy = 0.0
	g.act(1,"right")
	patrol.distract(1,p,1)
	check(p.state.hands==["gun",""] and g.clock.antics.size()==1,"charge spent once")
	var target:Vector3 = g.clock.antics[0].path[-1]
	check(absf(target.y)<0.2 and target.distance_to(p.position)>3,"landed in yard")
	p.warp(Vector3(-11,0.01,9)) # The thrower steps out of sight before the charge goes off.
	patrol.tick(1.0)
	patrol.render_effects(0.02)
	check(guard.alert==0 and patrol.fx._events.size()==1,"delayed lure visible to peers")
	g.save_game()
	g.clock.erase("antics")
	check(g.load_game() and g.clock.antics[0].age==1.0,"in-flight distraction survives reload")
	patrol.tick(1.55)
	patrol.render_effects(0.02)
	check(guard.alert>0 and guard.interest.distance_to(target)<0.3,"guards investigate the landing site")
	check(not patrol.unconscious(guard) and g.stock.caught==0 and g.terrain.cells.is_empty(),"no damage or collateral knockout")
	patrol.tick(1)
	patrol.render_effects(0.02)
	check(not g.clock.has("antics") and patrol.fx._events.is_empty(),"puffs and network data expire")

func underground():
	g.terrain.dig(SHAFT,true)
	g.terrain.brace(SHAFT)
	await physics_frame
	await physics_frame
	var floor_point := Vector3(SHAFT)*3
	p.warp(floor_point+Vector3.LEFT*0.7)
	guard.pos = floor_point+patrol.LADDER_OFFSET
	guard.phase = "whistle"
	guard.progress = 0.98
	guard.shaft = SHAFT
	aim(guard.pos+Vector3.UP)
	patrol.fire(1,p,0)
	check(patrol.unconscious(guard) and patrol.raid_warning()=="","hitting a raider cancels the raid")
	patrol.tick(patrol.STUN_TIME)
	check(guard.phase=="recover" and g.terrain.cells.has(SHAFT),"raider heads back up without demolition")
	patrol.tick(patrol.CLIMB_TIME)
	check(guard.phase=="" and guard.pos.y==0 and patrol.level(guard)==patrol.Level.ALERT,"raider returns alert")
	check(g.terrain.cells.has(SHAFT),"tunnel survives the interrupted raid")

func dogs():
	var pickles = patrol.guards[2]
	pickles.pos = g.center(SHAFT)+Vector3.RIGHT
	pickles.bribe = 0.0
	guard.bribe = 400
	p.warp(Vector3(2,0.02,-6))
	p.state.hands = ["bone","gun"]
	g._bribe(1,p,pickles,0)
	var alarm:float = g.clock.alarm
	patrol.tick(0.3)
	check(pickles.bribe>0 and pickles.speed==0 and g.clock.alarm==alarm,"Pickles ignores an open shaft")
	g.terrain.dig(EXIT,true)
	await physics_frame
	await physics_frame
	g.clock.phase = "SEARCH"
	g.search._dispatch()
	var dog = g.search.data.dogs[0]
	var handler = g.search.data.handler
	g.search.data.dogs[1].bribe = 60.0
	dog.pos = g.center(EXIT)+Vector3.RIGHT
	dog.trail = dog.pos
	dog.suspect = p.state.name
	p.warp(dog.pos+Vector3.RIGHT*1.5)
	p.state.hands[0] = "bone"
	aim(dog.pos+Vector3.UP*0.6)
	g.search.bribe(p,0)
	g.search.tick(0.3)
	check(dog.bribe>0 and dog.suspect=="" and dog.trail==Vector3.ZERO and dog.speed==0,"bone drops search dog's scent")
	check(handler.phase=="","bribed hounds leave the exit alone")
	aim(handler.pos+Vector3.UP)
	patrol.fire(1,p,1)
	g.search.tick(0.3)
	g.search.update_view(0.02)
	check(patrol.unconscious(handler),"search handler can be knocked down")
