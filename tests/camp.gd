extends SceneTree
## Standalone headless test. Run with a disposable XDG_DATA_HOME.
const SnapshotStream = preload("res://link.gd").SnapshotStream
var g
var p
var failures = 0
var checked = 0
func _initialize():
	run.call_deferred()

func check(ok,label):
	checked += 1
	if not ok:
		failures += 1
		push_error(label)

func act(key):
	p.state.busy = 0.0
	g.act(1,key)

func dig():
	act("left")
	g.digging.tick(p,4.1)

func trade_at(counter):
	var pos = g.world.props[counter].pos
	p.warp(Vector3(pos.x,0,pos.z+1.6))
	p.yaw=0
	p.tilt=0
	act("use")

func climb(direction:Vector2,limit:int=165):
	for i in limit:
		g.set_move(1,direction,0,p.tilt,false,false)
		p.walk(1.0/60)
		if not p.ladder.active():
			break
	g.set_move(1,Vector2.ZERO,0,p.tilt,false,false)

func snapshot_stream():
	var stream := SnapshotStream.new()
	# Many machines with different timers force a multi-packet snapshot.
	var jobs := {}
	for i in 300:
		jobs[Vector3i(i%12,-1,i/12)] = {"kind":"press","remaining":i*0.017}
	var state := {"jobs":jobs,"links":[]}
	var parts := SnapshotStream.encode(state)
	var n := parts.size()
	check(n>1,"large snapshots span several datagrams")
	check(stream.accept(1,0,n,parts[0]).is_empty(),"partial frame waits")
	check(stream.accept(2,n-1,n,parts.back()).is_empty(),"newer frame replaces a lost update")
	check(stream.accept(1,0,n,parts[0]).is_empty(),"ignore late fragments")
	check(stream.accept(2,n-1,n,parts.back()).is_empty(),"ignore duplicate fragments")
	var decoded := {}
	for i in range(n-2,-1,-1):
		decoded = stream.accept(2,i,n,parts[i])
	check(decoded==state,"reassemble a full snapshot in reverse order")
	check(stream.accept(2,0,n,parts[0]).is_empty(),"do not replay a completed snapshot")

