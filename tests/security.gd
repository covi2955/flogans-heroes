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
	g.patrol.investigate(guard,Vector3.ZERO,true)
	g.patrol.investigate(g.patrol.guards[1],Vector3.ZERO,true)
	check(sec.points==1,"two guards responding to the same incident earn one mark")
	p.warp(g.center(NW))
	g.sound_alarm()
	g.sound_alarm()
	sec.apply()
	check(sec.points==2 and sec.tier==1 and sec.response_active(),"alarm escalates the same incident to two marks")
	check(g.patrol.guards.size()==6 and not g.world.props.has("tower_-1_-1"),"do not build on a prisoner")
	g._schedule(14)
	g.sound_alarm()
	check(sec.points==2 and g.clock.wait==26,"repeated witness does not extend roll call or score twice")
	p.warp(Vector3.ZERO)
	g._schedule(0.1)
	sec.apply()
	check(g.world.props.has("tower_-1_-1") and not sec.response_active(),"reinforcement post becomes usable after prisoner leaves")
	g._schedule(30)
	g.terrain.dig(SE,true)
	g.terrain.brace(SE)
	p.warp(g.SPAWN)
	g.roll_call()
	g._schedule(40.1)
	check(g.clock.phase=="SEARCH" and sec.points==4 and sec.response_active(),"single absence adds two marks")
	g._schedule(20)
	check(sec.points==4,"one penalty per roll call")
	p.warp(Vector3.ZERO)
	g._schedule(0.1)
	g.patrol.dismiss(guard)
	g.patrol.investigate(guard,g.SPAWN,true)
	sec.apply()
	check(sec.tier==2 and sec.points==5 and g.patrol.guards.size()==8,"a fresh incident triggers High")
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
	# Older worlds have no security ledger and one wandering Pickles.
	g.save_game()
	var f := FileAccess.open(g.save_path,FileAccess.READ)
	var old:Dictionary = f.get_var(false)
	f.close()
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
