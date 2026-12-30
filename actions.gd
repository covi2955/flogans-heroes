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
		if g.phase!="" or g.chase!="":
			continue
		var d = g.pos+Vector3.UP*(0.6 if g.dog else 1.45)-origin
		if d.length()<3.4 and d.normalized().dot(forward)>maxf(best,0.45) and clear_line(origin,origin+d):
			best = d.normalized().dot(forward)
			found = "@"+str(i)
	return found

func describe(id:String) -> String:
	if id.is_empty():
		return ""
	if id.begins_with("@"):
		var g = patrol.guards[int(id.substr(1))]
		if g.bribe>0:
			return "%s  •  Distracted for %ds" % [g.label,ceili(g.bribe)]
		return "E   Give Pickles a bone" if g.dog else "E   Bribe %s   $%d" % [g.label,5 if g.label=="Otto" else 8]
	var prop = world.props[id]
	if prop.max>0:
		var left = prop.max - damage.get(id,0)
		if left==0:
			return prop.title+"   •   Wrecked"
		return "E   Steal plank   /   %s   •   %s" % [prop.title,"LAST SUPPORT!" if left==1 else str(left)+" supports left"]
	match prop.kind:
		"stash": return "E   Take daily supplies" if stock.stash else "Supplies return at midnight"
		"intel": return "E   Commandant’s desk"
		"spy": return "E   American spy"
		"mess": return "E   Take a soup bone"
		"duty": return "E   Report for extra duty"
		"klink": return "E   Bail out a friend   $6"
		"sign": return "TAB   Read the field book"
		"buyer": return "E   Sell all bricks ($4) and toys ($12)"
		"shop": return "E   5 planks $6    /    4   Shovel $18    /    5   Bottle $3"
		"rescue": return "E   Carry the airman to safety"
		"escape": return "E   Hand over airman   +$25"
	return ""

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
	var spot = center(cell)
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

func _dig(id,p):
	var here = terrain.cell_at(p.position)
	var target = dig_target(p)
	var above = p.position.y > -0.65
	var upward = not above and target.y>here.y
	var open_top = above or target.y==0
	if (open_top and here==intel.data.antenna) or ((upward or above) and here==intel.data.radio) or (not above and target.y<here.y and target==intel.data.radio):
		tell("Radio equipment blocks this shaft.","error",id)
		return
	if open_top and not can_open(here):
		tell("Obstruction above. Try the middle of a clear floor.","error",id)
		return
	if (not open_top and not terrain.can_dig(target)) or (not above and not terrain.cells.has(here)):
		tell("No firm footing here.","error",id)
		return
	if (upward and terrain.cells[here].open) or (not upward and terrain.cells.has(target) and (target.y==here.y and not above or terrain.cells[target].open)):
		tell("Already dug. Look at a wall, floor or ceiling.","error",id)
		return
	if p.state.dirt>=8:
		tell("Pockets full. G to scatter soil outside or feed a press.","error",id)
		return
	patrol.crime(p,48)
	if p.state.jail>0:
		return
	patrol.noise(p.position,6.0 if stock.shovel else 3.2)
	if upward:
		if target.y<0:
			terrain.dig(target,false)
		terrain.dig(here,true)
	else:
		terrain.dig(target,above or target.y<here.y)
	p.state.dirt += 1
	p.state.busy = 0.34 if stock.shovel else 0.78
	stock.dug += 1
	dirty = true
	tell("Fresh excavation   /   Right click to shore with one plank","dig",id)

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
		tell("Need one plank. E at a bunk, bench or tower.","error",id)
	else:
		stock.wood -= 1
		terrain.brace(cell)
		dirty = true
		p.state.hand = "plank"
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
			tell("E opens a hatch from above. Step off at a landing.","error",id)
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
	tell("Hatch open. E to conceal again.","wood",id)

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
		p.state.hand = "plank"
	tunnels.set_door(edge,close)
	dirty = true
	p.state.busy = 0.5
	tell("Bulkhead disguised. Check for other routes!" if close else "Bulkhead open. Raids can pass through.","hammer" if build else "wood",id)

func room_free(p,cell:Vector3i) -> bool:
	if not terrain.cells.has(cell) or machines.has(cell) or cell==intel.data.radio:
		return false
	var room = terrain.cells[cell]
	return absf(p.position.y-cell.y*3)<0.45 and room.braced and not room.open

func _build(id,p,kind):
	var cell = terrain.cell_at(p.position)
	var recipe = RECIPES[kind]
	if not room_free(p,cell):
		tell("Build in a braced underground room without a ladder.","error",id)
	elif stock.wood<recipe.cost:
		tell("Need %d planks."%recipe.cost,"error",id)
	else:
		stock.wood -= recipe.cost
		machines[cell] = {"kind":kind,"remaining":0.0}
		tell(recipe.title+" built. E to start a batch.","hammer")

