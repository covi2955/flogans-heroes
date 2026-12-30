extends RefCounted
## Cosmetic runs between station models. Keep the meshes when a new snapshot
## replaces the link dictionaries. The host alone moves inventory.
const Gear = preload("res://gear.gd")
const Machine = preload("res://machine.gd")

var game
var _runs := {}


func _init(camp):
	game = camp


func render(dt: float) -> void:
	var stale := _runs.duplicate()
	for link in game.drive.links:
		if not game.machine_views.has_all([link.a,link.b]):
			continue
		var source: Machine = game.machine_views[link.a]
		var target: Machine = game.machine_views[link.b]
		var key := [link.kind,source.get_instance_id(),target.get_instance_id()]
		stale.erase(key)
		if not _runs.has(key):
			var run := Run.new()
			game.add_child(run)
			run.build(link.kind,source,target)
			_runs[key] = run
		_runs[key].animate(dt,link)
	for key in stale:
		_runs[key].queue_free()
		_runs.erase(key)


class Run extends Node3D:
	const STEEL := Color("404856")
	const INK := Color("252a34")
	const BRASS := Color("ffc151")
	const RAIL := Color("32867f")
	const HALF_WIDTH := 0.182
	var _mesh := Gear.new()
	var _strips: Array[Node3D] = []
	var _parcel: Node3D
	var _path := PackedVector3Array()
	var _length := 0.0
	var _phase := 0.0
	var _deck := 0.427
	var _lift_in := 0.0
	var _lift_out := 0.0

	func build(kind: String, source: Machine, target: Machine) -> void:
		position = source.position
		var delta := target.position-source.position
		if kind=="belt":
			_belt(delta)
		else:
			_conveyor(delta,source.kind=="bin",target.kind=="bin")
		_mesh.finish()

	func animate(dt: float, link: Dictionary) -> void:
		# The conveyor treads and shaft clasps coast only while torque is
		# available. A stopped conveyor keeps its package where the host left it.
		if link.powered:
			_phase = fposmod(_phase+dt*1.6,1.0)
			for strip in _strips:
				strip.position = strip.basis.x*_phase
		if _parcel:
			_parcel.visible = link.item!=""
			if _parcel.visible:
				_move_parcel(clampf(link.phase,0,1)*_length)

	func _move_parcel(distance: float) -> void:
		# Lift over the lip of each box. A bin is taller than a table tray.
		var lift := _lift_in*(1.0-smoothstep(0.0,0.37,distance))
		lift += _lift_out*(1.0-smoothstep(0.0,0.37,_length-distance))
		for i in _path.size()-1:
			var step := _path[i+1]-_path[i]
			if distance<=step.length() or i==_path.size()-2:
				_parcel.position = _path[i]+step.normalized()*distance+Vector3.UP*(_deck+0.13+lift)
				_parcel.rotation.y = -atan2(step.z,step.x)
				return
			distance -= step.length()

	# One moving mesh for all the uniformly spaced marks on each strand.
	# Its local X unit is one repeat, so looping never needs a new mesh.
	func _strip(step: Vector3) -> Node3D:
		var strip := Node3D.new()
		add_child(strip)
		strip.rotation.y = -atan2(step.z,step.x)
		strip.scale.x = step.length()
		_strips.append(strip)
		return strip

	func _belt(delta: Vector3) -> void:
		var pitch := delta.length()/maxi(2,roundi(delta.length()/0.79))
		var heading := delta.normalized()
		var across := heading.cross(Vector3.UP)
		var tilt := Vector3(0,-atan2(delta.z,delta.x),0)
		var height := Machine.PULLEY_HEIGHT+(0.078 if delta.z!=0 else 0.0)
		for side in [-1,1]:
			var anchor: Vector3 = Vector3.UP*height+across*(side*Machine.PULLEY_RADIUS)
			_mesh.block(self,anchor+delta*0.5,Vector3(delta.length(),0.061,0.026),INK,tilt)
			_mesh.block(self,anchor+delta*0.5+Vector3.UP*0.018,Vector3(delta.length(),0.009,0.028),Color("9b603c"),tilt)
			var strip := _strip(heading*side*pitch)
			var start := anchor if side>0 else anchor+delta
			var local := strip.basis.inverse()*start
			for i in roundi(delta.length()/pitch):
				_mesh.block(strip,local+Vector3.RIGHT*i,Vector3(0.078/pitch,0.064,0.038),BRASS)

	func _conveyor(delta: Vector3, from_bin: bool, to_bin: bool) -> void:
		# Stagger crossing tracks so perpendicular feeds do not flicker.
		if delta.z!=0:
			_deck += 0.048
		_lift_in = (0.936 if from_bin else 0.552)-_deck
		_lift_out = (0.936 if to_bin else 0.552)-_deck
		# Output is on the right, input on the left. For the opposite direction
		# route around the front instead of sending boxes through the table.
		var start_x := 0.81 if from_bin else Machine.TRAY_X+0.25
		var end_x := 0.81 if to_bin else Machine.TRAY_X+0.25
		if delta.x>0 or (delta.x<0 and from_bin and to_bin):
			_path.append(Vector3(start_x*signf(delta.x),0,Machine.TRAY_Z))
			_path.append(delta+Vector3(-end_x*signf(delta.x),0,Machine.TRAY_Z))
		else:
			var z := 1.0 if delta.x!=0 else signf(delta.z)
			var end_z := 1.0 if delta.x!=0 else -z
			var start := Vector3(0.49 if from_bin else Machine.TRAY_X,0,
				z*0.35 if from_bin else Machine.TRAY_Z+z*0.244)
			var end := delta+Vector3(-0.49 if to_bin else -Machine.TRAY_X,0,
				end_z*0.35 if to_bin else Machine.TRAY_Z+end_z*0.244)
			var turn := 0.708 if delta.x!=0 else delta.z*0.5
			_path.append_array([start,Vector3(start.x,0,turn),Vector3(end.x,0,turn),end])
		for i in _path.size()-1:
			_lane(_path[i],_path[i+1],i>0,i<_path.size()-2)
		_parcel = Node3D.new()
		_parcel.name = "Delivery"
		add_child(_parcel)
		_mesh.parcel(_parcel,Vector3.ZERO)

	func _lane(a: Vector3, b: Vector3, bend_in: bool, bend_out: bool) -> void:
		var axis := a.direction_to(b)
		var side := axis.cross(Vector3.UP)
		var tilt := Vector3(0,-atan2(axis.z,axis.x),0)
		_length += a.distance_to(b)
		if bend_in:
			_mesh.block(self,a+Vector3.UP*(_deck-0.066),Vector3(0.37,0.132,0.37),STEEL)
			a += axis*HALF_WIDTH
		if bend_out:
			b -= axis*HALF_WIDTH
		var span := a.distance_to(b)
		var center := (a+b)*0.5+Vector3.UP*_deck
		_mesh.block(self,center-Vector3.UP*0.058,Vector3(span,0.116,HALF_WIDTH*2),INK,tilt)
		for signum in [-1,1]:
			var at: Vector3 = center+side*HALF_WIDTH*signum
			_mesh.block(self,at-Vector3.UP*0.04,Vector3(span,0.139,0.032),RAIL,tilt)
			_mesh.block(self,at+Vector3.UP*0.024,Vector3(span,0.016,0.037),BRASS,tilt)
		if span<0.32:
			return
		var legs := ceili(span/1.48)
		var height := _deck-0.09
		for i in legs:
			var foot := a.lerp(b,(i+0.5)/legs)
			_mesh.block(self,foot+Vector3.UP*(height/2),Vector3(0.084,height,0.282),STEEL,tilt)
			_mesh.block(self,foot+Vector3.UP*0.037,Vector3(0.144,0.074,0.322),INK,tilt)
		# Painted chevrons stay readable when the treads are idle.
		var arrows := maxi(1,roundi(span/0.72))
		for i in arrows:
			var mark := a.lerp(b,(i+0.5)/arrows)+Vector3.UP*(_deck+0.014)
			for signum in [-1,1]:
				_mesh.block(self,mark+side*0.058*signum,Vector3(0.048,0.008,0.149),BRASS,
					tilt-Vector3.UP*0.58*signum)
		var count := maxi(2,roundi(span/0.154))
		var pitch := span/count
		var strip := _strip(axis*pitch)
		var start := strip.basis.inverse()*(a+Vector3.UP*(_deck+0.004))
		for i in count:
			_mesh.block(strip,start+Vector3.RIGHT*i,Vector3(0.026/pitch,0.009,0.322),STEEL)
