extends SceneTree
## Verify the actual setup screens, including modal backtracking and validation.
var checks := 0
var failures := 0
func _initialize():
	run.call_deferred()

func check(ok:bool,description:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func escape(game):
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_ESCAPE
	game._input(event)

func run():
	var game = load("res://camp.tscn").instantiate()
	game.host_save = false
	game.save_path = "user://no_save_%d.save" % Time.get_ticks_usec()
	root.add_child(game)
	var ui = game.ui
	var panel = ui.lobby
	var directory = game.lobbies
	ui.resume.button_pressed = false
	game.link.deadline = Time.get_ticks_msec()+10000
	ui._process(0.0)
	check(ui.host_btn.disabled and ui.join_btn.disabled,"pending connection disables new starts")
	game.link.deadline = 0
	ui._process(0.0)
	check(not ui.host_btn.disabled and not ui.join_btn.disabled,"menu reactivates after connection attempt")
	directory.status_changed.emit("Connection failed")
	check(ui.status.text=="Connection failed","menu displays connection status after closing a panel")
	ui.join_btn.pressed.emit()
	check(panel.visible() and panel.browser.visible and not ui.menu.visible,"Find a Camp opens the browser")
	check(panel.scope=="lan","LAN is the initial tab")
	if not directory.internet_available:
		panel.browser.get_node("Internet").pressed.emit()
		check(not directory.internet_hint.is_empty() and panel.empty.text==directory.internet_hint,"show the specific online failure in the browser")
		check(panel.search.disabled and panel.refresh.disabled,"disable internet lookup when unavailable")
		panel.browser.get_node("Local").pressed.emit()
		check(not panel.search.disabled and not panel.refresh.disabled and panel.empty.text!=directory.internet_hint,"LAN is still usable")
	panel.query.text = "typo"
	panel.search.pressed.emit()
	check(panel.browser.get_node("Feedback").text.contains("eight"),"invalid code explains required format")
	panel.refresh.pressed.emit()
	check(panel.query.text.is_empty(),"Show All clears invite filter")
	panel.query.text = "ab2345cd"
	panel.query.text_submitted.emit(panel.query.text)
	check(panel.query.text=="AB2345CD","invites accept lowercase")
	var room := {"id":"af","name":"Camp 47","scope":"lan","address":"127.0.0.1","port":51234,"players":1,"capacity":4,"day":3,"security":"LOW","locked":true}
	directory.rooms_changed.emit([room])
	var button = panel.rows.get_child(0).get_child(-1)
	button.pressed.emit()
	check(panel.unlock.visible and panel.key.secret and game.link.deadline==0,"protected room asks for password before starting")
	panel.key.text = "private"
	room.day += 1
	directory.rooms_changed.emit([room])
	check(panel.key.text=="private","daily refresh preserves password entry")
	room.address = "10.0.0.4"
	directory.rooms_changed.emit([room])
	check(panel.key.text.is_empty() and not panel.unlock.visible,"changed endpoint discards password")
	room.players = room.capacity
	directory.rooms_changed.emit([room])
	check(panel.rows.get_child(0).get_child(-1).disabled,"full rooms cannot be joined")
	panel.use_ip.pressed.emit()
	check(panel.direct.visible and not directory.lan.is_processing(),"direct IP stops discovery")
	ui.address.text = "bad-ip"
	ui.address.text_submitted.emit(ui.address.text)
	check(panel.direct.visible and game.link.deadline==0,"invalid IP rejected before joining")
	escape(game)
	check(panel.browser.visible,"back from direct IP returns to the browser")
	escape(game)
	check(ui.menu.visible and not directory.lan.is_processing(),"back closes discovery")
	ui.host_btn.pressed.emit()
	ui.new_camp.fields.cash.text = "314"
	ui.new_camp.start_button.pressed.emit()
	check(panel.host.visible and not game.active,"host can edit visibility before starting")
	panel.host_port.text = str(directory.lan.discovery_port)
	panel.start.pressed.emit()
	check(panel.host.visible and not game.active,"LAN discovery port is reserved")
	panel.unlisted.pressed.emit()
	check(panel.private_room,"unlisted option takes effect")
	panel._adjust(-999)
	check(panel.capacity.text=="2","two slots minimum")
	panel._adjust(999)
	check(panel.capacity.text=="6","six slots maximum")
	if not directory.internet_available:
		panel.host.get_node("Internet").pressed.emit()
		check(panel.start.disabled and not panel.host_port.editable,"missing online setup cannot start an internet room")
	escape(game)
	check(ui.new_camp.visible() and ui.new_camp.fields.cash.text=="314","back preserves new camp rules")
	escape(game)
	check(ui.menu.visible and not game.active,"cancelling leaves game untouched")
	print("%d lobby panel checks, %d failures"%[checks,failures])
	game.queue_free()
	await create_timer(0.1).timeout
	quit(1 if failures else 0)
