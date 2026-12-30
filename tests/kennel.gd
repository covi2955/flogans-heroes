extends SceneTree
## Live camp paths, home bays, saved assignments and escalation.
const Kennel = preload("res://kennel.gd")
const STEP := 1.0/30.0
var camp
var patrol
var guard:Dictionary
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,description:String):
	checks += 1
	if not ok:
		push_error(description)
		failures += 1

func post(point:Vector3):
	patrol.dismiss(guard)
	guard.bribe = 0.0
	guard.pos = point
	guard.pause = 100.0

func advance(seconds:float):
	for i in roundi(seconds/STEP):
		patrol.tick(STEP)

func staff(points:int):
	camp.security.points = points
	camp.security.apply()
	for member in patrol.guards:
		if not member.dog:
			member.bribe = 300.0

func low():
	check(patrol.guards.size()==4 and patrol.paths.size()==4,"low roster")
	var dog:Dictionary = patrol.guards[2]
	var home:Vector3 = Kennel.HOME[0]
	advance(4)
	check(dog.duty=="kennel" and dog.pos==home and dog.speed==0,"no routine dog patrol")
	check(not patrol.visible(dog,home+Vector3.FORWARD,6),"kennelled dogs cannot spot crimes")
	post(home+Vector3.FORWARD*3)
	patrol.noise(guard.pos,5)
	advance(0.4)
	check(dog.duty=="kennel" and dog.alert==0,"low concern alone does not take a dog")
	post(Vector3(-3,0,4))
	patrol.investigate(guard,Vector3(-3,0,1),true)
	advance(0.1)
	check(dog.duty=="escort" and dog.handler==0 and dog.pos.distance_to(home)<0.6,"alert releases Pickles at the kennel")
	advance(1.8)
	check(dog.pos.z<10 and dog.pos.z>guard.pos.z,"escort crosses the yard on foot")
	patrol.dismiss(guard)
	advance(0.1)
	check(dog.duty=="return" and not patrol.visible(dog,dog.pos,1),"stand down before return walk")
	advance(5)
	check(dog.duty=="kennel" and dog.pos==home,"returns to own bay")
	var old:Array = patrol.guards.duplicate(true)
	old[2].erase("duty")
	old[2].pos = Vector3(0,0,-10)
	old[2].bribe = 12.0
	patrol.restore(old)
	check(dog.duty=="kennel" and dog.pos==home and dog.bribe==12,"older Pickles moves home with bone time intact")
	dog.bribe = 0.0

func concern():
	staff(camp.security.MEDIUM_AT)
	check(patrol.guards.size()==6 and patrol.guards[5].dog and not patrol.guards[4].dog,"new guard and dog at medium")
	post(Vector3(-3,0,12))
	patrol.investigate(guard,Vector3(-3,0,1))
	advance(0.3)
	check(not guard.fetching and patrol.guards[5].duty=="kennel","medium concern stays on foot")
	staff(camp.security.HIGH_AT)
	check(patrol.guards.size()==8 and patrol.guards[7].dog and not patrol.guards[6].dog,"second guard and dog at high")
	post(Vector3(-3,0,3))
	patrol.investigate(guard,Vector3(-3,0,0))
	advance(0.2)
	check(not guard.fetching,"a distant concerned guard will not detour")
	post(Vector3(-3,0,11))
	patrol.investigate(guard,Vector3(-3,0,1))
	advance(0.2)
	var dog:Dictionary = patrol.guards[5]
	check(guard.fetching and guard.pos.z>11 and dog.duty=="fetch" and dog.pos==Kennel.HOME[1],"concerned guard walks over to closest kennel first")
	advance(1.7)
	check(not guard.fetching and dog.duty=="escort" and dog.handler==0 and dog.pos.z<14,"guard and dog leave together")
	check(guard.interest==Vector3(-3,0,1),"fetch preserves the original lead")
	var where:Vector3 = dog.pos
	camp.save_game()
	patrol.dismiss(guard)
	advance(3)
	check(camp.load_game() and dog.duty=="escort" and dog.handler==0 and dog.pos==where,"active assignment survives reload")
	camp.me.state.hands = ["bone",""]
	camp._bribe(1,camp.me,dog,0)
	advance(1)
	check(dog.bribe>0 and dog.speed==0 and dog.duty=="return","a bone stops the dog immediately")
	check(patrol.guards[2].duty=="kennel" and patrol.guards[7].duty=="kennel","guard cannot borrow another dog for the same investigation")
	dog.bribe = 0.0
	advance(4)
	check(dog.pos==Kennel.HOME[1] and dog.duty=="kennel","dog returns after the bone wears off")

func emergency():
	for member in patrol.guards:
		patrol.dismiss(member)
		member.bribe = 0.0
	camp.roll_call()
	advance(0.2)
	check(patrol.guards[2].duty=="kennel","scheduled roll calls leave kennel quiet")
	camp.sound_alarm()
	advance(0.2)
	var handlers := {}
	for slot in Kennel.DOG_SLOTS:
		var dog:Dictionary = patrol.guards[slot]
		check(dog.duty=="escort" and not handlers.has(dog.handler),"one handler for "+dog.label)
		if dog.handler>=0:
			handlers[dog.handler] = true
			check(not patrol.guards[dog.handler].village,"village sentry stays on his beat")
	var dog:Dictionary = patrol.guards[2]
	if dog.handler>=0:
		patrol._knock_down(patrol.guards[dog.handler])
		advance(0.1)
		check(dog.handler==-1,"stunned handler releases his dog")
	camp.security.stand_down()
	camp.clock.phase = "FREE"
	advance(7)
	for slot in Kennel.DOG_SLOTS:
		check(patrol.guards[slot].duty=="kennel","emergency recall to bay %d"%slot)

func run():
	camp = load("res://camp.tscn").instantiate()
	camp.save_path = "user://kennel-%d.save"%OS.get_process_id()
	root.add_child(camp)
	camp.ui.resume.button_pressed = false
	camp.start("solo")
	camp.set_physics_process(false)
	camp.set_process(false)
	await physics_frame
	await physics_frame
	patrol = camp.patrol
	guard = patrol.guards[0]
	camp.me.warp(Vector3(45,0,40))
	staff(0)
	low()
	concern()
	emergency()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(camp.save_path))
	print("%d kennel checks, %d failures"%[checks,failures])
	camp.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
