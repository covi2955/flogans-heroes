extends "res://simulation.gd"
const Disguises = preload("res://disguises.gd")

## Resolve all interactions from the current server-side pose and shared stock.
func focus(p) -> String:
	var best = 0.0
	var found = ""
	var origin = p.position + Vector3.UP*1.48
	var forward = Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
	if p.position.y < -0.55:
		return ""
	for id in world.props:
		var prop = world.props[id]
		var d = prop.pos-origin
		if d.length() > (3.9 if prop.kind=="tower" else 3.05):
			continue
		var score = d.normalized().dot(forward) - d.length()*0.055
		if score > maxf(best,0.36) and world.can_reach(id,origin):
			best = score
			found = id
	for i in patrol.guards.size():
		var g = patrol.guards[i]
		if g.phase!="" or g.chase!="" or patrol.unconscious(g):
			continue
		var d = g.pos+Vector3.UP*(0.6 if g.dog else 1.45)-origin
		if d.length()<3.4 and d.normalized().dot(forward)>maxf(best,0.45) and clear_line(origin,origin+d):
			best = d.normalized().dot(forward)
			found = "@"+str(i)
	return found

func describe(id:String,p) -> String:
	if id.is_empty():
		return ""
	if id.begins_with("@"):
		var g = patrol.guards[int(id.substr(1))]
		if g.bribe>0:
			return "%s  •  Distracted for %ds" % [g.label,ceili(g.bribe)]
		return bone_hint(p) if g.dog else "F   Bribe %s   $%d" % [g.label,5 if g.label=="Otto" else 8]
	var prop = world.props[id]
	if prop.max>0:
		var left = prop.max - damage.get(id,0)
		if left==0:
			return prop.title+"   •   Wrecked"
		return "F   Steal plank   /   %s   •   %s   •   Alarm if seen" % [prop.title,"LAST SUPPORT!" if left==1 else str(left)+" supports left"]
	if prop.kind in economy.SOURCES:
		return economy.source_hint(id,p)
	match prop.kind:
		"stash": return "F   Take daily supplies   •   Alarm if seen" if stock.stash else "Supplies return at midnight"
		"intel": return "F   Commandant’s desk"
		"spy": return "F   American spy"
		"mess":
			var wait:float = stock.spoon_at-clock.elapsed
			return "F   Take a soup bone     /     "+("5   Spare spoon" if wait<=0 else "Spoons in %ds"%ceili(wait))
		"duty": return "F   Report for extra duty"
		"klink": return "F   Bail out a friend   $6"
		"sign": return "TAB   Read the field book"
		"buyer": return "F   Sell all bricks ($4) and toys ($12)"
		"shop": return economy.shop_hint(p)
	return ""

func bone_hint(p) -> String:
	var slot:int = p.state.hands.find("bone")
	if slot>=0:
		return inventory.button(slot)+"   Offer a bone"
	return "9   Take a bone from camp stock" if stock.bones>0 else "Find a bone in the mess hall"

func shaft(p) -> Vector3i:
	if p.ladder.active():
		return p.state.ladder if terrain.cells.has(p.state.ladder) else Vector3i.ZERO
	var here = terrain.cell_at(p.position)
	var choices = [here]
	if p.position.y < -0.65:
		if p.tilt < -0.55:
			choices.push_front(here+Vector3i.DOWN)
		else:
			choices.append(here+Vector3i.DOWN)
	for cell in choices:
		if terrain.cells.has(cell) and terrain.cells[cell].open:
			return cell
	# Allow a shaft to be reached from the rim as well.
	var facing = Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	var adjacent = terrain.cell_at(p.position + facing*1.45)
	if adjacent != here and terrain.cells.has(adjacent) and terrain.cells[adjacent].open:
		if p.position.y > -0.65:
			return adjacent
		if (here-adjacent).length_squared()==1 and not tunnels.doors.get(here+adjacent,false):
			return adjacent
	return Vector3i.ZERO

func dig_target(p) -> Vector3i:
	var here = terrain.cell_at(p.position)
	if p.position.y>-0.65:
		return here
	if p.tilt > 0.68:
		return here+Vector3i.UP
	if p.tilt < -0.86:
		return here+Vector3i.DOWN
	var f = Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	if absf(f.x)>absf(f.z):
		return here+Vector3i(int(sign(f.x)),0,0)
	return here+Vector3i(0,0,int(sign(f.z)))

