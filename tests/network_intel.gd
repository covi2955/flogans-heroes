extends SceneTree
## Run with tests/network_intel.sh. Only the host positions the courier and
## changes the clock. All actions come from the client through the normal RPCs.
const DESK := Vector3(12, 0.05, -9)
const CONTACT := Vector3(-20, 0.05, -52)
const NOTICE := "Another player collected a plank."
enum Stage { SETUP, ARRIVAL, FEED, COPYING, ESCAPE, HANDOFF, SCORE, EMOTE, STOP, ROLL, SEARCH, BRIBE, RECALL }
var stage := Stage.SETUP
var game
var courier
var host: bool
var role: String

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	role = args[0]
	host = role == "host"
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.ui.port.text = args[1]
	game.ui.nickname.text = role
	game.ui.code.text = "courier"
	game.ui.address.text = "127.0.0.1"
	game.start("host" if host else "join")
	if host and game.active:
		for guard in game.patrol.guards:
			guard.bribe = 90.0
		print("SERVER_READY")

	var deadline := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if not is_instance_valid(game):
			break
		if not game.active:
			continue
		if stage == Stage.SETUP:
			prepare()
			continue
		if not is_instance_valid(courier):
			break
		var s = courier.state
		var data = game.intel.data
		var popup = game.ui.opportunities
		match stage:
			Stage.ARRIVAL:
				if popup.current=="general" and popup.card.is_visible_in_tree():
					game.ui.notice(NOTICE)
					stage = Stage.FEED
			Stage.FEED:
				# Let the HUD process a regular notice on both peers. It must
				# not replace the event or steal the courier's controls.
				if game.ui.feed.text==NOTICE and popup.current=="general" and popup.card.is_visible_in_tree():
					if not host:
						game.link.act("use")
					stage = Stage.COPYING
			Stage.COPYING:
				if s.task == "dossier" and s.packet == "" and game.intel.available() == "dossier":
					stage = Stage.ESCAPE
			Stage.ESCAPE:
				if s.packet == "dossier" and s.task == "" and data.claimed == game.intel.visit_id() and data.score == 0:
					if popup.current!="" or popup.card.visible:
						continue
					if host:
						# Wait for the guest to confirm dismissal while the
						# general is still here, before advancing the clock.
						if s.emote!="salute":
							continue
						# Departure should only remove unclaimed dossiers.
						game.clock.time = 511.0
						courier.warp(CONTACT)
					else:
						game.link.act("emote_salute")
					stage = Stage.HANDOFF
			Stage.HANDOFF:
				if courier.position.distance_to(CONTACT) < 0.5 and game.intel.age() < 0 and s.packet == "dossier":
					if not host:
						game.tilt = -0.12
						game.link.act("use")
					stage = Stage.SCORE
			Stage.SCORE:
				if s.packet == "" and credited_once() and s.busy <= 0:
					if not host:
						# Retry after the action cooldown so the empty-handed
						# request reaches the handoff logic.
						game.link.act("use")
						await create_timer(0.6).timeout
						game.link.act("emote_paper")
					stage = Stage.EMOTE
			Stage.EMOTE:
				if s.emote == "paper" and s.hand == "paper":
					if not host:
						game.link.act("emote_paper")
					stage = Stage.STOP
			Stage.STOP:
				if s.emote == "" and credited_once():
					if host:
						game.me.warp(Vector3.ZERO)
						courier.warp(Vector3(-2,0.02,-23))
						game.sound_alarm()
						game.clock.wait = 1.2
					stage = Stage.ROLL
			Stage.ROLL:
				if game.clock.phase=="ROLL CALL" and game.clock.wait>0 and game.search.data.is_empty():
					stage = Stage.SEARCH
			Stage.SEARCH:
				if game.clock.phase=="SEARCH" and game.search.data.get("dogs",[]).size()==2:
					if not host:
						game.yaw = PI
						game.link.act("use")
					stage = Stage.BRIBE
			Stage.BRIBE:
				if game.stock.bones==0 and game.search.data.get("dogs",[]).any(func(d): return d.bribe>0):
					if host:
						await create_timer(0.35).timeout
						courier.warp(Vector3.RIGHT)
					stage = Stage.RECALL
			Stage.RECALL:
				if game.clock.phase=="FREE" and game.search.data.is_empty() and credited_once():
					print("PASS ", role, " saw event popup, dismissal on claim, delivery, one team award, emotes, search, bone and recall")
					if host:
						await create_timer(1.0).timeout
					game.multiplayer.multiplayer_peer.close()
					game.queue_free()
					await create_timer(0.3).timeout
					quit()
					return
	push_error("%s failed at %s" % [role, Stage.keys()[stage]])
	quit(1)

func prepare():
	if host:
		for p in game.players.values():
			if p.state.name == "courier":
				courier = p
				game.clock.time = 456.0
				courier.warp(DESK)
				stage = Stage.ARRIVAL
	elif game.me.position.distance_to(DESK) < 0.5 and game.intel.available() == "dossier":
		courier = game.me
		game.yaw = 0.0
		game.tilt = -0.27
		stage = Stage.ARRIVAL

func credited_once() -> bool:
	var data = game.intel.data
	return data.score == game.intel.VALUES.dossier and data.handed == 1 and data.sent == 0 and game.stock.cash == game.intel.SPY_PAY.dossier
