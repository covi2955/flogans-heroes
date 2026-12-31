extends RefCounted
## All times in the running order are elapsed host seconds. Neither midnight
## nor an accelerated camp clock changes the length of an active event.
const START := 270.0
const DAY_SECONDS := 900.0
const RATE := (1440.0-START)/DAY_SECONDS
const MailRun = preload("res://mail_run.gd")
var game
var mail

func _init(owner):
	game = owner
	mail = MailRun.new(owner)

func register(notices):
	notices.register("general","The general is arriving!","Watch for his lost packet","O   Route",400,160,offer.bind("general"),"WATCH THE TOUR")
	notices.register("mail","Motorcycle mail call","Check the satchel","Hold L at a stop",750,200,offer.bind("mail"),"UP TO 750 INTEL")
	notices.register("pilot","Plane down!","Evade the search party","O   Crash site",800,360,offer.bind("pilot"))
	notices.register("vip","Extraction request","Escort a VIP north","O   South woods",600,360,offer.bind("vip"))
	notices.register("office","New intelligence","Steal a file","Commandant’s desk",100,150,offer.bind("office"))

func offer(kind:String) -> int:
	match kind:
		"general": return game.intel.general_offer()
		"mail": return int(mail.state().get("start",-1))
		"office":
			if game.intel.available()=="file":
				return game.intel.data.get("issued",-1)
		"pilot","vip":
			var rescue:Dictionary = game.clock.get("rescue",{})
			if rescue.get("kind")==kind:
				return rescue.get("start",-1)
	return -1

func plan():
	var c:Dictionary = game.clock
	if c.get("planned_day",-1)==c.day:
		return
	c.planned_day = c.day
	var morning:float = c.elapsed-maxf(0,c.time-START)/RATE
	# Dispatches at 07:00 and 16:00. Keep the general’s vehicle off
	# the one-lane gate while the scheduled post is passing through.
	var early:String = ["pilot","vip"].pick_random()
	var entries := [
		["mail",(420.0-START)/RATE],["mail",(960.0-START)/RATE],
		["general",game.rng.randf_range(206,308) if game.rng.randf()<.55 else game.rng.randf_range(635,703)],
		[early,game.rng.randf_range(39,88)]]
	if game.rng.randf()<.6:
		entries.append(["pilot" if early=="vip" else "vip",game.rng.randf_range(425,495)])
	c.agenda = []
	for entry in entries:
		var due:float = morning+entry[1]
		if due>=c.elapsed:
			c.agenda.append({"kind":entry[0],"due":due})
	c.agenda.sort_custom(func(a,b): return a.due<b.due)

func next_general() -> float:
	for entry in game.clock.get("agenda",[]):
		if entry.kind=="general":
			return maxf(0,entry.due-game.clock.elapsed)
	return INF

# Keep one service bike at the shed. Replace a stolen one after a shift,
# with a finite fleet so an abandoned server cannot fill up with bikes.
func _motor_pool():
	var c:Dictionary = game.clock
	var service:Dictionary = game.vehicles.get_car(c.get("service_bike",0))
	if not service.is_empty() and not service.stolen:
		return
	if not service.is_empty():
		c.erase("service_bike")
		c.next_bike = c.elapsed+90
	if c.elapsed<c.get("next_bike",2.0):
		return
	c.next_bike = c.elapsed+15
	if c.vehicles.values().filter(func(car): return car.kind=="bike" and car.stolen).size()<6:
		c.service_bike = game.vehicles.replace("bike")

func tick(dt:float):
	plan()
	_motor_pool()
	var c:Dictionary = game.clock
	for entry in c.agenda.duplicate():
		if entry.due>c.elapsed:
			continue
		match entry.kind:
			"general":
				if c.has("inspection"):
					continue
				game.intel.visit.start()
			"mail":
				if c.has("mail"):
					continue
				mail.start()
			"pilot","vip":
				if not c.get("rescue",{}).is_empty():
					continue
				game.rescues.start(entry.kind)
				c.rescue.start = int(c.elapsed)
		c.agenda.erase(entry)
	game.sabotage.tick()
	game.intel.visit.tick(dt)
	mail.tick()
	game.rescues.tick(dt)

func action(id:int,p,key:String) -> bool:
	if key=="use" and game.intel.visit.targeted(p):
		game.intel.visit.take(id,p)
		return true
	if mail.action(id,p,key) or game.sabotage.action(id,p,key):
		return true
	return key=="use" and game.rescues.action(id,p,key)

func hint(p) -> String:
	if game.intel.visit.targeted(p):
		return "F   Steal general’s dossier   •   400 intel\nDeliver to the spy or send by radio"
	var text:String = mail.hint(p)
	if text=="":
		text = game.sabotage.hint(p)
	return game.rescues.hint(p) if text=="" else text
