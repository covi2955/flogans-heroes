extends SceneTree
## Exercise the setup screen through the same entry points as the main menu.

var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool, description:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func run():
	var game = load("res://camp.tscn").instantiate()
	game.host_save = false
	game.save_path = "user://new_camp_test_%d.save" % Time.get_ticks_usec()
	root.add_child(game)
	var ui = game.ui
	var setup = ui.new_camp
	ui.port.text = "27145"
	setup.open("join")
	check(not setup.visible() and ui.menu.visible,"joining players cannot set game rules")
	ui.resume.button_pressed = true
	ui.begin("solo")
	check(not setup.visible() and ui.menu.visible and not game.active,"continue never creates a new camp if the save is missing")
	ui.resume.button_pressed = false
	ui.host_btn.pressed.emit()
	check(setup.visible() and not ui.menu.visible and not game.active,"host waits for setup")
	check(setup.tool=="spoon" and setup.tool_buttons.spoon.button_pressed and setup.tip.text.contains("0%"),"only a spoon by default")
	var amounts := {"cash":0,"wood":0,"scrap":0,"bones":1,"booze":2,"klink_seconds":180}
	for key in amounts:
		check(setup.fields[key].text==str(amounts[key]),"default %s" % key)
	setup.tool_buttons.shovel.pressed.emit()
	setup.fields.cash.text = "155"
	setup.fields.klink_seconds.text = "90"
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	game._input(escape)
	check(ui.menu.visible and not setup.visible() and not game.active,"Escape returns to menu")
	check(game.stock.start_tool=="spoon" and game.stock.cash==0 and game.klink_seconds==180,"draft changes discarded")

	game.klink_seconds = 42
	ui.begin("solo")
	check(setup.visible() and setup.kind=="solo" and setup.fields.cash.text=="0","new solo draft")
	check(setup.fields.klink_seconds.text=="42","inspector override honored")
	setup.fields.cash.text = "-5"
	setup.fields.cash.text_submitted.emit("-5")
	setup.fields.klink_seconds.text = "0"
	setup.fields.klink_seconds.focus_exited.emit()
	check(setup.fields.cash.text=="0" and setup.fields.klink_seconds.text=="1","input lower bounds")
	setup.tool_buttons.pick.pressed.emit()
	setup._reset()
	check(setup.tool=="spoon" and setup.fields.klink_seconds.text=="42","reset restores defaults")
	var custom := {"cash":125,"wood":13,"scrap":11,"bones":0,"booze":0}
	for key in custom:
		setup.fields[key].text = str(custom[key])
	setup.fields.klink_seconds.text = "95"
	setup.tool_buttons.pick.pressed.emit()
	setup.start_button.pressed.emit()
	check(game.active and not setup.visible() and not ui.menu.visible,"start enters solo camp")
	check(game.stock.start_tool=="pick" and game.me.state.hands==["pick",""],"selected tool in left hand")
	check(game.klink_seconds==95,"custom Klink sentence")
	for key in custom:
		check(game.stock[key]==custom[key],"applied %s" % key)
	print("%d new camp checks, %d failures" % [checks,failures])
	game.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