func can_open(cell:Vector3i) -> bool:
	if scope.installed(cell) or dummies.occupies(center(cell)):
		return false
	var spot = center(cell)
	if world.blocks_shaft(spot):
		return false
	if absf(spot.x-12)<6.5 and absf(spot.z-9)<5:
		return false
	if absf(spot.x)==24 and absf(spot.z)<=18 or absf(spot.z)==18 and absf(spot.x)<=24:
		return false
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.shape.size = Vector3(1.72,1.67,1.72)
	query.transform = Transform3D(Basis.IDENTITY,spot+Vector3.UP*0.88)
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _brace(id,p):
	var cell = terrain.cell_at(p.position)
	var target = dig_target(p)
	if terrain.cells.has(target) and (not terrain.cells.has(cell) or terrain.cells[cell].braced):
		if tunnels.doors.get(cell+target,false):
			tell("Open the bulkhead first.","error",id)
			return
		cell = target
	if not terrain.cells.has(cell) or terrain.cells[cell].braced:
		tell("Stand in an unsupported tunnel first.","error",id)
	elif stock.wood<1:
		tell("Need one plank. F at a bunk, bench or tower.","error",id)
	else:
		stock.wood -= 1
		terrain.brace(cell)
		dirty = true
		p.state.busy = 0.5
		tell("Braced. Safe from foot traffic.","hammer",id)

func next_cover(p,cell:Vector3i) -> int:
	var installed = terrain.cells[cell].get("disguise",0)
	return clampi(p.state.get("cover_tier",1),installed+1,3) if installed<3 else 3

func _fit_cover(id,p,cell:Vector3i,upgrade:bool):
	var h = terrain.cells[cell]
	var installed = h.get("disguise",0)
	var tier = next_cover(p,cell) if upgrade or installed==0 else installed
	var cost = Disguises.cost(tier)-Disguises.cost(installed)
	if cost>stock.wood:
		tell("Need %d wood for %s." % [cost,Disguises.title(cell,tier)],"error",id)
		return
	if not h.hidden:
		for other in players.values():
			if other.ladder.blocks_cover(cell):
				tell("Someone is halfway through the hatch!","error",id)
				return
	stock.wood -= cost
	terrain.install(cell,tier)
	for other in players.values():
		if other.state.ladder==cell:
			if other.position.y>=(cell.y+1)*terrain.CELL-0.05:
				other.ladder.reset()
			else:
				other.ladder.leave_peek()
	p.state.cover_tier = 1
	dirty = true
	tell("%s closed   •   Hidden %d" % [Disguises.title(cell,tier),Disguises.rating(tier)],"wood",id)

func _hatch(id,p,cell:Vector3i,action:String):
	if cell==Vector3i.ZERO:
		tell("Move closer to a shaft.","error",id)
		return
	var h = terrain.cells[cell]
	if action=="climb":
		if not p.ladder.enter(cell):
			tell("F opens a hatch from above. Step off at a landing.","error",id)
		else:
			tell("W / S   Climb at your own pace   •   Release to hold","ladder",id)
		return
	if patrol.claimed(cell):
		tell("They already spotted this shaft! Seal the tunnels below.","error",id)
		return
	if action=="cycle_cover":
		var tier = next_cover(p,cell)
		var lowest = mini(3,h.get("disguise",0)+1)
		p.state.cover_tier = tier+1 if tier<3 else lowest
		return
	if action=="cover" or not h.hidden:
		_fit_cover(id,p,cell,action=="cover")
		return
	if p.position.y < (cell.y+1)*terrain.CELL-0.45:
		if not p.ladder.can_peek():
			tell("Climb up to the hatch to peek first.","ladder",id)
			return
		if not p.state.peeking:
			p.ladder.peek()
			return
	terrain.cover(cell,false)
	for other in players.values():
		if other.state.ladder==cell:
			other.ladder.leave_peek()
	dirty = true
	tell("Hatch open. F to conceal again.","wood",id)

func use_hatch(p,cell:Vector3i) -> bool:
	if cell==Vector3i.ZERO:
		return false
	return p.ladder.active() or p.tilt < -0.65 or (p.position.y < -1 and p.tilt>0.65)