func run():
	snapshot_stream()
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://test-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	p = g.me
	for guard in g.patrol.guards:
		guard.bribe = 60.0
	await physics_frame
	await physics_frame
	var cell = Vector3i(-4,-1,3)
	check(g.stock.cash==0 and g.stock.wood==0,"fresh camp starts broke")
	check(not g.world.props.has("rescue") and not g.world.props.has("escape"),"no pickup or handoff in the sandbox")
	check(g.world.props.has("spy"),"intel contact remains available")
	check(g.stock.start_tool=="spoon" and p.state.hands==["spoon",""],"only spoons available at spawn")
	g._prop(1,p,"stash")
	check(g.stock.wood==3,"daily supply")
	act("left")
	g.digging.tick(p,3.9)
	check(not g.terrain.cells.has(cell) and p.state.dirt==0,"spoon must be held for four seconds")
	g.digging.tick(p,0.1)
	check(g.terrain.cells.has(cell) and p.state.dirt==1,"surface dig")
	await physics_frame
	climb(Vector2.DOWN)
	check(absf(p.position.y+3)<0.12,"manual descent into voxel")
	act("brace")
	check(g.terrain.cells[cell].braced and g.stock.wood==2,"brace")
	act("cover")
	check(g.terrain.cells[cell].hidden and g.stock.wood==1,"conceal")
	act("climb")
	climb(Vector2.UP,60)
	check(p.ladder.can_peek(),"hold below lid")
	act("use")
	check(p.state.peeking and g.terrain.cells[cell].hidden,"peek without opening")
	act("use")
	check(not p.state.peeking and not g.terrain.cells[cell].hidden and g.stock.wood==1,"open without dismantling")
	climb(Vector2.UP)
	check(p.position.y>=-0.05,"exit")
	p.tilt = -1.25
	act("use")
	check(g.terrain.cells[cell].hidden and g.stock.wood==1,"reclose from above for free")
	act("use")
	act("climb")
	climb(Vector2.DOWN)
	check(p.position.y< -2,"enter")
	p.tilt=-1.32
	dig()
	check(g.terrain.cells.has(cell+Vector3i.DOWN),"dig under tunnel")
	act("climb")
	climb(Vector2.DOWN)
	check(absf(p.position.y+6)<0.12,"descend stacked shaft")
	p.tilt=1.32
	act("climb")
	climb(Vector2.UP,99)
	act("climb")
	climb(Vector2.ZERO,45)
	check(absf(p.position.y+3)<0.12,"climb from deep shaft")
	p.tilt=0
	dig()
	var room = cell+Vector3i.FORWARD
	check(g.terrain.cells.has(room),"horizontal dig")
	p.warp(Vector3(room)*3)
	g.stock.wood=6
	act("brace")
	act("press")
	check(not g.machines.has(room) and g.stock.wood==5,"planks alone cannot make a press")
	g.inventory.give(p,"press")
	act("right")
	check(g.machines.has(room) and p.state.hands[1]=="" and g.stock.wood==5,"assemble press from its kit")
	var soil:int = p.state.dirt
	act("load_dirt")
	act("recipe_goods")
	var job:Dictionary = g.machines[room]
	check(job.input.get("dirt",0)==1 and p.state.dirt==soil-1,"soil transferred into the press")
	g.simulate(0.02)
	check(job.remaining==0 and job.output.is_empty(),"press waits for an operator")
	act("work_start")
	g.simulate(0.02)
	check(job.remaining>0,"press running")
	job.remaining = 0.01
	g.simulate(0.02)
	act("work_stop")
	check(job.output.get("goods",0)==2 and g.stock.goods==0,"bricks wait in output box")
	act("out_goods")
	act("out_goods")
	check(job.output.is_empty() and g.stock.goods==2,"transfer bricks for export")
	trade_at("buyer")
	check(g.stock.cash==8 and g.stock.goods==0,"sell two bricks")
	act("shop_wood")
	check(g.stock.cash==8 and g.stock.wood==5,"reject a store order from the export office")
	trade_at("shop")
	check(g.stock.wood==10 and g.stock.cash==2,"buy five planks with empty hands")
	act("draw_bottle")
	act("right")
	check(p.state.drunk>0,"drink")
	var dog = g.patrol.guards[2]
	dog.bribe = 0
	act("draw_bone")
	g._bribe(1,p,dog,1)
	check(g.stock.bones==0 and dog.bribe>0,"bribe dog")
	for id in g.world.props:
		if g.world.props[id].kind=="bed":
			for i in g.world.props[id].max:
				g._prop(1,p,id)
			break
	check(p.state.duty>0 and p.state.jail==0,"unseen bed collapse triggers duty")
	g._prop(1,p,"duty")
	check(p.state.duty==0,"report")
	g.punish(p,"Turned in")
	g._tick_pow(p,0.85)
	check(p.state.jail==60.0 and p.state.fade==1.0 and p.position==g.world.jail,"default sentence at blackout")
	g._tick_pow(p,1.0)
	g._tick_pow(p,59.0)
	check(p.state.jail==1.0,"still in the Klink after 59 seconds")
	g._tick_pow(p,1.0)
	check(p.state.jail==0 and p.position.distance_to(g.world.release_pos)<1,"release")

	p.warp(Vector3(-12,-3,6))
	p.yaw=PI
	act("bulkhead")
	check(g.tunnels.doors.get(room+cell,false),"bulkhead protects the press")
	g.raise_alarm(100)
	g._schedule(41)
	check(g.clock.phase=="SEARCH","miss roll call")
	var guard = g.patrol.guards[0]
	guard.bribe=0
	guard.pos=Vector3(-12,0,9)
	g.patrol.sight_clock=0
	g.patrol.tick(0.1)
	check(g.terrain.cells.has(cell) and guard.phase=="approach","search spots exposed shaft")
	for i in 90:
		g.patrol.tick(0.1)
	check(not g.terrain.cells.has(cell) and not g.terrain.cells.has(cell+Vector3i.DOWN),"raid destroys exposed ladder network")
	check(g.terrain.cells.has(room) and g.machines.has(room),"disguised room survives")
	p.warp(Vector3.ZERO)
	g._schedule(0.2)
	check(g.clock.phase=="FREE","check in")
	# A camp saved while carrying an NPC may also contain disconnected players.
	g.stock.rescues = 1
	g.stock.next_pow = g.clock.elapsed+60
	g.stock.cash = 27
	p.state.rescued = true
	g.resume_state["Away"] = {"s":{"rescued":false},"pos":Vector3.ZERO}
	g.save_game()
	p.state.erase("rescued")
	g.stock.wood=200
	check(g.load_game() and g.stock.wood!=200 and g.machines.has(room),"save restore")
	check(g.stock.cash==27 and not g.stock.has("rescues") and not g.stock.has("next_pow"),"keep old earnings without respawning the escort")
	check(not g.resume_state[p.state.name].s.has("rescued") and not g.resume_state.Away.s.has("rescued"),"clear old escort state for every player")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(1.4).timeout
	print("%d camp checks, %d failures"%[checked,failures])
	quit(1 if failures else 0)
