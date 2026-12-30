extends Node3D
## The host advances one independent rubber ball per sentence. All gameplay
## state travels with the pawn, including a throw in flight during a save.
const Gear = preload("res://gear.gd")
const RADIUS := 0.116
const SPEED := 12.4
const GRAVITY := 10.8
const RETURN_TIME := 5.0
const REACH := 1.35
const RETRIEVE_AFTER := 1.6
const VIEW_SCALE := 0.19

var game
var _sweep := CharacterBody3D.new()
var _views := {}

func _ready() -> void:
	game = get_parent()
	# This probe sweeps against the real cell walls, barred windows, floor
	# and furnishings. Other prisoners and their balls never obstruct it.
	_sweep.collision_layer = 0
	_sweep.collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = RADIUS
	_sweep.add_child(shape)
	add_child(_sweep)

func _ball(p) -> Dictionary:
	if not p.state.has("ball"):
		p.state.ball = {"held":true, "pos":Vector3.ZERO, "vel":Vector3.ZERO,
			"streak":0, "best":0, "bounces":0, "time":0.0, "reach":0.0, "cooldown":0.0}
	return p.state.ball

func _chest(p) -> Vector3:
	return p.position + Vector3.UP * (0.98 if p.sneak else 1.28)

func _catchable(p, ball: Dictionary) -> bool:
	return ball.bounces > 0 and ball.pos.y > 0.30 and _chest(p).distance_to(ball.pos) <= REACH

func _take(ball: Dictionary, caught: bool) -> void:
	ball.held = true
	ball.vel = Vector3.ZERO
	ball.reach = 0.0
	ball.streak = ball.streak + 1 if caught else 0
	ball.best = maxi(ball.best,ball.streak)
	ball.cooldown = 0.24

func act(p) -> void:
	if not game.link.host or p.state.jail <= 0:
		return
	var ball := _ball(p)
	if ball.cooldown > 0:
		return
	if ball.held:
		var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,p.tilt).rotated(Vector3.UP,p.yaw)
		ball.pos = _chest(p) + aim * 0.15
		ball.vel = aim * SPEED + Vector3.UP * 4.2
		ball.time = 0.0
		ball.bounces = 0
		ball.held = false
		ball.cooldown = 0.12
	elif _catchable(p,ball):
		_take(ball,true)
	elif ball.time >= RETRIEVE_AFTER:
		_take(ball,false)
	else:
		# Buffer a short reach so a click on the incoming ball works over ENet.
		ball.reach = 0.29
		ball.cooldown = 0.40
	p.state.hands[0] = "ball" if ball.held else ""

func tick(dt: float) -> void:
	if not game.link.host:
		return
	for p in game.players.values():
		if p.state.jail <= 0:
			if p.state.erase("ball") and p.state.hands[0] == "ball":
				p.state.hands[0] = ""
			continue
		var ball := _ball(p)
		ball.cooldown = maxf(0,ball.cooldown-dt)
		if not ball.held:
			ball.time += dt
			if ball.time >= RETURN_TIME:
				_take(ball,false)
			else:
				_step(ball,dt)
				if ball.reach > 0 and _catchable(p,ball):
					_take(ball,true)
				ball.reach = maxf(0,ball.reach-dt)
		p.state.hands[0] = "ball" if ball.held else ""

func _bounce(ball: Dictionary, normal: Vector3) -> void:
	var impact: float = -ball.vel.dot(normal)
	if impact <= 0:
		return
	var elasticity := 0.78 if normal.y > 0.5 else 0.92
	ball.vel = ball.vel.slide(normal) * 0.98 + normal * impact * elasticity
	if impact > 1.5:
		ball.bounces += 1

func _step(ball: Dictionary, dt: float) -> void:
	ball.vel.y -= GRAVITY * dt
	_sweep.position = ball.pos
	var remaining := dt
	# Use the rest of this frame's motion after each impact, even at a corner.
	for i in 3:
		var motion: Vector3 = ball.vel * remaining
		if motion.length_squared() < 0.0000001:
			break
		var hit := _sweep.move_and_collide(motion)
		if hit == null:
			break
		remaining *= clampf(hit.get_remainder().length()/motion.length(),0,1)
		_bounce(ball,hit.get_normal())
	ball.pos = _sweep.position
	# The rafters have no player collider. Keep high tosses under the beams.
	const RAFTER_HEIGHT := 3.18
	if ball.pos.y > RAFTER_HEIGHT - RADIUS:
		ball.pos.y = RAFTER_HEIGHT - RADIUS
		_bounce(ball,Vector3.DOWN)

