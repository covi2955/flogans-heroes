extends RefCounted
## Network choices are drafts until a host starts or a guest confirms a room.
## Keep the invite (a directory filter) separate from the secret sent at join.

var ui
var directory
var host:Panel
var browser:Panel
var direct:Panel
var view:Control
var page:Panel
var scope := "lan"
var from_browser := false

var rules := {}
var title:LineEdit
var password:LineEdit
var host_port:LineEdit
var capacity:Label
var visibility:Label
var start:Button
var private_room := false
var listed:Button
var unlisted:Button

var query:LineEdit
var refresh:Button
var search:Button
var rows:VBoxContainer
var empty:Label
var use_ip:Button
var unlock:Control
var key:LineEdit
var selected := {}
var filter := ""

func setup(menu_ui):
	ui = menu_ui
	directory = ui.game.lobbies
	view = ui.layer()
	view.hide()
	host = _card("HOST A CAMP",520)
	_host_controls()
	browser = _card("FIND A CAMP",732)
	_browser_controls()
	direct = _card("DIRECT IP",520)
	_direct_controls()
	for action in [start,refresh,search]+ui.start_buttons:
		_disabled_style(action)
	directory.rooms_changed.connect(_rooms)
	directory.status_changed.connect(_status)

func _card(heading:String,width:int) -> Panel:
	var card:Panel = ui.panel(view,44,-322,width,644,Color("102a35fa"),0,0.5)
	card.hide()
	ui.label(card,"FLOGAN’S HEROES     /     CO-OP",29,19,365,25,14,ui.MINT,true)
	ui.label(card,heading,26,42,width-50,58,40,ui.GOLD,true)
	var feedback:Label = ui.label(card,"",29,485,width-58,72,16)
	feedback.name = "Feedback"
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.button(card,"BACK",28,565,142,50,cancel,ui.PAPER)
	return card

func _scope_buttons(card:Panel,x:int,y:int,w:int):
	ui.button(card,"LAN",x,y,w,40,_switch.bind("lan")).name = "Local"
	ui.button(card,"INTERNET",x+w+10,y,w,40,_switch.bind("internet")).name = "Internet"

func _host_controls():
	_scope_buttons(host,28,112,227)
	ui.label(host,"CAMP NAME",29,170,280,25,14,ui.MINT,true)
	title = ui.field(host,"",28,198,282,28)
	title.select_all_on_focus = true
	ui.label(host,"PLAYERS  /  TOTAL",329,170,165,25,14,ui.MINT,true)
	ui.button(host,"−",328,198,44,40,_adjust.bind(-1),ui.PAPER)
	capacity = ui.label(host,"6",372,198,76,40,21,ui.PAPER,true,HORIZONTAL_ALIGNMENT_CENTER)
	ui.button(host,"+",448,198,44,40,_adjust.bind(1),ui.PAPER)
	ui.label(host,"VISIBILITY",29,254,300,25,14,ui.MINT,true)
	listed = ui.button(host,"PUBLIC",28,283,227,40,_visibility.bind(false))
	unlisted = ui.button(host,"PRIVATE",265,283,227,40,_visibility.bind(true))
	visibility = ui.label(host,"",29,326,462,54,16)
	visibility.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.label(host,"PASSWORD   /   OPTIONAL",29,390,312,25,14,ui.MINT,true)
	password = ui.field(host,"",28,419,302,20)
	password.placeholder_text = "Use a game-only password"
	password.secret = true
	ui.label(host,"UDP PORT",350,390,142,25,14,ui.MINT,true)
	host_port = ui.field(host,"",348,419,144,5)
	host_port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	ui.panel(host,28,479,464,2,Color("30515a"))
	start = ui.button(host,"HOST CAMP",182,565,310,50,_host)

func _browser_controls():
	_scope_buttons(browser,400,48,147)
	ui.label(browser,"INVITE CODE",29,107,220,25,14,ui.MINT,true)
	query = ui.field(browser,"",28,136,252,directory.INVITE_SIZE)
	query.placeholder_text = "From your host"
	query.text_submitted.connect(_search.unbind(1))
	search = ui.button(browser,"LOOK UP",291,136,157,40,_search,ui.MINT)
	refresh = ui.button(browser,"REFRESH",520,136,184,40,_refresh,ui.PAPER)
	ui.panel(browser,28,193,676,2,Color("30515a"))
	for column in [["CAMP",40,233],["PLAYERS",278,90],["DAY",378,65],["SECURITY",453,106],["STATUS",572,112]]:
		ui.label(browser,column[0],column[1],199,column[2],28,14,ui.MINT,true)
	var scroll:ScrollContainer = ui.rect(browser,ScrollContainer.new(),28,232,676,246)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",6)
	scroll.add_child(rows)
	empty = ui.label(browser,"",54,279,624,116,18,ui.PAPER,false,HORIZONTAL_ALIGNMENT_CENTER)
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.panel(browser,28,485,676,2,Color("30515a"))
	use_ip = ui.button(browser,"DIRECT IP",520,565,184,50,open_direct,ui.PAPER)
	unlock = ui.rect(browser,Control.new(),196,565,508,50)
	key = ui.field(unlock,"",0,5,306,20)
	key.secret = true
	key.placeholder_text = "Camp password"
	key.text_submitted.connect(_confirm.unbind(1))
	ui.button(unlock,"JOIN CAMP",324,0,184,50,_confirm)

