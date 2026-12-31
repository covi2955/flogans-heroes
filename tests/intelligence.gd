extends SceneTree
## Real line of sight, authoritative deadlines, reconnect and equipment loss.
const CONTACT := preload("res://region.gd").CONTACT + Vector3(0,.05,2)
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
	# Exercise intelligence deadlines independently of daily roll calls.
	g.clock.elapsed += seconds
	intel.tick(seconds)

func desk(pawn):
	pawn.warp(DESK)
	pawn.yaw = 0
	pawn.tilt = -0.25

func issue_file():
	var wait:float = intel.data.next_file-g.clock.elapsed
	check(wait>=intel.REFILL and wait<=intel.REFILL+55,"desk refill is in the randomized interval")
	advance(wait+.01)

func face_dossier(pawn):
	pawn.warp(intel.visit.packet_at()+Vector3(0,-.16,1.8))
	pawn.yaw = 0
	pawn.tilt = -.68

func check_radio_drop():
	act("right")
	advance(0.5)
	act("drop_right")
	advance(6)
	check(p.state.task=="" and g.inventory.packet(p)=="" and intel.data.score==400,"dropping a packet interrupts transmission")
	check(g.inventory.drops.size()==1,"dropped packet exists exactly once")
	if g.inventory.drops.size()!=1:
		return
	var target:Vector3 = g.inventory.drops.values()[0].pos + Vector3.UP*0.09
	var aim:Vector3 = target-(p.position+Vector3.UP*1.61)
	p.yaw = atan2(-aim.x,-aim.z)
	p.tilt = asin(aim.normalized().y)
	act("right")
	check(g.inventory.drops.is_empty() and p.state.hands==["spoon","file"] and p.state.task=="","pickup recovers file without auto-sending it")

