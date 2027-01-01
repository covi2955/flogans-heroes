extends "res://actions.gd"

const Actor = preload("res://actor.gd")
const Machine = preload("res://machine.gd")
const KEYS = {
	KEY_BRACKETLEFT:"timer_down",KEY_BRACKETRIGHT:"timer_up",KEY_L:"ride",KEY_P:"undress",KEY_N:"next_tune",KEY_Q:"drop_left",KEY_E:"drop_right",KEY_F:"use",KEY_X:"whistle",KEY_G:"scatter",
	KEY_U:"cover",KEY_C:"cycle_cover",KEY_9:"draw_bone",KEY_0:"draw_bottle",
	KEY_R:"climb",KEY_SPACE:"jump",KEY_1:"press",KEY_2:"still",KEY_3:"mill",
	KEY_J:"bin",KEY_Y:"wire_kind",KEY_K:"wire_cancel",
	KEY_H:"bench",KEY_T:"brace",KEY_8:"pick",KEY_B:"bulkhead",KEY_4:"shovel",KEY_5:"bottle",KEY_6:"radio",KEY_7:"antenna"
}
var factory_view = preload("res://factory_view.gd").new(self)
var lobbies = preload("res://lobbies.gd").new()
var ui = preload("res://ui.gd").new()
var music = preload("res://score.gd").new()
var band_audio = preload("res://band_audio.gd").new()
var sounds = preload("res://sounds.gd").new()
var comms = preload("res://comms.gd").new()
var graphics = preload("res://graphics.gd").new(self)
var cam = Camera3D.new()
var sun = DirectionalLight3D.new()
var env = Environment.new()
var lantern = OmniLight3D.new()
var hands
var me
var guard_models = []
var guard_labels := []
var backdrop = []
var yaw := 0.0
var tilt := 0.0
var t := 0.0
var steps := 0.0
var next_input := 0.0
var hiccup := 0.0
var quitting := false
var rng = RandomNumberGenerator.new()

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	link.name = "Link"
	add_child(link)
	add_child(lobbies)
	terrain = preload("res://terrain.gd").new()
	add_child(terrain)
	add_child(tunnels)
	add_child(balls)
	world = preload("res://world.gd").new()
	add_child(world)
	world.build()
	for system in tricks.values():
		add_child(system)
	patrol.setup(self)
	add_child(intel)
	add_child(rescues)
	add_child(sabotage)
	add_child(search)
	add_child(sounds)
	add_child(music)
	add_child(band_audio)
	add_child(comms)
	_lighting()
	add_child(cam)
	cam.current = true
	cam.near = 0.035
	cam.fov = 72
	cam.add_child(lantern)
	lantern.position = Vector3(0,0.35,-1.2)
	lantern.light_color = Color("ffdb99")
	lantern.omni_range = 8
	lantern.light_energy = 0
	hands = character(cam,"hands",0,Vector3.ZERO)
	hands.hide()
	_sync_guard_models()
	for side in [-1,1]:
		var merchant = character(self,"civilian",side+1,Vector3(9*side+1.65,0,-64))
		merchant.rotation.y = PI*0.83
		merchant.animate(0.02,0,false,0,false,"")
	_menu_cast()
	missions.register(ui.opportunities)
	add_child(ui)
	if get_tree().has_meta("reason"):
		ui.status.text = get_tree().get_meta("reason")
		get_tree().remove_meta("reason")

func _sync_guard_models():
	while guard_models.size()>patrol.guards.size():
		guard_models.pop_back().queue_free()
		guard_labels.pop_back()
	while guard_models.size()<patrol.guards.size():
		var g = patrol.guards[guard_models.size()]
		var a = character(self,"dog" if g.dog else "guard",guard_models.size(),g.pos)
		guard_models.append(a)
		var badge := Label3D.new()
		a.add_child(badge)
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.font_size = 42
		badge.outline_size = 13
		badge.pixel_size = 0.0035
		badge.position.y = 1.15 if g.dog else 2.34
		badge.hide()
		guard_labels.append(badge)

