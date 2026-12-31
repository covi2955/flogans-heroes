extends SceneTree
## Exercise the actual HUD and replicated event sources on elapsed host time.
var game
var notices
var checks := 0
var failures := 0
var extra_start := -1

func _initialize():
	run.call_deferred()

func check(ok:bool, description:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func show_time(elapsed:float, dt:=0.1):
	game.clock.elapsed = elapsed
	game.ui.update(dt,game.me)

func arrive(elapsed:float):
	game.clock.elapsed = elapsed
	game.intel.visit.start()

func depart():
	game.intel.visit._leave(game.clock.inspection)
	game.vehicles.tick(15)
	game.intel.visit.tick(.1)

func run():
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.set_physics_process(false)
	game.set_process(false)
	notices = game.ui.opportunities
	var tracker = game.ui.intel_ui.visit_line
	# Specify an agenda instead of relying on the day's random roll.
	game.clock.agenda = [{"kind":"general","due":100.0}]
	show_time(74)
	check(not notices.card.visible and not tracker.visible,"no advance notice outside warning window")
	show_time(96)
	check(not notices.card.visible and tracker.visible,"advance warning remains separate")
	game.clock.elapsed = 100.0
	game.missions.tick(.1)
	show_time(100)
	check(notices.current=="general" and notices.card.is_visible_in_tree(),"scheduled arrival")
	check(notices.points.text.contains(str(game.intel.VALUES.dossier)) and notices.time_left.text=="WATCH THE TOUR","live reward and variable event guidance")
	check(not tracker.visible and game.ui.mode=="game","no duplicate notice or input takeover")
	game.ui.notice("Ordinary notice")
	game.roll_call()
	show_time(101.1,1.1)
	check(game.ui.event.text.contains("ROLL CALL") and game.ui.feed.visible and notices.card.visible,"other warnings remain visible")
	show_time(106.2,5.1)
	check(not notices.card.visible and tracker.visible,"small tracker takes over")
	show_time(107)
	check(not notices.card.visible and game.intel.data.score==0,"no repeated popup or free award")
	depart()
	show_time(108)
	check(not notices.card.visible and not tracker.visible,"visit ends")

	game.me.state.jail = 60
	arrive(150)
	show_time(276)
	check(notices.current=="general" and notices.time_left.text=="WATCH THE TOUR","Klink and mid-visit resume show the active tour")
	game.ui.toggle_pause()
	check(notices.card.is_visible_in_tree() and not game.ui.hud.visible,"session menu leaves banner visible")
	game.ui.toggle_pause()
	game.me.state.jail = 0
	game.clock.inspection.packet = "taken"
	show_time(277)
	check(not notices.card.visible and tracker.text.to_lower().contains("taken"),"claim clears the offer immediately")
	depart()
	arrive(280)
	game.clock.inspection.packet = "recovered"
	show_time(281)
	check(not notices.card.visible,"already recovered on late join")
	depart()

	arrive(300)
	show_time(300)
	check(notices.current=="general","a later occurrence can announce again")
	# Two simultaneous events take turns. A cancelled opportunity cannot
	# appear later, and crossing midnight must preserve both deadlines.
	notices.register("second","Second","Test","Camp",200,30,func(): return extra_start)
	extra_start = 300
	show_time(300.5)
	check(notices.current=="general" and notices.waiting==["second"],"overlap queues")
	extra_start = -1
	show_time(301)
	check(notices.waiting.is_empty(),"withdrawal clears the queue")
	extra_start = 301
	game.clock.day += 1
	game.clock.time = game.Missions.START
	show_time(307,6)
	check(notices.current=="second" and notices.time_left.text=="0:24 LEFT","next banner retains its deadline")
	show_time(331)
	check(not notices.card.visible,"expired event removed even while showing")
	depart()
	arrive(340)
	show_time(499.5)
	check(notices.current=="general" and notices.card.visible,"a late arrival can still see the last second")
	show_time(500)
	check(not notices.card.visible,"offer cap closes the notice without waiting six seconds")
	depart()
	arrive(501)
	show_time(501)
	depart()
	show_time(501.5)
	check(not notices.card.visible,"early departure clears the offer")
	game.intel.tick(.1)
	show_time(502)
	check(notices.current=="office" and notices.points.text.contains(str(game.intel.VALUES.file)),"office tray announces independent reward")
	game.intel._refill()
	show_time(503)
	check(not notices.card.visible,"removing the file dismisses its banner")
	print("%d opportunity checks, %d failures" % [checks,failures])
	game.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
