extends SceneTree
## Test the long-lived security record separately from momentary suspicion.
const NW := Vector3i(-7,-1,-5)
const SE := Vector3i(7,-1,5)
var g
var p
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(value:bool,note:String):
	checks += 1
	if not value:
		failures += 1
		push_error(note)

func night_watch():
	g.ui.turn_page(-1)
	check(g.ui.security_page.visible and not g.ui.controls_page.visible,"security guide wraps backwards from controls")
	g.ui.turn_page()
	check(g.ui.controls_page.visible and not g.ui.security_page.visible,"security guide leads back to controls")
	g.clock.time = 1280
	g.world.update_lights(1.5,true)
	var light:SpotLight3D = g.world._towers["tower_1_-1"].lamp._spot
	var ray := -light.global_basis.z
	var hands := light.global_position+ray*((light.global_position.y-0.96)/-ray.y)
	p.warp(hands-Vector3.UP*0.96)
	g.ui.update(0.1,p)
	var perception = g.patrol.perception
	check(g.ui.spotlight.visible and perception.illumination(hands)==1.0,"beam reveals hands and warns the player")
	g.world.update_lights(1.5,false)
	g.ui.update(0.1,p)
	check(not g.ui.spotlight.visible and perception.illumination(hands)<1.0,"leaving the light restores night concealment")
	p.warp(g.SPAWN)

func incidents():
	var guard:Dictionary = g.patrol.guards[0]
	var sec = g.security
	check(sec.tier==0 and sec.points==0 and g.patrol.guards.size()==4,"fresh camps start low")
	g.clock.time = 539.9
	g._schedule(0.2)
	check(g.clock.phase=="ROLL CALL" and not sec.response_active(),"scheduled roll call does not release dogs")
	p.warp(Vector3.ZERO)
	g._schedule(0.02)
	check(g.clock.phase=="FREE" and sec.points==0,"being punctual leaves security unchanged")
	g.patrol.investigate(guard,Vector3.ZERO)
	check(sec.points==0,"mere concern is not an alert")
	var first:float = g.clock.elapsed
	g.patrol.investigate(guard,Vector3.ZERO,true)
	g.patrol.investigate(g.patrol.guards[1],Vector3.ZERO,true)
	check(sec.points==1,"two guards responding to the same incident earn one mark")
	p.warp(g.center(NW))
	g.sound_alarm()
	g.sound_alarm()
	sec.apply()
	check(sec.points==2 and sec.tier==0 and sec.response_active(),"a first alarm costs two marks and stays Low")
	g._schedule(14)
	g.sound_alarm()
	check(sec.points==2 and g.clock.wait==26,"repeated witness does not extend roll call or score twice")
	p.warp(Vector3.ZERO)
	g._schedule(0.1)
	var checkpoint:Dictionary = sec.record()
	sec.restore({})
	sec.restore(checkpoint)
	g.clock.elapsed = first+59.9
	sec.alert()
	check(sec.points==2 and not sec.response_active(),"a save preserves the full minute between incidents")
	p.warp(g.SPAWN)
	g.roll_call()
	g._schedule(40.1)
	check(g.clock.phase=="SEARCH" and sec.points==4 and sec.tier==0 and sec.response_active(),"a first alarm and missed call still leave security Low")
	g._schedule(20)
	g.sound_alarm()
	check(sec.points==4,"a continuing search cannot score another alarm even after a minute")
	p.warp(Vector3.ZERO)
	g._schedule(0.1)
	p.warp(g.center(NW))
	g.patrol.dismiss(guard)
	g.patrol.investigate(guard,g.SPAWN,true)
	sec.apply()
	check(sec.tier==1 and sec.points==5 and g.patrol.guards.size()==6,"five marks bring Medium reinforcements")
	check(not g.world.props.has("tower_-1_-1") and sec.delayed.has("tower_-1_-1"),"do not build on a prisoner")
	p.warp(Vector3.ZERO)
	g._schedule(0.6)
	sec.apply()
	check(g.world.props.has("tower_-1_-1"),"reinforcement post becomes usable after prisoner leaves")
	p.warp(g.SPAWN)
	for id in range(2,7):
		g.add_pow(id,"Absent %d"%id)
	g.roll_call()
	g._schedule(40.1)
	check(g.clock.phase=="SEARCH" and sec.points==7,"six missing prisoners cost the same two marks as one")
	for id in range(2,7):
		g.remove_pow(id)
	p.warp(Vector3.ZERO)
	g._schedule(0.1)
	g.terrain.dig(SE,true)
	g.terrain.brace(SE)
	for i in 3:
		g.clock.elapsed += 60.0
		g.sound_alarm()
		g._schedule(0.1)
	g.clock.elapsed += 60.0
	sec.alert()
	check(sec.points==14 and sec.tier==1,"fourteen marks still leave security Medium")
	g.sound_alarm()
	g._schedule(0.1)
	sec.apply()
	check(sec.tier==2 and sec.points==15 and g.patrol.guards.size()==8,"fifteen marks bring High reinforcements")
	check(not g.world.props.has("tower_1_1") and sec.delayed.has("tower_1_1"),"do not build over a shaft")
	g.save_game()
	check(g.load_game() and sec.tier==2 and sec.delayed.has("tower_1_1"),"save blocked tower site")
	g._destroy({SE:true},false)
	g.clock.time = 1439.8
	g._schedule(1.0)
	sec.apply()
	check(sec.tier==2 and g.world.props.has("tower_1_1"),"new day keeps security and completes cleared tower")
	g._process(0.1)
	check(g.ui.security_title.text.ends_with("HIGH") and g.guard_models.size()==8,"HUD and models show current security")

