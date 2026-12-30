extends Node3D
## A horizontal boundary is keyed by twice its midpoint (a+b). Exactly one
## coordinate is odd, so parallel and perpendicular doors can never alias.
const Bulkhead = preload("res://bulkhead.gd")
const Terrain = preload("res://terrain.gd")
const COST := 2

var doors := {}
var _views := {}


func set_door(edge: Vector3i, closed: bool) -> void:
	if not doors.has(edge):
		var door = Bulkhead.new()
		door.position = Vector3(edge) * Terrain.HALF
		if edge.x % 2 != 0:
			door.rotation.y = PI * 0.5
		add_child(door)
		door.build(closed)
		_views[edge] = door
	elif doors[edge] != closed:
		_views[edge].set_closed(closed)
	doors[edge] = closed


func _remove(edge: Vector3i) -> void:
	if doors.erase(edge):
		var view = _views[edge]
		remove_child(view)
		view.queue_free()
		_views.erase(edge)


func sync(data: Dictionary) -> void:
	for edge in doors.keys():
		if not data.has(edge):
			_remove(edge)
	for edge in data:
		set_door(edge, data[edge])


func animate(dt: float) -> void:
	for view in _views.values():
		view.animate(dt)


func occupied(edge: Vector3i, players: Dictionary) -> bool:
	var center := Vector3(edge) * Terrain.HALF
	for p in players.values():
		var offset: Vector3 = p.position - center
		if offset.y >= Terrain.CELL + Terrain.ROOF or offset.y + 1.79 <= 0:
			continue
		var along_x := edge.x % 2 != 0
		var normal := absf(offset.x if along_x else offset.z)
		var across := absf(offset.z if along_x else offset.x)
		if normal < 0.45 and across < Terrain.HALF + 0.32:
			return true
	return false


func discard(removed: Dictionary) -> void:
	for cell: Vector3i in removed:
		for side in Terrain.DIRECTIONS:
			_remove(cell * 2 + side)


func _ladder_open(cell: Dictionary) -> bool:
	return cell.open and not cell.hidden


# Walk actual tunnels, never the surface. Test every path at demolition time
# so a bypass, or a teammate shutting the last door, changes the outcome.
func reachable(start: Vector3i, cells: Dictionary) -> Dictionary:
	var found := {}
	if not cells.has(start):
		return found
	var stack: Array[Vector3i] = [start]
	found[start] = true
	while not stack.is_empty():
		var cell: Vector3i = stack.pop_back()
		for direction in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK, Vector3i.UP, Vector3i.DOWN]:
			var next: Vector3i = cell + direction
			if found.has(next) or not cells.has(next):
				continue
			if direction.y != 0:
				var lower: Vector3i = cell if direction.y > 0 else next
				if not _ladder_open(cells[lower]):
					continue
			elif doors.get(cell + next, false):
				continue
			found[next] = true
			stack.append(next)
	return found
