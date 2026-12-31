extends CharacterBody3D

const Actor = preload("res://actor.gd")
var ladder = preload("res://ladder.gd").new(self)
var model
var costume_id := 0
var tag:Label3D
var axis := Vector2.ZERO
var yaw := 0.0
var tilt := 0.0
var run := false
var sneak := false
var input_age := 0.0
var target := Vector3.ZERO
var correction := Vector3.ZERO
var local := false
var state := {
	"name":"", "drunk":0.0, "jail":0.0, "duty":0.0, "present":false,
	"busy":0.0, "hands":["spoon",""], "alarm":0.0, "talk":0.0, "seen":false,
	"play_slot":-1, "tune":0, "fence":{}, "brace":0.0, "heat":0.0, "dirt":0, "excavation":{},
	"ladder":Vector3i.ZERO, "ladder_exit":Vector3.ZERO, "ladder_hold":false, "peeking":false,
	"exposure":0.0, "task":"", "finish":0.0,
	"emote":"", "emote_time":0.0, "noticed":false,
	"capture":0.0, "fade":0.0, "wanted":false
}

func build(id:int, label:String, mine:bool):
	state.name = label
	local = mine
	collision_layer = 2
	collision_mask = 1|4
	var shape = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.32
	shape.shape.height = 1.78
	shape.position.y = 0.9
	add_child(shape)
	if not local:
		model = Actor.new()
		add_child(model)
		costume_id = id % 6
		model.build("pow",costume_id)
		tag = Label3D.new()
		tag.position.y = 2.32
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 42
		tag.outline_size = 12
		tag.pixel_size = 0.003
		tag.visibility_range_end = 16
		add_child(tag)

func warp(pos:Vector3,keep_state:=false):
	if not keep_state:
		state.fence = {}
		ladder.reset()
	position = pos
	target = pos
	correction = Vector3.ZERO
	velocity = Vector3.ZERO
	axis = Vector2.ZERO

func walk(dt:float,predict:bool=false):
	input_age += dt
	if state.has("trick"):
		if predict:
			position = position.lerp(target,minf(dt*24.0,1.0))
		return
	if not state.fence.is_empty():
		# Local prediction must not collide with the closed fence while the
		# host is carrying the pawn through it.
		if predict:
			position = position.lerp(target,minf(dt*24.0,1.0))
		velocity = Vector3.ZERO
		return
	if state.capture>0:
		velocity = Vector3.ZERO
		return
	var wish = Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw)
	if input_age > 0.35:
		wish = Vector3.ZERO
	if state.jail<=0 and ladder.walk(dt,wish,predict):
		return
	var wobble = state.drunk / 45.0
	wish = wish.rotated(Vector3.UP,wobble * sin(Time.get_ticks_msec() * 0.004) * 0.72)
	var speed = 2.1 if sneak else (6.5 if run else 4.25)
	if state.dirt >= 5:
		speed *= 0.8
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	velocity.y = maxf(velocity.y - 18.0 * dt,-18.0)
	if predict:
		var step = correction * minf(dt * 8,1)
		velocity += step / dt
		correction -= step
	move_and_slide()

func sync_pose(pos:Vector3,angle:float,v:Vector3):
	target = pos
	if position.distance_to(pos) > 1.65:
		warp(pos,true)
	if local:
		correction = pos - position
		if not ladder.active() and state.fence.is_empty() and not state.has("trick"):
			correction.y = 0
			if absf(pos.y-position.y) > 0.45:
				position.y = pos.y
		else:
			correction.x = 0
			correction.z = 0
	else:
		yaw = angle
		velocity = v

func render(dt:float,interpolate:bool,beat:=0.0):
	if local:
		return
	if model.uniform!=state.get("uniform",false) or model.mustache!=state.get("mustache",false):
		var facing_before:float = model.rotation.y
		model.free()
		model = Actor.new()
		add_child(model)
		model.build("pow",costume_id,state.get("uniform",false),state.get("mustache",false))
		model.rotation.y = facing_before
	model.visible = state.fade<1.0
	if interpolate:
		position = position.lerp(target, minf(dt * 17,1))
	var facing = -PI/2 if ladder.active() and not state.peeking else yaw
	if not state.fence.is_empty():
		var dir:Vector3 = state.fence.direction
		facing = atan2(-dir.x,-dir.z)
	model.rotation.y = lerp_angle(model.rotation.y,facing,minf(dt * 20,1))
	model.scale.y = 0.77 if sneak and state.emote=="" and not ladder.active() else 1.0
	if not state.fence.is_empty():
		model.scale.y = 1.0
		model.animate_hands(dt,0,0.0,["",""],-1,"")
		model.fence_pose(state.fence.lift,state.fence.crossing)
	elif ladder.active():
		model.animate(dt,velocity.length(),false,state.drunk/45.0,false,"")
	else:
		model.animate_hands(dt,velocity.length(),state.drunk/45.0,state.hands,state.excavation.get("slot",-1),state.emote)
	if state.play_slot>=0:
		model.play_pose(state.hands[state.play_slot],beat)
	elif state.emote!="":
		model.emote_pose(state.emote,state.emote_time)
	ladder.pose(dt)
	model.fade_model(state.fade)
	tag.modulate.a = 1.0-state.fade
	tag.outline_modulate.a = 1.0-state.fade
	tag.visible = not state.peeking
	tag.text = ("♪ " if state.talk > 0 or state.play_slot>=0 else "") + state.name