func legacy():
	g.save_game()
	var f := FileAccess.open(g.save_path,FileAccess.READ)
	var old:Dictionary = f.get_var(false)
	f.close()
	# The previous five-mark maximum used to include a fourth tower and
	# an extra handler. Only the reinforcements still earned should return.
	old.security.points = 5
	old.security.delayed = {"tower_1_1":true}
	old.guards[2].handler = 6
	old.guards[2].duty = "escort"
	f = FileAccess.open(g.save_path,FileAccess.WRITE)
	f.store_var(old)
	f.close()
	check(g.load_game() and g.security.tier==1 and g.security.points==5,"old High save retains its marks at Medium")
	check(g.security.delayed.is_empty() and not g.world.props.has("tower_1_1"),"obsolete tower requests are discarded")
	check(g.patrol.guards.size()==6 and g.patrol.paths.size()==6,"old save restores the new roster size")
	check(g.patrol.guards[2].handler==-1 and g.patrol.guards[2].duty=="kennel","a dog cannot follow a removed handler")
	# Even older worlds have no security ledger and one wandering Pickles.
	old.erase("security")
	old.guards.resize(4)
	old.guards[2].erase("duty")
	old.guards[2].pos = Vector3(3,0,11)
	old.guards[2].bribe = 22.0
	f = FileAccess.open(g.save_path,FileAccess.WRITE)
	f.store_var(old)
	f.close()
	check(g.load_game(),"older save opens")
	var dog:Dictionary = g.patrol.guards[2]
	check(g.security.points==0 and dog.duty=="kennel" and dog.pos==Vector3(-5,0,15) and dog.bribe==22,"legacy dog returns home with bone timer intact")
	g._process(0.1)
	check(g.guard_models.size()==4 and g.guard_labels.size()==4,"resetting security cleans up extra models")
	g.clock.grace = 0.0
	g.raise_alarm(100.0)
	check(g.security.points==2 and g.security.response_active(),"full suspicion starts an emergency response")

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.save_path = "user://security-%d.save"%OS.get_process_id()
	g.ui.resume.button_pressed = false
	g.start("solo")
	p = g.me
	await physics_frame
	await physics_frame
	night_watch()
	incidents()
	legacy()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	print("%d security checks, %d failures"%[checks,failures])
	g.queue_free()
	await create_timer(0.35).timeout
	quit(1 if failures else 0)
