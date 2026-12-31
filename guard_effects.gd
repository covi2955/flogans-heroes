extends RefCounted
## Peer-local presentation. No hit or distraction is decided by an animation.
const Gear = preload("res://gear.gd")
const Blast = preload("res://demolition_blast.gd")
const STEP := 0.05
const FUSE := 2.5
const REACTION_TIME := 2.4
var _star_mesh: ArrayMesh
var _events := {}
var tremor := Vector3.ZERO

static func delay(event:Dictionary) -> float:
	if event.kind=="demolition":
		return 0.0
	return FUSE if event.kind=="charge" else 0.10

static func duration(event:Dictionary) -> float:
	if event.kind=="demolition":
		return Blast.LIFETIME
	return 0.84 if event.kind=="charge" else 0.23

# Find the newest demolition whose pressure wave has actually reached this
# officer. Both the host and a newly connected peer have the same event clock.
static func reaction(clock:Dictionary,g:Dictionary) -> Dictionary:
	if g.dog or g.get("dizzy",0.)>0 or g.phase=="recover" or not clock.has("antics"):
		return {}
	var events:Array = clock.antics
	for i in range(events.size()-1,-1,-1):
		var event:Dictionary = events[i]
		if event.kind!="demolition":
			continue
		var delta:Vector3 = event.path[0]-g.pos
		var age:float = event.age-delta.length()/Blast.WAVE_SPEED
		if age>=0. and age<REACTION_TIME:
			var yaw:float = g.yaw if delta.x==0 and delta.z==0 else atan2(-delta.x,-delta.z)
			return {"yaw":yaw,"age":age}
	return {}

func _star(parent:Node3D) -> MeshInstance3D:
	if not _star_mesh:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 10:
			var a := Vector2.UP.rotated(PI*i/5.0)*(0.125 if i%2==0 else 0.06)
			var b := Vector2.UP.rotated(PI*(i+1)/5.0)*(0.125 if i%2!=0 else 0.06)
			surface.set_color(Color("ffe947") if i%2==0 else Color("ffbd18"))
			surface.add_vertex(Vector3(0,0,0.01))
			surface.add_vertex(Vector3(b.x,b.y,0))
			surface.add_vertex(Vector3(a.x,a.y,0))
			for point in [a,b,b*1.16,a,b*1.16,a*1.16]:
				surface.set_color(Color("9a4819"))
				surface.add_vertex(Vector3(point.x,point.y,0))
		_star_mesh = surface.commit()
		var paint := StandardMaterial3D.new()
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.billboard_keep_scale = true
		_star_mesh.surface_set_material(0,paint)
	var star := MeshInstance3D.new()
	star.mesh = _star_mesh
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(star)
	return star

# The regular walk pose resets these joint angles each frame. Fold at the
# hips, splay the arms, kick once on landing, then sway back to standing.
func pose(model:Node3D,g:Dictionary,dt:float,total:float):
	var ring := model.get_node_or_null("Dizzy") as Node3D
	if g.get("dizzy",0.0)<=0:
		if ring:
			ring.hide()
		if g.phase=="recover":
			model.raid_pose("retreat",g.progress)
		return
	if not ring:
		ring = Node3D.new()
		ring.name = "Dizzy"
		model.add_child(ring)
		for i in 4:
			_star(ring)
	var age:float = total-g.dizzy
	# Interpolate between the host's 15 Hz samples.
	var elapsed := clampf(ring.get_meta("elapsed",age)+dt,age,age+0.075)
	ring.set_meta("elapsed",elapsed)
	var down := smoothstep(0.09,0.51,elapsed)*smoothstep(0.0,0.72,total-elapsed)
	var wobble := sin(elapsed*9.0)
	var kick := sin(PI*clampf((elapsed-0.36)/0.39,0,1))
	var body:Node3D = model.get_node("Root")
	var head:Node3D = body.get_node("Head")
	body.position.y = lerpf(body.position.y,0.21+kick*0.065,down)
	body.rotation = body.rotation.lerp(Vector3(1.45,0,0.05*wobble),down)
	head.rotation = head.rotation.lerp(Vector3(-0.12,0.12*wobble,0.07*sin(5*elapsed)),down)
	for i in 2:
		var leg:Node3D = model.get_node("Hip%d"%i)
		var knee:Node3D = leg.get_node("Knee")
		var boot:Node3D = knee.get_node("Boot")
		var arm:Node3D = body.get_node("Arm%d"%i)
		var elbow:Node3D = arm.get_node("Elbow")
		var eye:Node3D = head.get_node("Eye%d"%i)
		leg.position.y = body.position.y
		leg.rotation.x = lerpf(leg.rotation.x,1.64+0.18*i+kick*0.57,down)
		knee.rotation.x = lerpf(knee.rotation.x,-0.36-0.36*i,down)
		boot.rotation.x = lerpf(boot.rotation.x,0.12+kick*0.4,down)
		arm.rotation = arm.rotation.lerp(Vector3(0.2,0,(2*i-1)*(0.86+kick*0.4)),down)
		elbow.rotation.x = lerpf(elbow.rotation.x,0.4+0.15*i,down)
		eye.scale.y = lerpf(eye.scale.y,0.18,down)
	ring.show()
	ring.position = body.transform*head.position+Vector3.UP*0.7
	for i in 4:
		var star := ring.get_child(i) as Node3D
		var angle := elapsed*4.0+i*PI/2
		star.position = Vector3(0.41*cos(angle),0.08*sin(angle*1.5),0.41*sin(angle))
		star.scale = Vector3.ONE*(0.81+0.2*cos(angle))*smoothstep(0,0.3,total-elapsed)