func _work(id,p,job):
	if job.remaining>0:
		tell("Already running.","error",id)
		return
	if job.kind=="press":
		if p.state.dirt<1:
			tell("Dig up some soil for the press.","error",id)
			return
		p.state.dirt -= 1
	elif job.kind=="mill":
		if stock.wood<1:
			tell("Need a plank for the toy.","error",id)
			return
		stock.wood -= 1
	job.remaining = float(RECIPES[job.kind].time)
	patrol.noise(p.position,7.0)
	tell("Production started.","hammer",id)

func _bribe(id,p,g):
	var cost = 5 if g.label=="Otto" else 8
	if g.bribe>0:
		return
	if g.dog:
		if stock.bones<1:
			tell("Try the mess hall for a bone.","error",id)
			return
		stock.bones -= 1
		p.state.hand = "bone"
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

func _buy(id,key):
	var cost = {"use":6,"shovel":18,"bottle":3}[key]
	if key=="shovel" and stock.shovel:
		return
	if stock.cash<cost:
		tell("Not enough money.","error",id)
		return
	stock.cash -= cost
	match key:
		"use": stock.wood += 5
		"shovel": stock.shovel = true
		"bottle": stock.booze += 1
	tell("Purchase added to shared stock.","coin")

func _prop(id,p,what):
	var prop = world.props[what]
	if prop.max>0:
		var count = damage.get(what,0)
		if count>=prop.max:
			return
		if patrol.stop_theft(p):
			return
		stock.wood += 1
		damage[what] = count+1
		world.set_damage(what,count+1)
		p.state.hand = "plank"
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
		"spy": intel.deliver(id,p,false)
		"stash":
			if stock.stash and not patrol.stop_theft(p):
				stock.wood += 3
				stock.stash = false
				tell("Three planks secured.","wood")
		"mess":
			if stock.bones_at>clock.elapsed:
				tell("Next soup bone in %ds"%ceili(stock.bones_at-clock.elapsed),"error",id)
			else:
				stock.bones += 1
				stock.bones_at = clock.elapsed+30
				tell("Bone secured. Find Pickles.","bark",id)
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
		"shop": _buy(id,"use")
		"buyer":
			var money = 4*stock.goods + 12*stock.toys
			stock.goods = 0
			stock.toys = 0
			stock.sales += money
			stock.cash += money
			tell("Export receipts   +$%d"%money,"coin")
		"rescue":
			if can_rescue():
				p.state.rescued = true
				tell("Airman aboard! Take him north to the resistance.","ping")
			else:
				tell("No one waiting for extraction.","error",id)
		"escape":
			if p.state.rescued:
				stock.cash += 25
				stock.rescues += 1
				p.state.rescued = false
				stock.next_pow = clock.elapsed+60
				tell("Airman safe! The resistance paid $25.","coin")
			else:
				tell("Pick up an airman beside the barracks.","ping",id)
		"sign": tell("Hold Tab for your field book.","ping",id)

func can_rescue():
	return clock.elapsed>=stock.next_pow and not players.values().any(func(p): return p.state.rescued)

func act(id:int,key:String):
	if not players.has(id):
		return
	var p = players[id]
	var s = p.state
	if s.capture>0:
		return
	if s.jail>0:
		if key=="ball":
			balls.act(p)
		return
	if s.busy>0:
		return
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
	s.busy = 0.23
	var here = terrain.cell_at(p.position)
	match key:
		"use":
			var cell = shaft(p)
			var what = focus(p)
			if use_hatch(p,cell):
				_hatch(id,p,cell,"use")
			elif search.nearby(p):
				search.bribe(p)
			elif what.begins_with("@"):
				_bribe(id,p,patrol.guards[int(what.substr(1))])
			elif what!="":
				_prop(id,p,what)
			elif intel.at_radio(p):
				intel.send(id,p)
			elif p.position.y < -1 and machines.has(here):
				_work(id,p,machines[here])
			else:
				_hatch(id,p,shaft(p),"use")
		"dig": _dig(id,p)
		"brace": _brace(id,p)
		"bulkhead": _bulkhead(id,p)
		"cover","cycle_cover","climb": _hatch(id,p,shaft(p),key)
		"press","still","mill": _build(id,p,key)
		"radio": intel.install_radio(id,p)
		"antenna": intel.install_mast(id,p)
		"shovel","bottle":
			if focus(p)=="shop":
				_buy(id,key)
		"drink":
			if stock.booze<1:
				tell("Out of spirits. Build a still.","error",id)
				return
			stock.booze -= 1
			s.drunk = minf(45,s.drunk+26)
			s.hand = "bottle"
			s.busy = 1.0
			tell("Perfectly shober.","drink",id)
		"jump":
			if p.is_on_floor():
				p.velocity.y = 5.8
		"scatter":
			if p.position.y< -0.5 or s.dirt==0:
				tell("Take your soil to the surface first.","error",id)
			else:
				s.dirt = 0
				s.hand = "dirt"
				tell("Trouser load distributed.","dig",id)
				patrol.crime(p,28)
		"whistle":
			patrol.noise(p.position,17)
			s.busy = 1.0
			tell(s.name+" whistled. Here they come!","whistle")
		"surrender":
			punish(p,"Turned in")
