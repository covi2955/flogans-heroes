extends RefCounted
## A shared survey for terrain, scenery, vehicles and missions. These authored
## coordinates are the same on every peer. No map data enters snapshots.
const EXTENT := 105
const TOWN := Vector3(0, 0, -66)
const CONTACT := Vector3(-6, 0, -90)
const FARM := Vector3(55, 0, -62)
const AIRPORT := Vector3(-62, 0, -65)
const DEPOT := Vector3(-70, 0, 0)
const MOTOR_POOL := Vector3(10, 0, -23)
const VIP := Vector3(0, 0, 87)
const CRASH_SITES := [Vector3(-61, 0, 61), Vector3(0, 0, 49), Vector3(61, 0, 61)]
const CLEARING := 14.0
const ROAD_HALF := 3.0
const SIGNS := {
	Vector3(-5, 0, -29): ["↑  TOWN", "←  DEPOT", "→  FARM"],
	Vector3(5, 0, -51): ["↑  MARKET", "←  AIRFIELD", "→  FARM"],
	Vector3(-60, 0, -29): ["↑  AIRFIELD", "↓  DEPOT", "→  CAMP"],
	Vector3(56, 0, -29): ["↑  FARM", "←  CAMP"],
	Vector3(-5, 0, 66): ["←  DEPOT", "→  FARM"],
}
# Each line is [x0, z0, x1, z1], sorted along one axis. The southern loop
# reaches all three meadows and the rendezvous without crossing the wire.
const ROADS := [
	Vector4(0, -101, 0, -7),
	Vector4(-65, -24, 61, -24),
	Vector4(-65, -65, -65, 61),
	Vector4(-65, -56, 61, -56),
	Vector4(-65, 61, 61, 61),
	Vector4(61, -56, 61, 61),
	Vector4(0, 49, 0, 87),
]


static func road_distance(p: Vector3) -> float:
	var best := INF
	for r: Vector4 in ROADS:
		var dx := maxf(r.x - p.x, p.x - r.z)
		var dz := maxf(r.y - p.z, p.z - r.w)
		best = minf(best, maxf(dx, dz))
	return best


static func reserved(p: Vector3) -> bool:
	var x := absf(p.x)
	if x < 27 and absf(p.z) < 21:
		return true
	if absf(x - 31) < 3 and p.z >= -22 and p.z < -5:
		return true # Orchard, nuts and forage on both sides of the camp.
	if x < 21 and absf(p.z - TOWN.z) < 12:
		return true
	if p.distance_squared_to(CONTACT) < 52:
		return true
	if absf(p.x - MOTOR_POOL.x) < 10 and absf(p.z - MOTOR_POOL.z) < 8:
		return true
	if absf(p.x - FARM.x) < 17 and absf(p.z + 68) < 16:
		return true
	if absf(p.x - AIRPORT.x) < 23 and absf(p.z + 76) < 24:
		return true
	if absf(p.x - DEPOT.x) < 16 and absf(p.z) < 15:
		return true
	for sign_at: Vector3 in SIGNS:
		if p.distance_squared_to(sign_at) < 12:
			return true
	for site: Vector3 in CRASH_SITES:
		if p.distance_squared_to(site) < (CLEARING + 2) ** 2:
			return true
	return p.distance_squared_to(VIP) < (CLEARING + 2) ** 2 or road_distance(p) < ROAD_HALF + 1.65