func character(parent,kind,index,pos):
	var actor = Actor.new()
	parent.add_child(actor)
	actor.position = pos
	actor.build(kind,index)
	return actor

func _menu_cast():
	cam.position = Vector3(-1,1.24,5)
	cam.look_at(Vector3(-1,1.12,0))
	cam.fov = 54
	for data in [["guard",Vector3(-0.61,0,1.90),-2.45],["pow",Vector3(1.08,0,1.62),2.62],["dog",Vector3(0.12,0,2.20),-2.86]]:
		var actor = character(self,data[0],0,data[1])
		actor.rotation.y = data[2]
		backdrop.append(actor)

func _lighting():
	add_child(sun)
	sun.rotation_degrees = Vector3(-46,-30,0)
	sun.light_color = Color("ffedcf")
	sun.shadow_bias = 0.05
	var environment = WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fdf4ed")
	_light_time(1.0)
	var cloud_mat = StandardMaterial3D.new()
	cloud_mat.albedo_color = Color("fff9e7")
	rng.seed = 26
	# Clouds share geometry and material, grouped by direction so the
	# renderer can reject whole groups outside the current view.
	var puff := SphereMesh.new()
	puff.radial_segments = 7
	puff.rings = 4
	puff.material = cloud_mat
	var quadrants := [[],[],[],[]]
	for i in 18:
		var pivot = Vector3(sin(i*2.4)*74, rng.randf_range(14,29), cos(i*2.4)*74)
		for j in 4:
			var at = pivot + Vector3(j*3,-absf(j-1.5)*1.3,0)
			quadrants[int(pivot.x>0)+2*int(pivot.z>0)].append(at)
	for positions in quadrants:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = puff
		batch.instance_count = positions.size()
		for i in positions.size():
			batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(10,2.3,6)),positions[i]))
		var clouds := MultiMeshInstance3D.new()
		clouds.multimesh = batch
		clouds.layers = graphics.SURFACE_MASK
		clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(clouds)

func _light_time(daylight:float):
	env.background_color = Color("223653").lerp(Color("8acae4"),daylight)
	env.ambient_light_energy = lerpf(0.28,0.48,daylight)
	env.ambient_light_color = Color("93b5ed").lerp(Color("fdf4ed"),daylight)
	sun.light_energy = lerpf(0.09,0.56,daylight)

func start(kind:String,settings:Dictionary={}):
	if link.deadline>0 or active:
		return
	var room:Dictionary = lobbies.selected
	var internet:bool = kind!="solo" and lobbies.scope=="internet"
	var address:String = ui.address.text.strip_edges()
	var port := int(ui.port.text)
	if kind=="join":
		if not room.is_empty():
			address = room.get("address","")
			port = room.get("port",Link.PORT)
		elif address.count(":")==1:
			ui.port.text = address.get_slice(":",1)
			port = int(ui.port.text)
			address = address.get_slice(":",0)
	if kind!="solo" and not internet and (port < 1024 or port > 65535):
		ui.status.text = "Choose a UDP port from 1024 to 65535."
		return
	ui.remember()
	link.nickname = Link.clean(ui.nickname.text)
	if kind=="join":
		if internet:
			lobbies.begin_internet(false,ui.code.text)
			return
		if not address.is_valid_ip_address():
			ui.status.text = "Enter the host’s numeric IP or IP:port."
			return
		ui.status.text = "Connecting to "+address+" …   Esc to cancel"
		if link.join(address,port,ui.code.text)!=OK:
			ui.status.text = "Could not connect. Check the IP and port."
		return
	if ui.resume.button_pressed and not load_game():
		ui.status.text = "Unable to read save. Uncheck Continue to start fresh."
		return
	if not ui.resume.button_pressed and not settings.is_empty():
		for key in ["cash","wood","scrap","bones","booze"]:
			stock[key] = clampi(settings.get(key,stock[key]),0,ui.new_camp.MAX_AMOUNT)
		if settings.get("tool") in ui.new_camp.TOOLS:
			stock.start_tool = settings.tool
			stock.pick_ready = settings.tool!="spoon"
		klink_seconds = maxi(1,settings.get("klink_seconds",klink_seconds))
	if internet:
		lobbies.begin_internet(true,ui.code.text)
		return
	if link.start_server(port,ui.code.text,kind=="solo",lobbies.capacity)!=OK:
		leave("Could not open UDP %d. Try another port."%port)
		return
	enter()
	if kind=="host":
		lobbies.advertise_lan()