func _direct_controls():
	var info:Label = ui.label(direct,"Ask your host to press Esc and copy their IP. On another network, use a shared VPN or the host’s public IP with UDP forwarding.",29,109,462,100,17)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.label(direct,"HOST ADDRESS",29,235,286,25,14,ui.MINT,true)
	ui.address = ui.field(direct,ui.settings.get_value("net","ip",""),28,264,302,64)
	ui.address.placeholder_text = "IP or IP:port"
	ui.address.text_submitted.connect(_connect_ip.unbind(1))
	ui.label(direct,"UDP PORT",350,235,142,25,14,ui.MINT,true)
	ui.port = ui.field(direct,ui.settings.get_value("net","port","27145"),348,264,144,5)
	ui.port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	ui.label(direct,"PASSWORD   /   IF REQUIRED",29,336,425,25,14,ui.MINT,true)
	ui.code = ui.field(direct,"",28,365,464,20)
	ui.code.secret = true
	ui.code.placeholder_text = "Leave blank for an open camp"
	ui.code.text_submitted.connect(_connect_ip.unbind(1))
	ui.panel(direct,28,479,464,2,Color("30515a"))
	ui.button(direct,"JOIN CAMP",182,565,310,50,_connect_ip,ui.MINT)

func visible() -> bool:
	return view.visible

func _show(card:Panel):
	ui.menu.hide()
	view.show()
	page = card
	for panel in [host,browser,direct]:
		panel.visible = panel==card

func _close():
	view.hide()
	ui.menu.show()
	if page==browser:
		directory.stop_browsing()
	_prompt({})

func cancel():
	if page==browser and not selected.is_empty():
		_prompt({})
		_summary()
		return
	_close()
	if page==host and not rules.is_empty():
		ui.menu.hide()
		ui.new_camp.view.show()
	elif page==direct and from_browser:
		open_browser()

func open_host(settings:Dictionary={}):
	if ui.game.active or ui.game.link.deadline>0:
		return
	rules = settings
	host_port.text = ui.port.text
	if title.text.is_empty():
		title.text = "%s’s Camp" % ui.game.Link.clean(ui.nickname.text)
	_show(host)
	_switch(scope)

func open_browser():
	if ui.game.active or ui.game.link.deadline>0:
		return
	_show(browser)
	_switch(scope)

func open_direct():
	if ui.game.active or ui.game.link.deadline>0:
		return
	from_browser = visible() and page==browser
	if from_browser:
		_close()
	_show(direct)
	ui.code.clear()
	_status("Join only trusted hosts. Direct IP traffic is unencrypted. Use the same game version as your host.")
	ui.address.grab_focus()

func _status(message:String):
	if visible():
		page.get_node("Feedback").text = message
	elif ui.menu.visible:
		ui.status.text = message

func _disabled_style(button:Button):
	button.add_theme_stylebox_override("disabled",ui.style(Color("30515a"),6))
	button.add_theme_color_override("font_disabled_color",Color("c2d2d4"))

func _highlight(button:Button,active:bool):
	var tint:Color = ui.MINT if active else Color("73989c")
	button.add_theme_stylebox_override("normal",ui.style(tint,6))
	for state in ["focus","hover"]:
		button.add_theme_stylebox_override(state,ui.style(tint.lightened(0.15),6))

func _switch(network:String):
	scope = network
	_highlight(page.get_node("Local"),scope=="lan")
	_highlight(page.get_node("Internet"),scope=="internet")
	if page==browser:
		query.editable = scope=="lan" or directory.internet_available
		search.disabled = not query.editable
		refresh.disabled = not query.editable
		_refresh()
		return
	host_port.editable = scope=="lan"
	host_port.modulate.a = 1.0 if host_port.editable else 0.35
	_visibility(private_room)
	start.disabled = scope=="internet" and not directory.internet_available
	if start.disabled:
		_status(directory.internet_hint)
	elif scope=="internet":
		_status("Press Esc in camp to copy the invite code. Stay in game while friends play.")
	else:
		_status("Use a trusted network. LAN traffic is unencrypted. Press Esc in camp to copy your code or IP.")

func _adjust(delta:int):
	capacity.text = str(clampi(capacity.text.to_int()+delta,2,6))