func hint(p) -> String:
	var ball: Dictionary = p.state.get("ball",{})
	if ball.is_empty():
		return "LMB   Throw rubber ball"
	var action := "Throw rubber ball"
	if not ball.held:
		if _catchable(p,ball):
			action = "Catch now!"
		elif ball.time >= RETRIEVE_AFTER:
			action = "Retrieve ball"
		elif ball.reach > 0:
			action = "Reaching…"
		else:
			action = "Catch on the rebound"
	return "LMB   %s     •     Streak   %d     •     Best   %d" % [action,ball.streak,ball.best]

class BallView extends Node3D:
	var orb := Node3D.new()
	var hand: Node3D
	var held := true
	var bounces := 0
	var swing := 0.0
	var clock := 0.0

func _build(local: bool) -> BallView:
	var view := BallView.new()
	add_child(view)
	view.add_child(view.orb)
	var mesh := Gear.new()
	# A pair of contrasting bands makes the spin readable at a distance.
	var red := Color("ea3c31")
	var cream := Color("ffedb4")
	var steps := [-1.0,-0.94,-0.76,-0.56,-0.36,-0.22,-0.14,0.14,0.22,0.36,0.56,0.76,0.94,1.0]
	for i in steps.size()-1:
		var rings := []
		for y in [steps[i],steps[i+1]]:
			var width := 2.0 * RADIUS * sqrt(1.0-y*y)
			rings.append(Vector4(y*RADIUS,width,width,0))
		mesh.loft(view.orb,Vector3.ZERO,rings,cream if i in [4,8] else red,16)
	mesh.finish()
	if local:
		view.hand = _make_hand()
		view.add_child(view.hand)
	return view

func _make_hand() -> Node3D:
	var palm := Node3D.new()
	var mesh := Gear.new(true)
	var skin := Color("f0a369")
	mesh.bulb(palm,Vector3(0.022,-0.107,0.01),Vector3(0.19,0.088,0.20),skin)
	for i in 3:
		mesh.bulb(palm,Vector3(-0.094,-0.063,0.057*(i-1)),Vector3(0.056,0.134,0.06),
			skin.lightened(0.04),Vector3(0,0,0.60))
	mesh.bulb(palm,Vector3(0.095,-0.046,0.052),Vector3(0.066,0.166,0.071),skin,Vector3(-0.18,0,-0.19))
	var tilt := Vector3(0.47,0.45,0)
	mesh.bulb(palm,Vector3(0.145,-0.244,0.232),Vector3(0.155,0.164,0.60),skin,tilt)
	mesh.bulb(palm,Vector3(0.217,-0.317,0.389),Vector3(0.225,0.25,0.29),Color("417ac0"),tilt)
	mesh.bulb(palm,Vector3(0.184,-0.28,0.323),Vector3(0.239,0.254,0.13),Color("5d94cd"),tilt)
	mesh.finish()
	return palm

func render(dt: float) -> void:
	for id in _views.keys():
		if not game.players.has(id) or game.players[id].state.jail <= 0:
			_views[id].queue_free()
			_views.erase(id)
	for id in game.players:
		var p = game.players[id]
		if p.state.jail <= 0 or not p.state.has("ball"):
			continue
		if not _views.has(id):
			_views[id] = _build(p.local)
		_draw(_views[id],p,p.state.ball,dt)

func _draw(view: BallView, p, ball: Dictionary, dt: float) -> void:
	var changed := view.held != bool(ball.held)
	view.visible = p.state.get("fade",0.0) < 0.95
	view.clock += dt
	view.swing = move_toward(view.swing,0,dt*3.7)
	if changed:
		view.swing = 1.0
		if p.local and ball.held:
			game.sounds.play("ping" if ball.streak > 0 else "wood")
	if ball.bounces > view.bounces and p.local:
		game.sounds.play("boing")
	view.bounces = ball.bounces
	view.held = ball.held
	if p.local:
		var reach: float = maxf(view.swing,ball.reach*3)
		var point := Vector3(0.083,-0.054+0.002*sin(view.clock*3),-0.159)
		point += Vector3(-0.045,0.015,-0.032)*reach
		if not ball.held:
			point.y -= 0.045*(1.0-reach)
		var local_hand := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*VIEW_SCALE),point)
		view.hand.global_transform = game.cam.global_transform * local_hand.scaled(Vector3(-1,1,1))
	if ball.held:
		if p.local:
			view.orb.global_transform = view.hand.global_transform * Transform3D(Basis(Vector3.FORWARD,0.48),Vector3.ZERO)
		else:
			var palm: Node3D = p.model.carry_palm(0)
			view.orb.global_position = palm.to_global(Vector3(0,0,-0.105))
		return
	view.orb.scale = Vector3.ONE
	var weight := 1.0 if game.link.host or changed else minf(dt*35,1.0)
	view.orb.position = view.orb.position.lerp(ball.pos,weight)
	view.orb.rotate_x(dt * ball.vel.length())