var lan_choice := 0

func addresses():
	var local_ips = IP.get_local_addresses()
	var result = []
	for ip in local_ips:
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168.") or ip.begins_with("10."):
			result.push_front(ip)
		else:
			result.append(ip)
	if result.is_empty():
		result.append("127.0.0.1")
	return result

func lan_address():
	var options = addresses()
	return options[lan_choice % options.size()]+":"+str(link.port)

func enter():
	active = true
	if link.host:
		missions.plan()
	me = players[multiplayer.get_unique_id()]
	ui.mode = "game"
	ui.menu.hide()
	ui.hud.show()
	for actor in backdrop:
		actor.queue_free()
	backdrop.clear()
	cam.fov = 73
	hands.show()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	notice("Esc to share your invite. Hold Tab for controls." if link.host and link.online else "Hold Tab for controls or O for the district map.","whistle")

func leave(reason:String):
	if quitting:
		return
	quitting = true
	save_game()
	active = false
	get_tree().set_meta("reason",reason)
	_reload.call_deferred()

func _reload():
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	lobbies.shutdown()
	get_tree().reload_current_scene()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		ui.factory_ui.close()
		if ui.mode=="game":
			ui.toggle_pause()

func heard(id:int,data:PackedByteArray):
	if players.has(id):
		comms.receive(id,players[id],data)

func notice(line:String,sound:String):
	ui.notice(line)
	sounds.play(sound)

