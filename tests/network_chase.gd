extends SceneTree
## Run via tests/network_chase.sh. Only the client attempts the theft,
## throws the ball and catches it. Both sides must observe the sequence.
const BENCH := Vector3(8.32,0.03,-0.94)
const GUARD := Vector3(2,0,-0.94)
enum Stage { SETUP, STARTLE, WHISTLE, RUN, FADE_OUT, BLACK, FADE_IN, KLINK, THROW, CATCH, RELEASE }
var stage := Stage.SETUP
var game
var host: bool
var role: String
var thief

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	role = args[0]
	host = role=="host"
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.ui.port.text = args[1]
	game.ui.nickname.text = role
	game.ui.code.text = "pursuit"
	game.ui.address.text = "127.0.0.1"
	game.start("host" if host else "join")
	if host and game.active:
		game.klink_seconds = 5
		for guard in game.patrol.guards:
			guard.bribe = 90.0
		print("SERVER_READY")

	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if not is_instance_valid(game):
			break
		if not game.active:
			continue
		var guard = game.patrol.guards[0]
		if stage == Stage.SETUP:
			prepare(guard)
			continue
		if not is_instance_valid(thief):
			break
		var s = thief.state
		if stage in [Stage.THROW,Stage.CATCH] and not s.has("ball"):
			break
		match stage:
			Stage.STARTLE:
				if guard.chase=="startle" and guard.shock>0 and s.wanted and s.capture==0 and s.jail==0 and s.get("wanted_for")=="Stealing wood":
					stage = Stage.WHISTLE
			Stage.WHISTLE:
				if guard.chase=="whistle" and guard.speed==0 and s.wanted:
					stage = Stage.RUN
			Stage.RUN:
				if guard.chase=="run" and guard.pos.distance_to(GUARD)>1 and s.wanted:
					stage = Stage.FADE_OUT
			Stage.FADE_OUT:
				if s.capture>0 and s.fade>0 and s.jail==0 and thief.position.distance_to(BENCH)<0.5:
					stage = Stage.BLACK
			Stage.BLACK:
				var hidden = not thief.model.visible if host else game.ui.blackout.modulate.a>=0.99
				if s.fade>=0.99 and hidden:
					stage = Stage.FADE_IN
			Stage.FADE_IN:
				if s.jail>0 and s.fade>0 and s.fade<1 and thief.position.distance_to(game.world.jail)<0.5:
					stage = Stage.KLINK
			Stage.KLINK:
				var shown = thief.model.visible if host else game.ui.blackout.modulate.a==0 and not game.ui.inventory.visible
				if shown and s.capture==0 and s.jail>0 and s.ball.held and game.stock.caught==1 and game.stock.wood==0:
					if not host:
						game.yaw = 0.0
						game.tilt = 0.0
						game.link.act("ball")
					stage = Stage.THROW
			Stage.THROW:
				if not s.ball.held and s.ball.bounces>=1 and s.ball.vel.z>0 and s.ball.time>=0.4:
					if not host:
						game.link.act("ball")
					stage = Stage.CATCH
			Stage.CATCH:
				if s.ball.held and s.ball.streak==1:
					stage = Stage.RELEASE
			Stage.RELEASE:
				if s.jail==0 and not s.has("ball") and thief.position.distance_to(game.world.release_pos)<0.5:
					print("PASS ",role," saw pursuit, fade, Klink, rubber ball catch and release")
					if host:
						await create_timer(1.0).timeout
					game.multiplayer.multiplayer_peer.close()
					game.queue_free()
					await create_timer(0.3).timeout
					quit()
					return
	push_error("%s failed at %s" % [role,Stage.keys()[stage]])
	quit(1)

func prepare(guard):
	if host:
		for p in game.players.values():
			if p.state.name=="thief":
				thief = p
				thief.warp(BENCH)
				guard.pos = GUARD
				guard.yaw = -PI/2
				guard.bribe = 0.0
				guard.pause = 60.0
				stage = Stage.STARTLE
	elif game.me.position.distance_to(BENCH)<0.5:
		thief = game.me
		game.yaw = 0.0
		game.tilt = -0.38
		game.link.act("use")
		stage = Stage.STARTLE