func _spawn(game,event:Dictionary) -> Node3D:
	if event.kind=="demolition":
		var blast := Blast.new()
		game.add_child(blast)
		blast.position = event.path[0]
		return blast
	var effect := Node3D.new()
	game.add_child(effect)
	var prop := Node3D.new()
	effect.add_child(prop)
	var gear = Gear.new()
	if event.kind=="charge":
		gear.equipment(prop,"charge")
	else:
		gear.bulb(prop,Vector3.ZERO,Vector3.ONE*0.14,Color("ff7b40"))
	for i in 12:
		if i%2==0:
			_star(effect)
		else:
			var puff := Node3D.new()
			effect.add_child(puff)
			gear.bulb(puff,Vector3.ZERO,Vector3.ONE*0.65,Color("fff2c6") if i%4==1 else Color("ffc077"))
	gear.finish()
	return effect

func _animate(effect:Node3D,event:Dictionary,age:float):
	var path:PackedVector3Array = event.path
	var delay_time := delay(event)
	var charge:bool = event.kind=="charge"
	var step := minf(age/(STEP if charge else delay_time),path.size()-1)
	var part := floori(step)
	var prop := effect.get_child(0) as Node3D
	effect.position = path[part].lerp(path[mini(part+1,path.size()-1)],step-part)
	prop.visible = age<delay_time
	prop.rotation.x = step*0.53
	if charge:
		prop.scale = Vector3.ONE*(1.0+0.25*absf(sin(age*16)))
	var phase := clampf((age-delay_time)/duration(event),0,1)
	for i in 12:
		var piece := effect.get_child(i+1) as Node3D
		piece.visible = phase>0 and phase<1
		if not piece.visible:
			continue
		var angle := i*TAU/12.0
		var size := 1.0 if charge else 0.32
		var spread := (1.0-pow(1.0-phase,3))*(1.85 if i%2==0 else 0.9)
		piece.position = Vector3(cos(angle)*spread,(0.36+0.09*(i%5))*sin(phase*PI)+1.2*phase,sin(angle)*spread)*size
		piece.scale = Vector3.ONE*size*(1.0-smoothstep(0.45,1.0,phase))*(1.2 if i%2 else 1.65)

func has_blast() -> bool:
	return _events.values().any(func(effect):return effect is Blast)

func render(game,dt:float):
	tremor = Vector3.ZERO
	var alive := {}
	for event in game.clock.get("antics",[]):
		var id:int = event.id
		alive[id] = true
		if not _events.has(id):
			_events[id] = _spawn(game,event)
		var effect:Node3D = _events[id]
		var age := clampf(effect.get_meta("age",event.age)+dt,event.age,event.age+0.075)
		effect.set_meta("age",age)
		if effect is Blast:
			var impulse:Vector3 = effect.sample(age,game)
			# Keep overlapping blasts bounded to the strongest local shake.
			if impulse.length_squared()>tremor.length_squared():
				tremor = impulse
		else:
			_animate(effect,event,age)
	for id in _events.keys():
		if not alive.has(id):
			_events[id].queue_free()
			_events.erase(id)
