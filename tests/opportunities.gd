extends SceneTree
## Exercise the actual HUD and its event sources without waiting on wall time.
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

func show_time(minute:float, dt:=0.1):
	game.clock.time = minute
	game.ui.update(dt,game.me)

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
	show_time(449.9)
	check(not notices.card.visible and tracker.visible,"advance warning remains separate")
	show_time(450)
	check(notices.current=="general" and notices.card.is_visible_in_tree(),"scheduled arrival")
	check(notices.points.text.contains(str(game.intel.VALUES.dossier)) and notices.time_left.text=="1:00 LEFT","live reward and clock")
	check(not tracker.visible and game.ui.mode=="game","no duplicate notice or input takeover")
	game.ui.notice("Ordinary notice")
	game.roll_call()
	show_time(451.1,1.1)
	check(game.ui.event.text.contains("ROLL CALL") and game.ui.feed.visible and notices.card.visible,"other warnings remain visible")
	show_time(456.2,5.1)
	check(not notices.card.visible and tracker.visible,"small tracker takes over")
	show_time(457)
	check(not notices.card.visible and game.intel.data.score==0,"no repeated popup or free award")
	show_time(509.9)
	show_time(510)
	check(not notices.card.visible and not tracker.visible,"visit ends")
	game.me.state.jail = 60
	show_time(746)
	check(notices.current=="general" and notices.time_left.text=="0:34 LEFT","Klink and mid-visit resume use the actual deadline")
	game.ui.toggle_pause()
	check(notices.card.is_visible_in_tree() and not game.ui.hud.visible,"session menu leaves banner visible")
	game.ui.toggle_pause()
	game.me.state.jail = 0
	game.intel.data.claimed = game.intel.visit_id()
	show_time(747)
	check(not notices.card.visible and tracker.text.contains("taken"),"claim clears the offer immediately")
	game.intel.data.claimed = game.clock.day*1440+960
	show_time(965)
	check(not notices.card.visible,"already claimed on late join")
	game.clock.day += 1
	show_time(450)
	check(notices.current=="general","next day's occurrence can announce again")
	# Two simultaneous events take turns. A cancelled opportunity cannot
	# appear later, and the general's departure must not discard the next one.
	notices.register("second","Second","Test","Camp",200,30,func(): return extra_start)
	extra_start = game.clock.day*1440+450
	show_time(450.5)
	check(notices.current=="general" and notices.waiting==["second"],"overlap queues")
	extra_start = -1
	show_time(451)
	check(notices.waiting.is_empty(),"withdrawal clears the queue")
	extra_start = game.clock.day*1440+451
	show_time(457,6)
	check(notices.current=="second" and notices.time_left.text=="0:24 LEFT","next banner retains its deadline")
	show_time(481)
	check(not notices.card.visible,"expired event removed even while showing")
	show_time(509.5)
	show_time(510)
	show_time(779.5)
	check(notices.current=="general","a late arrival can still see the last second")
	show_time(780)
	check(not notices.card.visible,"departure closes the notice without waiting six seconds")
	print("%d opportunity checks, %d failures" % [checks,failures])
	game.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
