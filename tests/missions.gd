extends SceneTree
## Drive an accelerated calendar while preserving all road and event timings.
var g
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(condition:bool,message:String):
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func calendar():
	check(g.night() and g.daylight()==0 and g.clock.time==270,"dark reveille")
	var first:Dictionary = g.clock.duplicate(true)
	check(g._schedule(300)==7,"04:30 to 11:00 crosses seven hourly checks")
	check(not g.night() and g.daylight()==1 and g.clock.day==1,"sun comes up")
	check(g._schedule(550)==11,"one check per full hour crossed")
	check(g.night() and g.daylight()==0 and g.clock.day==1,"night before midnight")
	check(g._schedule(50)==2,"23:00 and midnight count, skipped hours do not")
	check(g.clock.day==2 and is_equal_approx(g.clock.time,270) and g.clock.elapsed==900,"15 minute cycle")
	var orders := {}
	for i in range(2,16):
		g.clock.day = i
		g.missions.plan()
		var queue:Array = g.clock.agenda.duplicate(true)
		var kinds:Array = queue.map(func(job): return job.kind)
		check("general" in kinds and "mail" in kinds and ("pilot" in kinds or "vip" in kinds),"day offers all three activities")
		check(queue.size()>=3 and queue.size()<=5 and queue.back().due<g.clock.elapsed+900,"events fit inside the day")
		g.missions.plan()
		check(queue==g.clock.agenda,"repeated tick keeps order")
		orders[str(kinds)] = true
	check(orders.size()>1,"randomized lineup")
	g.clock = first
	g.clock.agenda = []
	g.clock.elapsed = 25.0
	g.intel.tick(.01)
	check(g.intel.available()=="file" and g.missions.offer("office")==25,"office dispatch opens")
	g.clock.elapsed += g.intel.WINDOW
	g.intel.tick(.01)
	check(g.intel.available()=="" and g.intel.data.next_file>g.clock.elapsed,"missed window clears and reschedules")

func inspections():
	var tour = g.intel.visit
	for spot in tour.TOUR.size():
		tour.start()
		var v:Dictionary = tour.state()
		v.drop = spot
		var lost := false
		var searching := false
		var recovered := false
		for i in 2100:
			g.clock.elapsed += .1
			g.vehicles.tick(.1)
			tour.tick(.1)
			if v.packet=="loose":
				lost = tour.packet_at().is_finite()
			if v.phase=="search":
				searching = true
			if v.packet=="recovered":
				recovered = true
			if tour.state().is_empty():
				break
		check(lost and searching and recovered and tour.state().is_empty(),"tour completes after losing the packet at stop %d"%spot)
	check(g.intel.data.score==0,"unclaimed packets earn nothing")
	tour.start()
	var inspection:Dictionary = tour.state()
	inspection.drop = 0
	g.vehicles.tick(12)
	tour.tick(.1)
	var stolen:int = inspection.car
	var car:Dictionary = g.vehicles.get_car(stolen)
	check(car.pos==tour.PARK and tour.packet_at().distance_to(car.pos)<1.5,"papers left on jeep")
	car.stolen = true
	car.pos = Vector3(28,0,35)
	check(tour.packet_at().distance_to(car.pos)<1.5,"stolen jeep carries packet")
	tour._leave(inspection)
	check(inspection.phase=="replacement" and inspection.car!=stolen,"replacement ordered")
	g.vehicles.tick(5)
	tour.tick(.1)
	g.vehicles.tick(15)
	tour.tick(.1)
	check(tour.state().is_empty() and g.vehicles.get_car(stolen)==car,"general leaves stolen jeep behind")

