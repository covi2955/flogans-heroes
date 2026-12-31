extends SceneTree
## Exercise host authority, actual patrol perception and the exported audio.
var g
var otto
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func playback():
	var audio = g.band_audio
	for tune in g.band.SONGS:
		check(g.band.song(g.me)==tune,"N cycles the camp tunes")
		g.act(1,"left")
		g.clock.elapsed += 3.0
		g.act(1,"next_tune")
		check(g.clock.band.song==g.me.state.tune and g.band.song(g.me)==tune,"a player cannot overwrite the current song")
		audio.update(0.1)
		for key in audio.voices:
			var voice = audio.voices[key]
			check(voice.stream.loop and absf(voice.stream.get_length()-tune.beats*60.0/tune.bpm)<0.002,"loop length matches the score for %s %s"%[tune.id,key])
			check(voice.playing and absf(voice.get_playback_position()-3.0)<0.12,"all layers seek to the host clock")
			check((voice.volume_db> -60.0)==(key=="harmonica"),"only the selected part is audible")
		g.act(1,"right_stop")
		check(g.me.state.play_slot==0,"other button release does not stop music")
		g.act(1,"left_stop")
		audio.update(0.1)
		check(not audio.voices.harmonica.playing and not g.clock.has("band"),"last player stops all tracks")
		g.act(1,"next_tune")

func distraction():
	var patrol = g.patrol
	var earshot := Vector3(0,0,0)
	otto.pos = Vector3(0,0,8)
	otto.yaw = PI
	g.act(1,"left")
	patrol.tick(0.02)
	check(otto.get("musicians")==1 and otto.speed>0 and not otto.clapping,"guard leaves route to listen")
	for step in 160:
		patrol.tick(1.0/60.0)
	check(otto.get("clapping",false) and otto.speed==0,"guard stops at the edge of the band")
	check(absf(otto.yaw)<0.05 and not patrol.visible(otto,otto.pos+Vector3.BACK*3,11),"guard turns away from the background")
	check(patrol.visible(otto,earshot,11),"guard sees the performer")
	check(not patrol.guards[2].has("musicians"),"kennel dog ignores music")
	var solo:float = g.band.attention(otto)
	check(solo>=0.85 and solo<1,"modest distraction for one player")
	var edge:Vector3 = otto.pos + Vector3.FORWARD*9.6
	check(patrol.visible(otto,edge,11),"one musician leaves a distant target visible")
	var start:float = g.clock.band.start
	g.clock.elapsed += 1.0
	g.add_pow(2,"Percy")
	var second = g.players[2]
	second.state.hands = ["","harmonica"]
	second.warp(Vector3(1.4,0,0))
	g.act(2,"right")
	patrol.tick(0.02)
	check(otto.musicians==2 and g.band.attention(otto)<solo and not patrol.visible(otto,edge,11),"two musicians on the same part narrow sight further")
	check(g.clock.band.start==start,"late join does not reset song")
	second.warp(Vector3(1.4,-3,0))
	patrol.tick(0.02)
	check(otto.musicians==1,"underground music cannot distract a surface patrol")
	second.warp(Vector3(-17,0,0))
	patrol.tick(0.02)
	check(otto.musicians==1,"distant musicians do not stack")
	g.band_audio.update(0.1)
	check(g.band_audio.voices.claps.volume_db> -60,"claps are audible near the audience")
	g.clock.phase = "ROLL CALL"
	patrol.tick(0.02)
	check(not otto.has("clapping") and g.band.attention(otto)==1 and g.clock.has("band"),"roll call restores attention without muting players")
	g.clock.phase = "FREE"
	patrol.investigate(otto,earshot,true)
	patrol.tick(0.02)
	check(not otto.has("musicians") and patrol.level(otto)==patrol.Level.ALERT,"alert guards stay on task")
	patrol.dismiss(otto)
	patrol.tick(0.02)
	check(otto.get("clapping",false),"casual guard returns to band")
	g.save_game()
	g.act(1,"drop_left")
	check(g.me.state.play_slot<0 and g.clock.band.start==start,"dropping lead leaves other part playing")
	g.punish(second,"test")
	check(not g.clock.has("band") and not otto.has("musicians"),"capture clears contributions")
	g.band_audio.update(0.02)

func resume():
	var nameplate:String = g.me.state.name
	g.remove_pow(2)
	g.remove_pow(1)
	check(g.load_game(),"load a save made mid-performance")
	g.add_pow(1,nameplate)
	g.me = g.players[1]
	otto = g.patrol.guards[0]
	check(g.me.state.hands[0]=="harmonica" and g.me.state.play_slot<0 and not g.clock.has("band"),"restore instrument without a ghost performance")
	check(not otto.has("musicians") and not otto.has("clapping"),"audience resets on load")
	g.act(1,"left")
	g.patrol.tick(0.02)
	check(otto.get("clapping",false),"performance works after load")
	check(g.patrol.stop_theft(g.me) and otto.chase=="startle" and not otto.has("musicians"),"witnessing a theft breaks the distraction")
	g._process(0.02)
	g.ui.toggle_pause()
	g._process(0.02)
	check(not g.clock.has("band") and not g.band_audio.voices.harmonica.playing,"solo pause stops audio before freezing")
	g.ui.toggle_pause()

func run():
	g = load("res://camp.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.save_path = "user://band-%d.save"%OS.get_process_id()
	g.ui.resume.button_pressed = false
	g.start("solo")
	await physics_frame
	await physics_frame
	g.me.warp(Vector3.ZERO)
	g.me.state.hands = ["harmonica",""]
	otto = g.patrol.guards[0]
	for i in range(1,g.patrol.guards.size()):
		g.patrol.guards[i].bribe = 90
	playback()
	distraction()
	resume()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	await process_frame
	await create_timer(0.15).timeout
	g.queue_free()
	await create_timer(0.25).timeout
	print("%d band checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