func bulkhead_target(p) -> Vector3i:
	var here = terrain.cell_at(p.position)
	var next = dig_target(p)
	if p.position.y > -1 or here.y != next.y or not terrain.cells.has_all([here,next]):
		return Vector3i.ZERO
	return here + next

func _bulkhead(id,p):
	var edge = bulkhead_target(p)
	if edge == Vector3i.ZERO:
		tell("Face an adjoining tunnel to fit a bulkhead.","error",id)
		return
	var build = not tunnels.doors.has(edge)
	var close = not tunnels.doors.get(edge,false)
	if build and stock.wood < tunnels.COST:
		tell("Camouflaged bulkhead needs %d planks." % tunnels.COST,"error",id)
		return
	if close and tunnels.occupied(edge,players):
		tell("Someone is in the doorway! Step back.","error",id)
		return
	if build:
		stock.wood -= tunnels.COST
	tunnels.set_door(edge,close)
	drive.refresh()
	dirty = true
	p.state.busy = 0.5
	tell("Bulkhead disguised. Check for other routes!" if close else "Bulkhead open. Raids can pass through.","hammer" if build else "wood",id)

func room_free(p,cell:Vector3i) -> bool:
	if not terrain.cells.has(cell) or machines.has(cell) or drive.crossing(cell) or cell==intel.data.radio or scope.installed(cell):
		return false
	var room = terrain.cells[cell]
	return absf(p.position.y-cell.y*3)<0.45 and room.braced and not room.open

func _bribe(id,p,g,slot:int=-1):
	var cost = 5 if g.label=="Otto" else 8
	if g.bribe>0:
		return
	if g.dog:
		if slot not in [0,1] or p.state.hands[slot]!="bone":
			tell(bone_hint(p),"ping",id)
			return
		inventory.take(p,slot)
	elif stock.cash<cost:
		tell("Short on cash. Sell goods north of camp.","error",id)
		return
	else:
		stock.cash -= cost
	g.bribe = 70.0 if g.dog else 55.0
	g.alert = 0.0
	g.shock = 0.0
	p.state.heat = 0.0
	raise_alarm(-18)
	tell(g.label+" has suddenly forgotten everything.","bark" if g.dog else "coin")

func _prop(id,p,what):
	var prop = world.props[what]
	if prop.kind in economy.SOURCES:
		economy.take(id,p,what)
		return
	if prop.max>0:
		var count = damage.get(what,0)
		if count>=prop.max:
			return
		if patrol.stop_theft(p,"Stealing wood"):
			return
		stock.wood += 1
		damage[what] = count+1
		world.set_damage(what,count+1)
		p.state.busy = 0.6
		dirty = true
		if count+1==prop.max:
			patrol.invalidate_grid.call_deferred()
			tell(prop.title+" collapsed!","collapse")
			assign_duty(p)
		else:
			tell("One plank liberated.","wood",id)
			patrol.noise(p.position,4.0)
		return
	match prop.kind:
		"intel": intel.take(id,p)
		"spy": tell("Click the hand holding the packet to deliver it.","ping",id)
		"stash":
			if stock.stash and not patrol.stop_theft(p,"Taking supplies"):
				stock.wood += 3
				stock.stash = false
				tell("Three planks secured.","wood")
		"mess":
			if stock.bones_at>clock.elapsed:
				tell("Next soup bone in %ds"%ceili(stock.bones_at-clock.elapsed),"error",id)
			elif not inventory.give(p,"bone"):
				tell(inventory.FULL,"error",id)
			else:
				stock.bones_at = clock.elapsed+30
				tell("Bone secured. Offer it to a dog to distract it.","bark",id)
		"duty":
			if p.state.duty>0:
				p.state.duty = 0
				p.state.heat = 0
				raise_alarm(-20)
				tell(p.state.name+" reported for duty.","whistle")
			else:
				tell("No extra duty today.","ping",id)
		"klink":
			for friend in players.values():
				if friend.state.jail>0.1 and friend.state.capture<=0 and stock.cash>=6:
					stock.cash -= 6
					friend.state.jail = 0.1
					return
			tell("Bail needs $6 and a guilty friend.","error",id)
		"shop": economy.order(id,p,"shop","wood")
		"buyer":
			var money = 4*stock.goods + 12*stock.toys
			stock.goods = 0
			stock.toys = 0
			stock.sales += money
			stock.cash += money
			tell("Export receipts   +$%d"%money,"coin")
		"sign": tell("Hold Tab for your field book.","ping",id)

