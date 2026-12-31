extends RefCounted
## Camouflage is selected by the location of the top of the shaft. Only the
## installed tier travels over the network. The local terrain supplies the finish.
const Region = preload("res://region.gd")
const COSTS := [0, 1, 3, 5]
const RATINGS := [0, 50, 75, 90]
const TITLES := {
	"Camp building": ["Loose boards", "Barracks rug", "Fitted floorboards"],
	"Camp yard": ["Duckboards", "Canvas tarp", "Packed soil"],
	"Woods": ["Split logs", "Pine boughs", "Living sod"],
	"Town": ["Packing lid", "Cellar doors", "Storm grate"],
	"Underground": ["Mine planks", "Rock paving", "False bedrock"],
}
const IRON := Color("40494d")
const BRASS := Color("e6ac4b")
const OAK := Color("b8713c")
const LINEN := Color("ffe0a0")


static func zone(cell: Vector3i) -> String:
	if cell.y < -1:
		return "Underground"
	var x := absi(cell.x)
	var z := absi(cell.z)
	# The camp is 16 by 12 voxels, with huts centered at (±4, ±3).
	if x < 8 and z < 6:
		if absi(x - 4) < 2 and absi(z - 3) < 2:
			return "Camp building"
		return "Camp yard"
	if x <= 5 and absf(cell.z * 3 - Region.TOWN.z) <= 10:
		return "Town"
	return "Woods"


static func title(cell: Vector3i, tier: int) -> String:
	return TITLES[zone(cell)][tier - 1] if tier > 0 and tier < COSTS.size() else "Uncovered"


static func cost(tier: int) -> int:
	return COSTS[tier] if tier >= 0 and tier < COSTS.size() else 0


static func rating(tier: int) -> int:
	return RATINGS[tier] if tier >= 0 and tier < RATINGS.size() else 0


# Draw on the existing ground, with no additional collider. The best finishes
# leave the original floorboards, wheel ruts or sod visible through the seams.
static func draw(batch, p: Vector3, cell: Vector3i, tier: int) -> void:
	var area := zone(cell)
	if tier == 1:
		_timber(batch, p, area)
	elif tier == 2:
		match area:
			"Camp building": _rug(batch, p)
			"Camp yard": _tarp(batch, p)
			"Woods": _boughs(batch, p)
			"Town": _cellar(batch, p)
			"Underground": _paving(batch, p)
	elif area == "Town":
		_grate(batch, p)
	else:
		_flush(batch, p, area)


static func _timber(batch, p: Vector3, area: String) -> void:
	var slats := 6
	var across := false
	var color := OAK
	match area:
		"Camp yard":
			slats = 9
			across = true
			color = Color("c68a56")
		"Woods":
			slats = 8
			color = Color("744c2e")
		"Town":
			color = Color("dc9952")
		"Underground":
			slats = 5
			across = true
			color = Color("9e6544")
	var width := 1.8 / slats
	batch.box(p + Vector3.UP * 0.012, Vector3(1.8, 0.024, 1.8), Color("493628"))
	for i in slats:
		var x := (i + 0.5) * width - 0.9
		var center := p + Vector3(x, 0.04, 0) if not across else p + Vector3(0, 0.04, x)
		var size := Vector3(width - 0.016, 0.046, 1.8)
		if across:
			size = Vector3(size.z, size.y, size.x)
		batch.box(center, size, color.darkened((i * 7 % 5) * 0.05))
		if area == "Woods":
			batch.box(center + Vector3.UP * 0.034, Vector3(width * 0.69, 0.026, 1.74), color.lightened(0.08))
		for side in [-1, 1]:
			var end: Vector3 = (Vector3.RIGHT if across else Vector3.BACK) * (side * 0.76)
			batch.box(center + end + Vector3.UP * 0.028, Vector3(0.036, 0.014, 0.036), IRON)
	if area == "Town":
		for s in [-1, 1]:
			var a := Vector3(0.86, 0, s * 0.86)
			var b := Vector3(-0.06, 0, s * 0.06)
			var top: Vector3 = p + Vector3.UP * (0.08 + 0.001 * s)
			batch.quad(top - a - b, top + a - b, top + a + b, top - a + b, OAK)
			batch.quad(top - a + b, top + a + b, top + a - b, top - a - b, OAK)
	if area == "Underground":
		for s in [-1, 1]:
			batch.box(p + Vector3(s * 0.74, 0.074, 0), Vector3(0.096, 0.03, 1.8), IRON)
	_handle(batch, p + Vector3(-0.59, 0.082, 0))


static func _handle(batch, p: Vector3) -> void:
	batch.box(p, Vector3(0.088, 0.026, 0.22), IRON)
	batch.box(p + Vector3.UP * 0.018, Vector3(0.035, 0.022, 0.16), BRASS)


static func _rug(batch, p: Vector3) -> void:
	var blue := Color("365f78")
	batch.box(p + Vector3.UP * 0.018, Vector3(1.9, 0.036, 2.12), blue)
	for side in [-1, 1]:
		for stripe in [0.77, 0.9]:
			batch.box(p + Vector3(0, 0.038, side * stripe), Vector3(1.9, 0.008, 0.062), LINEN)
		for i in 17:
			batch.box(p + Vector3((i - 8) * 0.11, 0.017, side * 1.11), Vector3(0.07, 0.014, 0.1), LINEN)
	var c := p + Vector3.UP * 0.039
	for i in 3:
		var u := Vector3.RIGHT * (0.59 - i * 0.16)
		var v := Vector3.BACK * (0.47 - i * 0.14)
		batch.quad(c - u, c - v, c + u, c + v, [LINEN, blue, Color("bc553f")][i])
		c.y += 0.003


