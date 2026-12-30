extends SceneTree
## Run via tests/network.sh. Each instance owns a real ENet socket.
var game
var server
var joiner
var stage = 0
var cell = Vector3i(-4,-1,3)
var late = false
var limit = 0
func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	server = args.has("host")
	joiner = args.has("dig")
	late = args.has("late")
	game = load("res://camp.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.host_save = false
	game.ui.resume.button_pressed = false
	game.ui.port.text = "32047"
	game.ui.nickname.text = args[0]
	game.ui.code.text = "tester"
	game.ui.address.text = "127.0.0.1"
	game.start("host" if server else "join")
	limit = Time.get_ticks_msec()+22000
	if server:
		game.stock.wood=8
		print("SERVER_READY")
	while Time.get_ticks_msec()<limit:
		await process_frame
		if not is_instance_valid(game):
			push_error("Session lost")
			quit(1)
			return
		if not game.active:
			continue
		var now = Time.get_ticks_msec()
		if server:
			if game.terrain.cells.has(cell) and game.terrain.cells[cell].braced and stage==0:
				print("BRACE_CONFIRMED")
				stage = 1
			if stage==1 and game.stock.booze==1 and game.players.size()==6:
				print("PASS host")
				await create_timer(2.0).timeout
				await finish()
				return
		elif joiner:
			if stage==0:
				print("DIG_REQUEST")
				game.link.act("dig")
				stage = 1
			if stage==1 and game.me.position.y < -2.7 and game.me.state.busy<=0:
				game.link.act("brace")
				stage = 2
			if stage==2 and game.terrain.cells.has(cell) and game.terrain.cells[cell].braced and game.stock.booze==1:
				print("PASS dig")
				await create_timer(1.2).timeout
				await finish()
				return
		elif late and stage==0 and game.players.size()==6 and game.terrain.cells.has(cell) and game.terrain.cells[cell].braced and game.stock.wood==7:
			game.link.act("drink")
			stage=1
		elif stage==1 and game.stock.booze==1 and game.me.state.drunk>0:
			print("PASS late")
			await create_timer(1.3).timeout
			await finish()
			return
		elif not late and game.stock.booze==1 and game.players.size()==6:
			print("PASS ",args[0])
			await create_timer(1+float(args[0])*0.08).timeout
			await finish()
			return
	push_error("Network timeout stage %d"%stage)
	quit(1)

func finish():
	# Disconnect notifications can start new sounds as other peers exit.
	# Release the scene and allow the audio thread to drain before shutdown.
	game.multiplayer.multiplayer_peer.close()
	game.queue_free()
	await create_timer(0.3).timeout
	quit()