func _spoon(id:int,p):
	if focus(p)!="mess" or stock.spoon_at>clock.elapsed:
		tell("Check the mess counter for spare spoons.","ping",id)
	elif "spoon" in p.state.hands:
		tell("You already have a spoon.","ping",id)
	elif not inventory.give(p,"spoon"):
		tell(inventory.FULL,"error",id)
	else:
		stock.spoon_at = clock.elapsed+30
		tell("One clean spoon. Dig in!","ping",id)

func _hand(id:int,p,slot:int):
	var item:String = p.state.hands[slot]
	var job:Dictionary = workshops.current(p)
	if item in economy.PRICES and focus(p)=="shop":
		economy.sell(id,p,slot)
	elif item=="wrench":
		workshops.wrench(id,p)
	elif workshops.accepts(job.get("kind",""),item):
		workshops.use(id,p,job,slot)
	elif item in economy.INSTRUMENTS:
		band.play(p,slot)
	elif item in digging.TOOLS:
		digging.start(id,p,slot)
	elif item in RECIPES:
		economy.assemble(id,p,item,slot)
	elif item in inventory.PACKETS:
		if focus(p)=="spy":
			intel.deliver(id,p,false)
		elif intel.at_radio(p):
			intel.send(id,p)
		else:
			tell("Take the packet to the spy or radio.","ping",id)
	elif item=="gun":
		patrol.fire(id,p,slot)
	elif item=="charge":
		patrol.distract(id,p,slot)
	elif item=="demolition":
		tell("Face a target or the courier’s parked bike. Hold O for the map.","ping",id)
	elif item in workshops.DRINKS:
		inventory.take(p,slot)
		p.state.drunk = clampf(p.state.drunk+workshops.DRINKS[item],0,45)
		p.state.busy = 1.0
		tell("A little clearer." if item=="nutjuice" else "Perfectly shober.","drink",id)
	elif item=="component":
		tell("Two components for a radio or boiler, one for a chemist kit.","ping",id)
	elif item in workshops.BREWS:
		tell("Bring this to a still or bone press." + (" The store pays $%d." % economy.PRICES[item] if item in economy.PRICES else ""),"ping",id)
	elif item in economy.PRICES:
		tell("Sell at the west store." + (" Or use the bone press." if item=="rations" else ""),"ping",id)
	elif item=="bone":
		var what := focus(p)
		if search.nearby(p):
			search.bribe(p,slot)
		elif what.begins_with("@") and patrol.guards[int(what.substr(1))].dog:
			_bribe(id,p,patrol.guards[int(what.substr(1))],slot)
		else:
			tell("Face a nearby dog to offer a bone.","ping",id)
	elif item=="":
		inventory.pickup(id,p,inventory.target(p),slot)

func _prop_controls(id:int,p,key:String) -> bool:
	if key=="undress":
		Wardrobe.remove(self,id,p)
		return true
	if key not in ["use","ride","left","right","timer_up","timer_down","timer_more","timer_less"]:
		return false
	if missions.action(id,p,key):
		return true
	if key=="ride" and Wardrobe.steal(self,id,p):
		return true
	if key in ["left","right"]:
		var slot := 0 if key=="left" else 1
		var item:String = p.state.hands[slot]
		if workshops.accepts(workshops.current(p).get("kind",""),item):
			return false
		if carts.action(id,p,key):
			return true
		match item:
			"uniform","mustache":
				Wardrobe.wear(self,id,p,slot)
				return true
			"greatcoat":
				if p.state.get("uniform",false):
					tell("P   Take off the uniform first.","error",id)
					return true
				return coat.action(id,p,key)
			"dummy": return dummies.action(id,p,key)
			"periscope": return scope.action(id,p,key)
		return false
	if key=="use" and inventory.target(p):
		return false
	for system in tricks.values():
		if system==coat and p.state.get("uniform",false):
			continue
		if system.action(id,p,key):
			return true
	return false