func mail_and_pool():
	var mail = g.missions.mail
	g.missions.tick(.01)
	var bike:int = g.clock.service_bike
	check(g.vehicles.get_car(bike).kind=="bike","motor pool builds service motorcycle")
	g.vehicles.get_car(bike).stolen = true
	g.missions.tick(.01)
	g.clock.elapsed += 91
	g.missions.tick(.01)
	check(g.clock.service_bike!=bike and g.vehicles.get_car(bike).stolen,"motor pool replenishes without reclaiming stolen bike")
	for stop in ["","bridge","bunker","depot","hangar"]:
		var before:int = g.intel.data.score
		mail.start()
		var m:Dictionary = mail.state()
		var rows:Array = mail.schedule()
		check(rows.size()==9 and rows[0].pos==mail.POST,"nine stops including the camp")
		check((rows[4].target=="") == g.clock.destroyed.has("bridge"),"broken bridge requires a detour")
		m.fuse = rows[0].at+1
		var reward := 0
		for row in rows:
			if row.target==stop and stop!="":
				m.fuse = row.at+2
				reward = row.points
		var reached := {}
		for t in 4100:
			g.clock.elapsed += .05
			g.vehicles.tick(.05)
			mail.tick()
			if mail.state().is_empty():
				break
			if m.phase=="post":
				var car:Dictionary = g.vehicles.get_car(m.car)
				if car.pos.distance_to(rows[m.index].pos)<.05:
					reached[m.index] = true
		check(mail.state().is_empty() and reached.size()>=1,"courier follows timetable")
		check(g.intel.data.score==before+reward,"hit once or miss for "+stop)
		if stop!="":
			var target:Dictionary = g.world.targets[stop]
			check(reward>0 and g.clock.destroyed.has(stop) and target.ruins.visible and not target.intact.visible,"target visibly destroyed")
			g.sabotage.blast(target.pos)
			check(g.intel.data.score==before+reward,"no duplicate credit today")
	check(g.clock.destroyed.size()==4,"all independent targets disabled")
	g.save_game()
	g.sabotage.new_day()
	check(g.load_game() and g.clock.destroyed.size()==4 and g.world.targets.bridge.ruins.visible,"daily damage saved")
	var points:int = g.intel.data.score
	g.clock.time = 1439.99
	check(g._schedule(.1)==1,"midnight checks once")
	check(g._schedule(.1)==0,"no extra check after the clock resets")
	check(g.clock.destroyed.is_empty() and g.world.targets.values().all(func(t):return t.intact.visible),"rebuild at midnight")
	check(g.intel.data.score==points,"repair keeps the team score")

func diversion():
	var mail = g.missions.mail
	mail.start()
	var m:Dictionary = mail.state()
	var planned:float = mail.schedule()[6].at
	for i in 2200:
		g.clock.elapsed += .05
		g.vehicles.tick(.05)
		mail.tick()
		var car:Dictionary = g.vehicles.get_car(m.car)
		if m.index==4 and car.pos.z> -25:
			break
	g.sabotage.blast(g.world.targets.bridge.pos)
	mail.tick()
	check(m.detour and mail.schedule()[4].target=="" and mail.schedule()[6].at>planned,"road closes mid-trip and timetable follows the diversion")
	var stays_north := true
	var reached := false
	for i in 500:
		g.clock.elapsed += .05
		g.vehicles.tick(.05)
		mail.tick()
		var car:Dictionary = g.vehicles.get_car(m.car)
		stays_north = stays_north and car.pos.z< -10
		if m.phase=="post" and m.index==4:
			reached = car.pos==mail.WEST
			break
	check(stays_north and reached,"courier turns back and reaches the west road")
	mail._finish(m)

func restoration():
	g.intel.visit.start()
	g.missions.mail.start()
	g.clock.agenda = [{"kind":"vip","due":g.clock.elapsed+21.0}]
	g.vehicles.tick(2.1)
	var pos:Vector3 = g.vehicles.get_car(g.clock.mail.car).pos
	g.save_game()
	g.vehicles.tick(12)
	g.clock.agenda = []
	check(g.load_game(),"restore an active day")
	check(g.clock.agenda.size()==1 and g.clock.agenda[0].kind=="vip" and g.vehicles.get_car(g.clock.mail.car).pos==pos,"save preserves roster and travel")
	check(g.clock.inspection.phase=="drive" and g.vehicles.get_car(g.clock.inspection.car).driver=="general","general resumes driving")
	g._process(.02)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))

func run():
	g=load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.resume.button_pressed = false
	g.save_path = "user://missions-%d.save"%OS.get_process_id()
	g.start("solo")
	g.rng.seed = 402
	await physics_frame
	await physics_frame
	calendar()
	inspections()
	mail_and_pool()
	diversion()
	restoration()
	await create_timer(2.65).timeout  # Let overlapping one-shot effects finish.
	g.queue_free()
	await create_timer(.25).timeout
	print("%d district mission checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
