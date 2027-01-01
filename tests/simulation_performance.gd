extends SceneTree
## Check the two fast paths against the original full scans and wire format.
## Timings are diagnostic only. No machine-dependent cutoff is used.
const Link = preload("res://link.gd")
var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,description:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func check_grid(game):
	var nav = game.patrol
	var start := Time.get_ticks_usec()
	nav.build_grid()
	var built := Time.get_ticks_usec()
	var shape := SphereShape3D.new()
	shape.radius = nav.WALK_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var space:PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var mismatches := 0
	for x in range(-nav.EDGE,nav.EDGE+1):
		for z in range(-nav.EDGE,nav.EDGE+1):
			query.transform = Transform3D(Basis.IDENTITY,Vector3(x,nav.WALK_HEIGHT,z))
			var blocked := not space.intersect_shape(query,1).is_empty()
			if blocked!=nav.grid.is_point_solid(Vector2i(x,z)):
				mismatches += 1
	print("Patrol grid %d us, exhaustive reference %d us" % [built-start,Time.get_ticks_usec()-built])
	check(mismatches==0,"%d mismatches in patrol obstacle grid" % mismatches)

func deliver(stream,number:int,chunks:Array) -> Dictionary:
	var state := {}
	for index in range(chunks.size()-1,-1,-1):
		state = stream.accept(number,index,chunks.size(),chunks[index],true)
	return state

func check_factory(link):
	var stream := Link.SnapshotStream.new()
	var jobs := {}
	var links := [{"item":"goods","phase":0.1}]
	for i in 300:
		jobs[Vector3i(i,-1,0)] = {"kind":"bin","input":{"dirt":i}}
	var state := {"jobs":jobs,"links":links}
	var original:Array = link._factory_update(jobs,links)
	check(original.size()>1 and original==Link.SnapshotStream.encode(state),"wire format matches the original encoder")
	check(deliver(stream,1,original)==state,"reverse-order factory transfer")
	check(is_same(original,link._factory_update(jobs,links)),"reuse unchanged outbound factory packets")
	check(deliver(stream,3,original).is_empty() and stream.sequence==3,"skip repeated packets without replaying old frames")
	links[0].phase = 0.3
	var changed:Array = link._factory_update(jobs,links)
	check(deliver(stream,2,changed).is_empty(),"late differing factory state ignored")
	check(deliver(stream,4,changed)==state,"belt progress delivered immediately")
	jobs[Vector3i(0,-1,0)].input.dirt += 1
	check(deliver(stream,5,link._factory_update(jobs,links))==state,"in-place bin changes invalidate cache")
	check(deliver(stream,6,link._factory_update({},[]))=={"jobs":{},"links":[]},"clear the last machine")
	check(deliver(stream,7,original).jobs.size()==300,"returning to an earlier state is a fresh update")

func run():
	var game = load("res://camp.tscn").instantiate()
	game.host_save = false
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	check_factory(game.link)
	await physics_frame
	await physics_frame
	check_grid(game)
	game.world.set_security(2)
	var down := {}
	for id in game.world.targets:
		down[id] = true
	game.world.update_targets(down)
	await physics_frame
	await physics_frame
	check_grid(game)
	game.queue_free()
	await process_frame
	print("%d simulation optimization checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
