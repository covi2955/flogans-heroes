extends SceneTree
## Real line of sight, authoritative deadlines, reconnect and equipment loss.
const DESK := Vector3(12,0.02,-9)
const ROOM := Vector3i(0,-1,-3)
const SITE := Vector3(0,0.02,-9)
var g
var p
var intel
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(condition,description):
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func act(key:String,id:=1):
	g.players[id].state.busy = 0.0
	g.act(id,key)

func advance(seconds:float):
	g._schedule(seconds)
	intel.tick(seconds)

func desk(pawn):
	pawn.warp(DESK)
	pawn.yaw = 0
	pawn.tilt = -0.25

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://intel-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	p = g.me
	intel = g.intel
	for guard in g.patrol.guards:
		guard.bribe = 999
	await physics_frame
	await physics_frame
	g.clock.time = 509.0
	desk(p)
	check(g.focus(p)=="intel" and intel.available()=="dossier","the large packet takes priority over the ordinary file")
	act("use")
	advance(1.1)
	check(p.state.task=="" and p.state.packet=="" and intel.available()=="file","departure interrupts an unfinished theft without substituting a file")
	act("use")
	p.yaw = PI
	advance(0.5)
	check(p.state.packet=="" and p.state.task=="","looking away interrupts theft")
	desk(p)
	act("use")
	advance(1.3)
	check(p.state.packet=="file" and intel.available()=="" and intel.data.score==0,"acquisition is not a score")
	g.clock.time = 726.0
	act("use")
	check(p.state.task=="" and p.state.packet=="file","one packet per prisoner")
	g.add_pow(2,"Courier")
	g.add_pow(3,"Rival")
	for id in [2,3]:
		desk(g.players[id])
		act("use",id)
	advance(2.1)
	check(g.players[2].state.packet=="dossier" and g.players[3].state.packet=="","simultaneous theft cannot duplicate a visit")
	check(intel.available()=="" and intel.data.claimed==intel.visit_id(),"claim stays spent until another visit")
	g.remove_pow(2)
	g.add_pow(4,"Courier")
	check(g.players[4].state.packet=="dossier","courier can resume by call sign")
	g.clock.time = 781
	g.players[4].warp(Vector3(-20,0.05,-52))
	g.players[4].yaw = 0
	act("use",4)
	act("use",4)
	check(intel.data.score==400 and intel.data.handed==1,"one delivery after departure despite repeated interaction")
	check(g.stock.cash==25,"spy pays once for a large packet")
	g.remove_pow(4)
	g.remove_pow(3)
	advance(91)
	check(intel.available()=="file","regular packets replenish")
	g.terrain.dig(ROOM,false)
	p.warp(Vector3(ROOM)*3)
	g.stock.cash = 100
	g.stock.wood = 6
	act("radio")
	check(intel.data.radio==Vector3i.ZERO and g.stock.cash==100,"unbraced room rejected")
	g.terrain.brace(ROOM)
	g.stock.cash = 79
	act("radio")
	check(intel.data.radio==Vector3i.ZERO and g.stock.wood==6,"cannot overspend")
	g.stock.cash = 100
	act("radio")
	act("press")
	check(intel.at_radio(p) and g.stock.cash==20 and g.stock.wood==3 and not g.machines.has(ROOM),"radio reserves room and shared cost")
	act("use")
	check(p.state.task=="","transmitter cannot work alone")
	p.warp(DESK)
	act("antenna")
	p.warp(Vector3(-21,0,0))
	act("antenna")
	check(intel.data.antenna==Vector3i.ZERO and g.stock.cash==20,"no indoor or distant antenna")
	p.warp(SITE)
	act("dig")
	check(p.state.excavation.is_empty() and not g.terrain.cells[ROOM].open,"cannot cut down through radio desk")
	act("antenna")
	check(intel.connected() and g.stock.wood==1 and g.stock.cash==12,"mast completes circuit")
	act("dig")
	check(p.state.excavation.is_empty() and not g.terrain.cells[ROOM].open,"shaft cannot replace equipment")
	act("antenna")
	check(not intel.connected() and g.stock.wood==3 and g.stock.cash==20,"relocate mast without duplicating stock")
	act("antenna")
	p.warp(Vector3(ROOM)*3)
	act("use")
	advance(2)
	p.warp(Vector3(ROOM+Vector3i.RIGHT)*3)
	advance(4)
	check(p.state.packet=="file" and intel.data.score==400 and p.state.task=="","leaving radio stops send without consuming packet")
	p.warp(Vector3(ROOM)*3)
	act("use")
	var otto = g.patrol.guards[0]
	otto.pos = SITE + Vector3.BACK*4
	otto.yaw = 0
	intel.inspect_mast(otto)
	check(intel.connected(),"bribed guard ignores mast")
	otto.bribe = 0
	otto.yaw = PI
	intel.inspect_mast(otto)
	check(intel.connected(),"patrol facing away misses mast")
	otto.yaw = 0
	intel.inspect_mast(otto)
	advance(6)
	check(not intel.connected() and p.state.packet=="file" and intel.data.score==400,"discovery cancels broadcast")
	otto.bribe = 100
	g.stock.wood = 2
	p.warp(SITE)
	act("antenna")
	p.warp(Vector3(ROOM)*3)
	act("use")
	var prior_cash = g.stock.cash
	advance(5.1)
	check(g.stock.cash==prior_cash,"transmission awards intel only")
	check(intel.data.score==500 and intel.data.sent==1 and p.state.packet=="","five second send credits the team once")
	g.save_game()
	g._destroy({ROOM:true},true)
	check(intel.data.radio==Vector3i.ZERO and not intel.connected(),"raids remove radio")
	intel.data.score = 0
	check(g.load_game() and intel.connected() and intel.data.score==500,"score and both stations restored")
	p.state.capture = 0.0
	desk(p)
	g.clock.time = 970
	p.state.packet = "file"
	g.punish(p,"Test")
	check(p.state.packet=="" and intel.data.score==500,"arrest confiscates packet with no award")
	p.state.capture = 0.0
	g.clock.time = 960
	intel.tick(1.51)
	check(p.state.wanted and g.clock.phase=="ROLL CALL","commandant recognizes intruder during watched interval")
	g.add_pow(5,"Runner")
	g.players[5].state.packet = "file"
	g.players[5].warp(Vector3(-20,0.05,-52))
	var cash = g.stock.cash
	act("use",5)
	act("use",5)
	check(g.stock.cash==cash+8 and intel.data.score==600,"regular delivery pays cash and intel once")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(1.2).timeout
	print("%d intelligence checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