func run():
	g = load("res://camp.tscn").instantiate()
	g.save_path = "user://intel-%d.save"%OS.get_process_id()
	root.add_child(g)
	g.ui.resume.button_pressed = false
	g.start("solo")
	g.set_physics_process(false)
	g.set_process(false)
	p = g.me
	intel = g.intel
	for guard in g.patrol.guards:
		guard.bribe = 999
	await physics_frame
	await physics_frame
	desk(p)
	advance(24.9)
	check(g.focus(p)=="intel" and intel.available()=="","new camp starts with an empty tray")
	advance(.1)
	check(intel.available()=="file" and intel.data.issued==25,"office file arrives after 25 seconds")
	g.ui.intel_ui._stations(p,"intel")
	check(g.ui.prompt.text.begins_with("F "),"desk prompt uses the interaction binding")
	advance(intel.WINDOW-1)
	act("use")
	check(p.state.task=="file","copy starts while the packet is available")
	advance(1.1)
	check(p.state.task=="" and g.inventory.packet(p)=="" and intel.available()=="","expiry interrupts an unfinished theft")
	issue_file()
	act("use")
	p.yaw = PI
	advance(0.5)
	check(g.inventory.packet(p)=="" and p.state.task=="","looking away interrupts theft")
	desk(p)
	g.inventory.give(p,"bone")
	act("use")
	check(p.state.task=="" and intel.available()=="file","full hands cannot take a packet")
	g.inventory.take(p,1)
	act("use")
	g.inventory.give(p,"bone")
	advance(1.3)
	check(intel.available()=="file" and p.state.hands==["spoon","bone"],"a late slot conflict leaves the file on the desk")
	g.inventory.take(p,1)
	act("use")
	advance(1.3)
	check(p.state.hands==["spoon","file"],"desk uses the available hand")
	check(g.inventory.packet(p)=="file" and intel.available()=="" and intel.data.score==0,"acquisition is not a score")
	var refill:float = intel.data.next_file-g.clock.elapsed
	check(refill>=intel.REFILL and refill<=intel.REFILL+55,"copying schedules a new office opportunity")
	intel.visit.start()
	var visit:Dictionary = g.clock.inspection
	visit.drop = 2
	check(intel.general_offer()==visit.start and intel.available()=="","general brings his own packet")
	g.vehicles.tick(15)
	intel.visit.tick(.1)
	intel.visit.tick(4)
	intel.visit.tick(4)
	check(visit.packet=="loose" and intel.visit.packet_at().is_finite(),"dossier falls along the tour")
	face_dossier(p)
	act("use")
	check(visit.packet=="loose" and g.inventory.packet(p)=="file","one packet per prisoner")
	g.add_pow(2,"Courier")
	g.add_pow(3,"Rival")
	for id in [2,3]:
		face_dossier(g.players[id])
	g.players[2].yaw = PI
	act("use",2)
	check(visit.packet=="loose" and g.inventory.packet(g.players[2])=="","must face the lost dossier")
	g.players[2].yaw = 0
	act("use",2)
	act("use",3)
	check(g.inventory.packet(g.players[2])=="dossier" and g.inventory.packet(g.players[3])=="","simultaneous theft cannot duplicate a visit")
	check(visit.packet=="taken" and intel.general_offer()==-1 and intel.data.claimed==intel.visit_id(),"claim closes the offer")
	g.remove_pow(2)
	g.add_pow(4,"Courier")
	check(g.inventory.packet(g.players[4])=="dossier","courier can resume by call sign")
	intel.visit._leave(visit)
	g.vehicles.tick(15)
	intel.visit.tick(.1)
	check(intel.visit.state().is_empty() and g.inventory.packet(g.players[4])=="dossier","a stolen packet survives departure")
	g.players[4].warp(CONTACT)
	g.players[4].yaw = 0
	g.ui.intel_ui._stations(g.players[4],"spy")
	check(g.ui.prompt.text.begins_with("RMB "),"spy prompt follows the right hand")
	act("use",4)
	check(intel.data.score==0,"interacting without using the packet cannot hand it off")
	act("right",4)
	act("right",4)
	check(g.players[4].state.hands==["spoon",""],"delivery consumes only the packet")
	check(intel.data.score==400 and intel.data.handed==1,"one delivery after departure despite repeated interaction")
	check(g.stock.cash==25,"spy pays once for a large packet")
	g.remove_pow(4)
	g.remove_pow(3)
	advance(refill+.01)
	check(intel.available()=="file","regular packets replenish")
	g.terrain.dig(ROOM,false)
	p.warp(Vector3(ROOM)*3)
	g.stock.cash = 100
	g.stock.wood = 6
	g.stock.scrap = 8
	var courier_gear:Array = p.state.hands
	p.state.hands = ["component","component"]
	act("radio")
	check(intel.data.radio==Vector3i.ZERO and g.stock.scrap==8,"unbraced room rejected")
	g.terrain.brace(ROOM)
	await physics_frame
	p.state.hands[1] = ""
	act("radio")
	check(intel.data.radio==Vector3i.ZERO and g.stock.scrap==8 and p.state.hands[0]=="component","one component is insufficient")
	p.state.hands[1] = "component"
	g.stock.scrap = 5
	act("radio")
	check(intel.data.radio==Vector3i.ZERO and g.stock.scrap==5 and p.state.hands.count("component")==2,"cannot overspend")
	g.stock.scrap = 8
	act("radio")
	act("press")
	check(intel.at_radio(p) and g.stock.scrap==2 and p.state.hands==["",""] and not g.machines.has(ROOM),"radio reserves room and uses six scrap and two components")
	check(g.stock.cash==100 and g.stock.wood==6,"radio uses no cash or wood")
	p.state.hands = courier_gear
	act("right")
	check(p.state.task=="","transmitter cannot work alone")
	p.warp(DESK)
	act("antenna")
	p.warp(Vector3(-21,0,0))
	act("antenna")
	check(intel.data.antenna==Vector3i.ZERO and g.stock.scrap==2,"no indoor or distant antenna")
	p.warp(SITE)
	act("left")
	check(p.state.excavation.is_empty() and not g.terrain.cells[ROOM].open,"cannot cut down through radio desk")
	act("antenna")
	check(intel.connected() and g.stock.scrap==0 and g.stock.cash==100,"mast completes circuit")
	act("left")
	check(p.state.excavation.is_empty() and not g.terrain.cells[ROOM].open,"shaft cannot replace equipment")
	act("antenna")
	check(not intel.connected() and g.stock.scrap==2 and g.stock.cash==100,"relocate mast without duplicating stock")
	act("antenna")
	p.warp(Vector3(ROOM)*3)
	g.ui.intel_ui._stations(p,"")
	check(g.ui.prompt.text.begins_with("RMB "),"radio prompt follows the right hand")
	act("use")
	check(p.state.task=="","interacting without using the packet cannot transmit")
	check_radio_drop()
	act("right")
	check(p.state.task=="send","right mouse starts a broadcast from the right hand")
	advance(2)
	p.warp(Vector3(ROOM+Vector3i.RIGHT)*3)
	advance(4)
	check(g.inventory.packet(p)=="file" and intel.data.score==400 and p.state.task=="","leaving radio stops send without consuming packet")
	p.warp(Vector3(ROOM)*3)
	act("right")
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
	check(not intel.connected() and g.inventory.packet(p)=="file" and intel.data.score==400,"discovery cancels broadcast")
	otto.bribe = 100
	g.stock.scrap = 2
	p.warp(SITE)
	act("antenna")
	p.warp(Vector3(ROOM)*3)
	act("right")
	var prior_cash = g.stock.cash
	advance(5.1)
	check(g.stock.cash==prior_cash,"transmission awards intel only")
	check(intel.data.score==500 and intel.data.sent==1 and g.inventory.packet(p)=="","five second send credits the team once")
	g.save_game()
	g._destroy({ROOM:true},true)
	check(intel.data.radio==Vector3i.ZERO and not intel.connected(),"raids remove radio")
	intel.data.score = 0
	check(g.load_game() and intel.connected() and intel.data.score==500,"score and both stations restored")
	p.state.capture = 0.0
	desk(p)
	g.inventory.give(p,"file")
	g.punish(p,"Test")
	check(g.inventory.packet(p)=="" and intel.data.score==500,"arrest confiscates packet with no award")
	p.state.capture = 0.0
	intel.visit.start()
	var second:Dictionary = g.clock.inspection
	second.drop = intel.Visit.DESK+1
	advance(1.51)
	check(not p.state.wanted and intel.age()<0,"the general's approach alone does not expose a prisoner at the desk")
	g.vehicles.tick(15)
	for i in intel.Visit.DESK+1:
		intel.visit.tick(5)
	check(second.phase=="brief" and intel.in_view(p),"commandant watches during the briefing")
	advance(1.51)
	check(p.state.wanted and g.clock.phase=="ROLL CALL","commandant recognizes intruder during watched interval")
	g.add_pow(5,"Runner")
	g.inventory.take(g.players[5],0)
	g.inventory.give(g.players[5],"file",0)
	g.players[5].warp(CONTACT)
	g.ui.intel_ui._stations(g.players[5],"spy")
	check(g.ui.prompt.text.begins_with("LMB "),"spy prompt follows the left hand")
	var cash = g.stock.cash
	act("left",5)
	act("left",5)
	check(g.stock.cash==cash+8 and intel.data.score==600,"regular delivery pays cash and intel once")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await create_timer(1.2).timeout
	g.queue_free()
	await create_timer(.2).timeout
	print("%d intelligence checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
