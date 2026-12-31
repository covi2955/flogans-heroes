extends SceneTree
## Run via tests/network_lobby.sh. The observer attempts a bad password,
## returns to the menu, then watches the real guest fill the last slot.
const CAMP := "The Night Shift"
const PASSWORD := "soup-47"
var game
var lobby
var args := OS.get_cmdline_user_args()
var barrier

func _initialize():
	run.call_deferred()

func attach():
	game = current_scene
	game.host_save = false
	game.lobbies.lan.discovery_port = args[1].to_int()
	game.ui.nickname.text = args[0]
	lobby = game.ui.lobby

func run():
	var scene = load("res://camp.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	attach()
	if args[0]!="observer":
		barrier = preload("res://tests/peer_barrier.gd").new()
		barrier.name = "TestBarrier"
		game.add_child(barrier)
	if args[0]=="host":
		await host()
	else:
		await browse()

func fail(message:String):
	push_error(args[0]+" "+message)
	quit(1)

func until(condition:Callable,message:String,seconds:int=15) -> bool:
	var deadline := Time.get_ticks_msec()+seconds*1000
	while not condition.call():
		if Time.get_ticks_msec()>deadline:
			fail(message)
			return false
		await process_frame
	return true

func button(node:Control,caption:String) -> Button:
	for child in node.get_children():
		if child is Button and child.text==caption:
			return child
	return null

func host():
	game.ui.host_btn.pressed.emit()
	game.ui.new_camp.fields.wood.text = "23"
	game.ui.new_camp.start_button.pressed.emit()
	if not lobby.host.is_visible_in_tree():
		return fail("host setup did not open after new game rules")
	lobby.title.text = CAMP
	lobby.password.text = PASSWORD
	lobby.host_port.text = args[2]
	lobby.unlisted.pressed.emit()
	for i in 4:
		button(lobby.host,"−").pressed.emit()
	lobby.start.pressed.emit()
	if not game.active or not game.link.online or game.lobbies.capacity!=2:
		return fail("could not start a two-player LAN camp")
	game.ui.toggle_pause()
	var code:String = game.lobbies.invite
	if not game.lobbies.valid_invite(code) or not game.ui.sessions.text.contains(code) or not game.ui.invite.is_visible_in_tree():
		return fail("invite missing from Esc menu")
	game.ui.toggle_pause()
	print("INVITE ",code)
	if not await until(func(): return game.players.size()==2,"guest never joined",40):
		return
	for player in game.players.values():
		if player.state.name not in ["host","guest"]:
			return fail("admitted a guest with the wrong password")
	game.security.points = game.security.MEDIUM_AT
	game.security.apply()
	if not await until(func(): return FileAccess.file_exists(args[3]),"observer never saw the full room"):
		return
	print("PASS host")
	barrier.finish(1)

func lookup():
	lobby.query.text = args[2].to_lower()
	lobby.query.text_submitted.emit(lobby.query.text)

func listing(full:bool) -> bool:
	if lobby.rows.get_child_count()!=1:
		return false
	var row:Panel = lobby.rows.get_child(0)
	var labels := []
	for child in row.get_children():
		if child is Label:
			labels.append(child.text)
	var action := button(row,"FULL" if full else "PASSWORD")
	return action!=null and action.disabled==full and labels==[
		CAMP,"2 / 2" if full else "1 / 2","1","MEDIUM" if full else "LOW"
	]

func returned_to_menu() -> bool:
	return current_scene!=null and not is_instance_valid(game)

func browse():
	game.ui.join_btn.pressed.emit()
	await create_timer(0.45).timeout
	if not lobby.browser.is_visible_in_tree() or lobby.rows.get_child_count()!=0:
		return fail("private camp visible in the public list")
	lookup()
	if not await until(func(): return listing(false),"missing invite result or incorrect metadata"):
		return
	button(lobby.rows.get_child(0),"PASSWORD").pressed.emit()
	if not lobby.unlock.is_visible_in_tree() or not game.ui.address.text.is_empty():
		return fail("expected a password prompt without entering an IP")
	var prior_listing:Dictionary = lobby.selected.duplicate()
	lobby.key.text = "wrong" if args[0]=="observer" else PASSWORD
	lobby.key.text_submitted.emit(lobby.key.text)
	if args[0]=="observer":
		if not await until(returned_to_menu,"incorrect password did not return to menu"):
			return
		attach()
		if game.active or not game.ui.status.text.to_lower().contains("password"):
			return fail("missing password rejection")
		game.ui.join_btn.pressed.emit()
		lookup()
		if not await until(func(): return listing(false),"rejected guest consumed a slot"):
			return
		print("REJECTION_OK")
		if not await until(func(): return listing(true),"browser did not update to full with higher security",25):
			return
		# A stale result could be clicked before its refresh arrives. The host
		# must enforce capacity even if this client has a valid password.
		lobby._join(prior_listing,PASSWORD)
		if not await until(returned_to_menu,"host allowed a stale join after the last slot filled"):
			return
		if current_scene.active or not current_scene.ui.status.text.to_lower().contains("full"):
			return fail("missing capacity rejection")
		print("PASS observer")
		quit()
		return
	if not await until(func(): return game.active and game.players.size()==2 and game.security.tier==1,"guest never received the game update"):
		return
	if not game.link.online or game.me.state.name!="guest" or game.players[1].state.name!="host" or game.stock.wood!=23:
		return fail("wrong players or starting inventory after join")
	print("PASS guest")
	barrier.finish(1)