func _input(event):
	if active and ui.mode=="station":
		ui.factory_ui.handle(event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if ui.new_camp.visible():
			ui.new_camp.cancel()
		elif ui.lobby.visible():
			ui.lobby.cancel()
		elif ui.emote_menu.visible:
			ui.emote_menu.hide()
		elif link.deadline>0:
			leave("Connection cancelled.")
		elif active:
			ui.toggle_pause()
		return
	if not active or ui.mode!="game":
		return
	if event is InputEventMouseButton and ui.book.visible and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		ui.turn_page(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event is InputEventMouseMotion:
		yaw = wrapf(yaw-event.relative.x*0.0026,-PI,PI)
		tilt = clampf(tilt-event.relative.y*0.0026,-1.48,1.48)
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var hand := "left" if event.button_index==MOUSE_BUTTON_LEFT else "right"
		if not event.pressed:
			link.act(hand+"_stop")
		elif not ui.book.visible and not ui.intel_ui.brief.visible and not ui.emote_menu.visible and not ui.district.visible:
			me.yaw = yaw
			me.tilt = tilt
			link.act(hand)
	if event is InputEventKey and not event.echo:
		if event.physical_keycode==KEY_F and not event.pressed:
			link.act("fence_stop")
			return
		if event.physical_keycode==KEY_V and link.online:
			comms.talk(event.pressed)
		if not me.state.fence.is_empty():
			return
		if event.pressed and event.physical_keycode==KEY_Z and me.state.jail<=0 and not me.state.has("trick"):
			if me.state.emote!="":
				link.act("emote_stop")
			else:
				ui.emote_menu.visible = not ui.emote_menu.visible
			return
		if event.pressed and ui.emote_menu.visible:
			ui.emote_menu.hide()
			var index:int = event.physical_keycode-KEY_1
			if index>=0 and index<Casual.OPTIONS.size():
				link.act("emote_"+Casual.OPTIONS[index])
			return
		if event.pressed and event.physical_keycode==KEY_M and ui.economy_ui.card.visible:
			ui.economy_ui.toggle_catalogue(me)
			return
		if event.pressed and KEYS.has(event.physical_keycode):
			me.yaw = yaw
			me.tilt = tilt
			var key:String = KEYS[event.physical_keycode]
			if event.shift_pressed and key in ["timer_down","timer_up"]:
				key = "timer_more" if key=="timer_up" else "timer_less"
			var number:int = event.physical_keycode-KEY_0
			if (number in range(1,10) or key in ["use","bench","bin","wire_kind","wire_cancel"]) and (ui.book.visible or ui.intel_ui.brief.visible or ui.district.visible):
				return
			if key=="use" and not me.state.has("trick") and ui.factory_ui.open(me):
				return
			if number in range(1,10):
				var what := focus(me)
				var order:String = economy.shortcut(what,number,ui.economy_ui.music_page)
				if order!="":
					key = order
				elif ui.economy_ui.music_page and what=="shop":
					return
				elif key=="bottle" and what=="mess":
					key = "spare_spoon"
			link.act(key)

func _physics_process(dt):
	if not active or (ui.mode=="pause" and not link.online):
		return
	var axis = Vector2.ZERO
	if ui.mode=="game":
		axis = Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).limit_length()
	var run = Input.is_key_pressed(KEY_SHIFT)
	var sneak = Input.is_key_pressed(KEY_CTRL)
	next_input -= dt
	if link.host or next_input<=0:
		link.input_state(axis,yaw,tilt,run,sneak)
		next_input = 1.0/30
	if link.host:
		simulate(dt)
	else:
		set_move(multiplayer.get_unique_id(),axis,yaw,tilt,run,sneak)
		me.walk(dt,true)

func _process(dt):
	t += dt
	if not active:
		if not backdrop.is_empty():
			backdrop[0].animate(dt,0,fmod(t,7)<3.2,0,false,"")
			backdrop[1].animate(dt,0,false,0,false,"plank")
			backdrop[2].animate(dt,0,false,0,false,"bone")
		return
	band_audio.update(dt)
	if ui.mode=="pause" and not link.online:
		return
	_light_time(daylight())
	if not link.host:
		world.update_lights(clock.elapsed,night())
	_sync_guard_models()
	for p in players.values():
		p.render(dt,not link.host,band_audio.beat)
	for i in guard_models.size():
		var g = patrol.guards[i]
		var actor = guard_models[i]
		var feet = g.pos
		if g.get("bounce",0)>0:
			feet += Vector3.UP * sin(PI*minf(1,g.bounce/0.75))*0.92
		actor.position = actor.position.lerp(feet,minf(16*dt,1))
		var badge:Label3D = guard_labels[i]
		var level = patrol.level(g)
		var distance:float = feet.distance_to(me.position)
		badge.visible = distance<(7 if level==0 else 16) and g.pos.y>=-0.1 and me.state.jail<=0
		if badge.visible:
			var status:String = patrol.TITLES[level]
			if g.dog:
				status = {"kennel":"KENNEL","fetch":"WAITING","escort":"ON DUTY","return":"RETURNING"}.get(g.get("duty",""),status)
			elif g.has("musicians"):
				status = "DISTRACTED %d%%" % roundi(100*(1.0-band.attention(g)))
			elif g.get("fetching",false):
				status = "FETCHING DOG"
			badge.text = g.label+"  /  "+("BRIBED" if g.bribe>0 else status)
			badge.modulate = patrol.COLORS[level]
			badge.pixel_size = clampf(distance*0.00072,0.00195,0.011)
		if patrol.animate_blast(actor,g,dt):
			continue
		actor.rotation.y = lerp_angle(actor.rotation.y,g.yaw,minf(dt*8,1))
		actor.animate(dt,g.speed,g.shock>0,0,false,"bone" if g.dog and g.bribe>0 else "")
		if not g.dog:
			if g.chase=="whistle":
				actor.raid_pose("whistle",0.5*g.chase_time/patrol.WARNING_TIME)
			else:
				actor.raid_pose(g.phase,g.progress)
				if g.get("clapping",false):
					actor.clap_pose(band_audio.beat)
	patrol.render_effects(dt)
	tunnels.animate(dt)
	fence.render(dt)
	_show_machines(dt)
	factory_view.render(dt)
	inventory.update_view()
	world.update_harvest(stock.loot_at,clock.elapsed)
	sabotage.render()
	intel.update_view(dt)
	search.update_view(dt)
	rescues.render(dt)
	cam.fov = 73.0
	_view(dt)
	for system in tricks.values():
		system.render(dt)
	# Apply recoil after vehicle and periscope poses. Never feed it into aiming or movement.
	cam.rotation += patrol.fx.tremor
	graphics.update_visibility()
	balls.render(dt)
	ui.update(dt,me)

func _show_machines(dt):
	for cell in machine_views.keys():
		if not machines.has(cell) or machine_views[cell].kind!=machines[cell].kind:
			machine_views[cell].queue_free()
			machine_views.erase(cell)
	for cell in machines:
		if not machine_views.has(cell):
			var model = Machine.new()
			add_child(model)
			model.position = Vector3(cell)*3+Vector3(0,0,-1.01)
			model.build(machines[cell].kind)
			machine_views[cell] = model
		machine_views[cell].configure(machines[cell])
		machine_views[cell].animate(dt,machines[cell].get("running",false))

func _view(dt):
	var s = me.state
	var speed = Vector2(me.velocity.x,me.velocity.z).length()
	var wobble = s.drunk/45.0
	if speed>0.5 and me.is_on_floor():
		steps += speed*dt
		if steps>2.0:
			steps -= 2.0
			if not me.sneak:
				sounds.play("step")
	if wobble>0:
		hiccup -= dt
		if hiccup <= 0:
			hiccup = rng.randf_range(3.0,6.0)
			sounds.play("hiccup")
	var bob = -sin(PI*steps)*0.025 if speed>0.5 else 0.0
	cam.position = me.position+Vector3.UP*((1.18 if me.sneak else 1.61)+bob+0.06*wobble*sin(t*4))
	cam.position.y = me.ladder.camera_y(cam.position.y,dt)
	if not s.fence.is_empty():
		var crouch := smoothstep(0.0,0.32,s.fence.lift)*(1.0-smoothstep(0.78,1.0,s.fence.crossing))
		cam.position.y = lerpf(cam.position.y,me.position.y+0.94,crouch)
	cam.rotation = Vector3(tilt+0.07*wobble*sin(t*1.5),yaw+0.1*wobble*cos(t*1.7),0.15*wobble*sin(t*2.3))
	lantern.light_energy = 1.45 if me.position.y< -0.8 else (0.42 if night() else 0.0)
	if s.peeking:
		lantern.light_energy = 0.0
	if hands.uniform!=s.get("uniform",false):
		hands.free()
		hands = Actor.new()
		cam.add_child(hands)
		hands.build("hands",0,s.get("uniform",false))
	hands.visible = s.jail<=0 and not me.ladder.active()
	if not s.fence.is_empty():
		hands.animate_hands(dt,0.0,0.0,["",""],-1,"")
		hands.fence_pose(s.fence.lift,s.fence.crossing)
	else:
		hands.animate_hands(dt,speed,wobble,s.hands,s.excavation.get("slot",-1),s.emote)
	if s.play_slot>=0:
		hands.play_pose(s.hands[s.play_slot],band_audio.beat)
	elif s.emote!="":
		hands.emote_pose(s.emote,s.emote_time)
