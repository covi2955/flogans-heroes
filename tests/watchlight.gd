extends SceneTree
## Check that tower visibility, physical footprints, salvage and illumination
## change together, and that kennel doors connect to the patrol lane.
const World = preload("res://world.gd")
const NW := "tower_-1_-1"
const NE := "tower_1_-1"
const SE := "tower_1_1"
var world := World.new()
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func blocked(point:Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	query.shape.radius = 0.41
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY,point+Vector3.UP*0.48)
	return not world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func lit_count() -> int:
	var count := 0
	for lamp in world.find_children("*","SpotLight3D",true,false):
		if lamp.is_visible_in_tree():
			count += 1
	return count

func sweep():
	world.update_lights(0,false)
	check(lit_count()==0,"dark during the day")
	world.update_lights(0,true)
	check(lit_count()==2,"two night lights at low security")
	var head = world._towers[NE].lamp
	var light:SpotLight3D = head._spot
	var initial := light.global_basis
	world.update_lights(1.5,true)
	check(not initial.is_equal_approx(light.global_basis),"time moves the beam")
	var ray := -light.global_basis.z
	var player := light.global_position+ray*((light.global_position.y-1.5)/-ray.y)
	check(head.reaches(player) and world.in_spotlight(player),"clear cone illuminates a prisoner")
	check(not head.reaches(player+light.global_basis.x*7.0),"outside cone")
	check(not head.reaches(Vector3(player.x,-1,player.z)),"underground")
	var wall := world._solid(world,light.global_position.lerp(player,0.5),Vector3.ONE)
	await physics_frame
	check(not head.reaches(player),"intervening cover")
	wall.queue_free()
	await physics_frame
	world.update_lights(0,true)
	check(initial.is_equal_approx(light.global_basis),"replicated time restores angle")
	var under_roof := Vector3(12,1.5,-9)
	var vertical := PhysicsRayQueryParameters3D.create(under_roof+Vector3.UP*8,under_roof,World.Watchlight.ROOF_MASK)
	var space := world.get_world_3d().direct_space_state
	check(not space.intersect_ray(vertical).is_empty(),"roof blocks searchlights")
	vertical.collision_mask = 1
	check(space.intersect_ray(vertical).is_empty(),"roof adds no obstacle to movement")
	world.update_lights(1.5,false)
	check(not world.in_spotlight(player),"daylight switches off exposure")

func run():
	root.add_child(world)
	world.build()
	await physics_frame
	await physics_frame
	var site := Vector3(-21,0,-15)
	check(world.props.has_all([NE,"tower_-1_1"]) and not world.props.has(NW) and not world.props.has(SE),"two salvage targets")
	check(not blocked(site),"empty foundation is passable")
	for x in [-5,-3,-1]:
		check(not blocked(Vector3(x,0,15)) and not blocked(Vector3(x,0,14)),"clear kennel doorway")
		check(blocked(Vector3(x,0,17)),"kennel back wall")
	await sweep()
	check(not world.set_security(1,{NW:true}) and not world.props.has(NW),"postpone construction on occupied site")
	check(world.set_security(1) and world.props.has(NW),"build after site clears")
	check(blocked(site),"new tower immediately blocks route")
	check(not world.set_security(1,{NW:true}) and blocked(site),"existing tower unaffected")
	world.set_security(2)
	world.update_lights(5.0,true)
	check(lit_count()==4 and world.props.has(SE),"high security activates four towers")
	world.set_damage(NW,world.props[NW].max)
	check(lit_count()==3 and not blocked(site),"wreck loses beam and collision")
	world.set_security(0)
	world.set_security(2)
	world.update_lights(9.0,true)
	check(lit_count()==3 and not blocked(site),"reapplying roster cannot repair wreck")
	world.queue_free()
	await process_frame
	print("%d watchlight checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