func _visibility(hidden:bool):
	private_room = hidden
	_highlight(listed,not hidden)
	_highlight(unlisted,hidden)
	if hidden:
		visibility.text = "Hidden from the list. Share the invite code with friends. Set a password to restrict access."
	elif scope=="internet":
		visibility.text = "Anyone browsing internet camps can find yours."
	else:
		visibility.text = "Anyone on your local network can find your camp."

func _host():
	if start.disabled:
		return
	if directory.clean_title(title.text).is_empty():
		_status("Give your camp a name.")
		return
	if scope=="lan":
		if not _valid_port(host_port.text):
			return
		if host_port.text.to_int()==directory.lan.discovery_port:
			_status("Port %d is reserved for camp discovery. Use 27145 or another game port." % directory.lan.discovery_port)
			return
		ui.port.text = host_port.text
	ui.code.text = password.text
	directory.configure_host(scope,title.text,capacity.text.to_int(),private_room)
	_close()
	ui.game.start("host",rules)

func _valid_port(value:String) -> bool:
	if value.is_valid_int() and value.to_int()>=1024 and value.to_int()<=65535:
		return true
	_status("Choose a UDP port from 1024 to 65535.")
	return false

func _connect_ip():
	var address:String = ui.address.text.strip_edges()
	var port:String = ui.port.text
	if address.count(":")==1:
		port = address.get_slice(":",1)
		address = address.get_slice(":",0)
	if not address.is_valid_ip_address():
		_status("Enter a numeric address such as 192.168.1.10 or 192.168.1.10:27145.")
		return
	if not _valid_port(port):
		return
	directory.select_room({})
	_close()
	ui.game.start("join")

func _refresh():
	query.clear()
	_search()

func _search():
	filter = query.text.strip_edges().to_upper()
	query.text = filter
	refresh.text = "REFRESH" if filter.is_empty() else "SHOW ALL"
	_prompt({})
	directory.stop_browsing()
	_rooms([])
	if scope=="internet" and not directory.internet_available:
		empty.text = directory.internet_hint
		_status("You can still join a camp using LAN or Direct IP.")
		return
	directory.browse(scope,filter)

func _rooms(rooms:Array):
	if page!=browser or not visible():
		return
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	empty.visible = rooms.is_empty()
	if not filter.is_empty():
		empty.text = "No camp found for this code. Check the code and network."
	elif scope=="lan":
		empty.text = "No public camps found yet.\nMake sure the host is on the same network."
	else:
		empty.text = "No public camps found. Try a friend’s invite code."
	var keep_prompt := false
	for room in rooms:
		var row := Panel.new()
		row.custom_minimum_size = Vector2(656,56)
		row.add_theme_stylebox_override("panel",ui.style(Color("23444f"),7))
		rows.add_child(row)
		var camp:Label = ui.label(row,room.name,12,0,225,56,17,ui.PAPER,true)
		camp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		camp.tooltip_text = room.name
		ui.label(row,"%d / %d" % [room.players,room.capacity],250,0,90,56,17)
		ui.label(row,str(room.day),350,0,65,56,17)
		ui.label(row,room.security,425,0,106,56,16)
		var full:bool = room.players>=room.capacity
		var caption := "FULL" if full else ("PASSWORD" if room.locked else "JOIN")
		var action:Button = ui.button(row,caption,531,8,116,40,_choose.bind(room),ui.PAPER if room.locked else ui.MINT)
		action.add_theme_font_size_override("font_size",15)
		action.disabled = full
		if full:
			_disabled_style(action)
		# A day or player count change should not cancel password entry.
		if not full and room.locked and _same_host(room):
			selected = room.duplicate()
			keep_prompt = true
	if not keep_prompt:
		_prompt({})
		_summary()

func _same_host(room:Dictionary) -> bool:
	if selected.is_empty():
		return false
	for field in ["id","name","scope","address","port"]:
		if room.get(field)!=selected.get(field):
			return false
	return true

func _summary():
	if filter.is_empty():
		_status("Enter an invite code to find a private camp. Hosts can share a code from the Esc menu.")
	else:
		_status("Showing matches for %s. Choose Show All to return to public camps." % filter)

func _prompt(room:Dictionary):
	selected = room.duplicate()
	key.clear()
	unlock.visible = not room.is_empty()
	use_ip.visible = not unlock.visible
	if unlock.visible:
		_status("Enter the password for %s." % room.name)
		key.grab_focus()

func _choose(room:Dictionary):
	_prompt(room if room.locked else {})
	if not room.locked:
		_join(room,"")

func _confirm():
	if selected.is_empty():
		return
	if key.text.is_empty():
		_status("Ask the host for the camp password, then enter it below.")
		key.grab_focus()
		return
	_join(selected,key.text)

func _join(room:Dictionary,secret:String):
	ui.code.text = secret
	_close()
	directory.select_room(room)
	ui.game.start("join")