static func _tarp(batch, p: Vector3) -> void:
	var fabric := Color("777b43")
	batch.box(p + Vector3.UP * 0.022, Vector3(1.83, 0.044, 1.87), fabric.darkened(0.18))
	batch.box(p + Vector3.UP * 0.042, Vector3(1.74, 0.018, 1.78), fabric)
	batch.box(p + Vector3(0.33, 0.052, -0.41), Vector3(0.35, 0.008, 0.28), fabric.lightened(0.22))
	for x in [-0.82, 0.82]:
		for z in [-0.83, 0.0, 0.83]:
			var pin := p + Vector3(x, 0.064, z)
			batch.box(pin, Vector3(0.082, 0.022, 0.082), BRASS)
			batch.box(pin + Vector3.UP * 0.014, Vector3(0.046, 0.02, 0.046), IRON)


static func _boughs(batch, p: Vector3) -> void:
	batch.box(p + Vector3.UP * 0.018, Vector3(1.8, 0.036, 1.8), Color("527447"))
	for i in 5:
		var origin := p + Vector3((i - 2) * 0.35, 0.048, 0)
		var sign_z := -1 if i % 2 else 1
		batch.box(origin, Vector3(0.042, 0.035, 1.83), Color("725439"))
		for j in 5:
			var base := origin + Vector3(0, 0.003 * i, (j - 2.3) * 0.344 * sign_z)
			var tip := base + Vector3(0, 0.084, 0.49 * sign_z)
			for s in [-1, 1]:
				var outer := base + Vector3(0.33 * s, 0.029, 0.055 * sign_z)
				var green := Color("325d51").lerp(Color("82a24e"), ((3 * i + j) % 5) * 0.23)
				batch.tri(base, outer, tip, green)
				batch.tri(base, tip, outer, green)


static func _cellar(batch, p: Vector3) -> void:
	batch.box(p + Vector3.UP * 0.024, Vector3(1.86, 0.048, 1.86), IRON)
	for s in [-1, 1]:
		for i in 4:
			var at := p + Vector3((i + 0.5) * s * 0.218, 0.052, 0)
			batch.box(at, Vector3(0.21, 0.024, 1.74), Color("467b71").darkened(i * 0.04))
		for z in [-0.56, 0.56]:
			batch.box(p + Vector3(s * 0.66, 0.077, z), Vector3(0.52, 0.035, 0.075), IRON)
		_handle(batch, p + Vector3(s * 0.15, 0.083, 0))


static func _grate(batch, p: Vector3) -> void:
	batch.box(p + Vector3.UP * 0.022, Vector3(1.84, 0.044, 1.84), IRON)
	batch.box(p + Vector3.UP * 0.044, Vector3(1.62, 0.012, 1.62), Color("202d31"))
	for x in range(-4, 5):
		batch.box(p + Vector3(x * 0.18, 0.061, 0), Vector3(0.08, 0.042, 1.73), IRON)
	for z in [-0.8, 0.0, 0.8]:
		batch.box(p + Vector3(0, 0.07, z), Vector3(1.83, 0.042, 0.086), IRON.lightened(0.12))


static func _paving(batch, p: Vector3) -> void:
	for x in range(-1, 2):
		for z in range(-2, 3):
			var tint := Color("ac8464").darkened(0.046 * posmod(3 * x + z, 5))
			batch.box(p + Vector3(x * 0.6, 0.024, z * 0.36), Vector3(0.58, 0.048, 0.343), tint)


static func _flush(batch, p: Vector3, area: String) -> void:
	var clasp := p + Vector3(-0.75, 0.017, 0.72)
	if area == "Camp building":
		for x in range(-3, 3):
			for side in [-1, 1]:
				var nail := p + Vector3((x + 0.5) * 0.3, 0.01, 0.86 * side)
				batch.box(nail, Vector3(0.024, 0.009, 0.024), IRON)
	elif area == "Woods":
		for i in 3:
			var flower := clasp + Vector3(0.18 * i, 0.043, -0.23 + 0.09 * (i % 2))
			batch.box(flower, Vector3(0.025, 0.11, 0.025), Color("638740"))
			batch.box(flower + Vector3.UP * 0.056, Vector3(0.094, 0.032, 0.094), LINEN)
			batch.box(flower + Vector3.UP * 0.075, Vector3(0.045, 0.023, 0.045), BRASS)
	else:
		for i in 7:
			var pos := p + Vector3((i - 3) * 0.19, 0.015, 0.77 - 0.19 * ((i * 3) % 5))
			var dust := Color("ba8a55") if area == "Camp yard" else Color("825037")
			batch.box(pos, Vector3(0.064, 0.032, 0.043), dust.lightened(0.048 * i))
	batch.box(clasp, Vector3(0.065, 0.025, 0.094), IRON)
	batch.box(clasp + Vector3.UP * 0.016, Vector3(0.036, 0.014, 0.057), BRASS)
