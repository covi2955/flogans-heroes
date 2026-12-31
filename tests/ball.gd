extends SceneTree
## Host-side physics in the actual Klink, with independent local and peer throws.
const DT := 1.0 / 60.0
var game
var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func check(ok, note):
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func advance(frames: int):
	for i in frames:
		game.balls.tick(DT)

func run():
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.start("solo")
	game.set_process(false)
	game.set_physics_process(false)
	var p = game.me
	game.balls.act(p)
	check(not p.state.has("ball"), "no ball outside the Klink")
	game.add_pow(2,"Sparky")
	var peer = game.players[2]
	p.state.jail = float(game.klink_seconds)
	p.warp(game.world.jail)
	peer.state.jail = float(game.klink_seconds)
	peer.warp(game.world.jail + Vector3.RIGHT*2)
	await physics_frame
	await physics_frame
	advance(1)
	game.balls.render(DT)
	var ball = p.state.ball
	check(ball.held and p.state.hands==["ball",""], "sentence starts with ball")
	game.link.act("draw_bottle")
	game.link.act("left")
	check(p.state.drunk==0 and game.stock.dug==0 and p.state.busy==0, "normal tools unavailable in jail")
	game.link.act("ball")
	game.balls.render(DT)
	check(not ball.held and ball.vel.z<0 and peer.state.ball.held, "throw forward without affecting peer")
	advance(24)
	check(ball.bounces==1 and ball.vel.z>0, "rebound off front wall")
	check(ball.pos.z>4.5 and ball.pos.z<6, "never tunnels through wall")
	game.link.act("ball")
	advance(18)
	check(ball.held and ball.streak==1, "time the catch as ball returns")
	advance(20)
	p.yaw = -PI/2
	game.link.act("ball")
	advance(34)
	check(ball.vel.x<0 and ball.bounces==1, "yaw changes aim and hits side wall")
	advance(18)
	game.link.act("ball")
	advance(5)
	check(ball.held and ball.streak==2 and ball.best==2, "catch streak and high score")
	advance(20)
	p.tilt = -1.2
	game.link.act("ball")
	advance(13)
	check(ball.vel.y>0 and ball.pos.y>0, "throw down to bounce off floor")
	advance(110)
	game.link.act("ball")
	check(ball.held and ball.streak==0 and ball.best==2, "retrieve a miss and retain best")
	advance(20)
	p.tilt = 1.35
	game.link.act("ball")
	advance(10)
	check(ball.vel.y<0 and ball.pos.y<3.2, "throw upward stays under roof")
	advance(300)
	check(ball.held and ball.streak==0, "missed ball returns automatically")
	game.act(2,"ball")
	advance(4)
	var snapshot = bytes_to_var(var_to_bytes(game.snapshot()))
	check(snapshot.players[2][4].ball.pos==peer.state.ball.pos, "peer throw replicated")
	var before = peer.state.ball.duplicate(true)
	game.link.host = false
	game.act(2,"ball")
	advance(10)
	game.balls.render(DT)
	check(before==peer.state.ball, "client does not simulate or issue its own throw")
	game.link.host = true
	p.state.jail = 0.0
	peer.state.jail = 0.0
	advance(1)
	game.balls.render(DT)
	check(not p.state.has("ball") and not peer.state.has("ball"), "balls removed on release")
	await create_timer(1.0).timeout
	print("%d rubber ball checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