func act(id:int,key:String):
	if not players.has(id):
		return
	var p = players[id]
	var s = p.state
	if s.has("trick") and key!="surrender":
		tricks[s.trick.kind].action(id,p,key)
		return
	if key=="fence_stop":
		fence.release(p)
		return
	if not s.fence.is_empty() and key!="surrender":
		return
	if key=="work_stop":
		workshops.stop(id)
		return
	if key in ["left_stop","right_stop","dig_stop"]:
		var slot := 0 if key=="left_stop" else 1
		if key=="dig_stop" or s.play_slot==slot:
			band.stop(p)
		if key=="dig_stop" or s.excavation.get("slot",-1)==slot:
			s.excavation = {}
		return
	if s.capture>0:
		return
	if s.jail>0:
		if key in ["left","ball"]:
			balls.act(p)
		return
	if key=="next_tune":
		band.select(p)
		return
	if key not in ["jump","drop_left","drop_right"]:
		band.stop(p)
	if workshops.handles(key):
		if not p.ladder.active() and s.task=="" and s.excavation.is_empty():
			Casual.stop(p)
			workshops.command(id,p,key)
		return
	workshops.stop(id)
	if key in ["drop_left","drop_right"]:
		Casual.stop(p)
		inventory.drop(id,p,0 if key=="drop_left" else 1)
		band.trim()
		return
	if s.busy>0:
		return
	if not s.excavation.is_empty():
		if key in ["left","right"]:
			return
		s.excavation = {}
	if p.ladder.active() and key not in ["use","cover","climb","cycle_cover","surrender"]:
		tell("Step off at a landing to use your hands.","error",id)
		return
	if key.begins_with("emote_") and s.task=="":
		Casual.start(self,id,p,key.trim_prefix("emote_"))
		return
	if s.task!="" and key!="surrender":
		if key=="use":
			intel.cancel(p)
			tell("Stopped.","ping",id)
		return
	Casual.stop(p)
	if not p.ladder.active() and _prop_controls(id,p,key):
		return
	s.busy = 0.23
	if key.begins_with("pickup_"):
		var slot := ["left","right","use"].find(key.get_slice("_",1))
		if slot>=0:
			inventory.pickup(id,p,key.get_slice("_",2).to_int(),-1 if slot==2 else slot)
		return
	if key.begins_with("shop_") or key.begins_with("bench_"):
		economy.order(id,p,key.get_slice("_",0),key.substr(key.find("_")+1))
		return
	var here = terrain.cell_at(p.position)
	match key:
		"use":
			var cell = shaft(p)
			var what = focus(p)
			var pickup:int = inventory.target(p)
			if pickup:
				inventory.pickup(id,p,pickup)
			elif use_hatch(p,cell):
				_hatch(id,p,cell,"use")
			elif search.nearby(p):
				tell(bone_hint(p),"ping",id)
			elif what.begins_with("@"):
				_bribe(id,p,patrol.guards[int(what.substr(1))])
			elif what!="":
				_prop(id,p,what)
			elif intel.at_radio(p):
				tell("Click the hand holding the packet to transmit.","ping",id)
			elif not workshops.current(p).is_empty():
				workshops.use(id,p,machines[here])
			elif not fence.target(p).is_empty():
				fence.start(id,p)
			else:
				_hatch(id,p,shaft(p),"use")
		"left","right": _hand(id,p,0 if key=="left" else 1)
		"draw_bone": inventory.draw(id,p,"bone")
		"draw_bottle": inventory.draw(id,p,"bottle")
		"spare_spoon": _spoon(id,p)
		"brace": _brace(id,p)
		"bulkhead": _bulkhead(id,p)
		"cover","cycle_cover","climb": _hatch(id,p,shaft(p),key)
		"bench","bin": economy.assemble(id,p,key)
		"radio": intel.install_radio(id,p)
		"antenna": intel.install_mast(id,p)
		"press","still","mill","shovel","pick","bottle":
			tell("Visit the general store or workbench.","ping",id)
		"jump":
			if p.is_on_floor():
				p.velocity.y = 5.8
		"scatter":
			if p.position.y< -0.5 or s.dirt==0:
				tell("Take your soil to the surface first.","error",id)
			else:
				s.dirt = 0
				tell("Trouser load distributed.","dig",id)
				patrol.crime(p,28)
		"whistle":
			patrol.noise(p.position,17)
			s.busy = 1.0
			tell(s.name+" whistled. Here they come!","whistle")
		"surrender":
			punish(p,"Turned in")
