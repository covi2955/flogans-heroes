extends Node
## Start every stem together, then ride their gains. Joining a tune, switching
## lead players or walking into earshot never restarts an individual part.
const EARSHOT := 26.0
const SILENT := -80.0
var voices := {}
var game
var performance := {}
var beat := 0.0
var audible := 0.0
var check_in := 0.0

func _ready():
	game = get_parent()
	for key in game.economy.INSTRUMENTS.keys()+["claps"]:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.volume_db = SILENT
		voices[key] = player

func _start(song:Dictionary,seconds:float):
	for key in voices:
		var track:AudioStreamOggVorbis = load("res://songs/%s_%s.ogg"%[song.id,key])
		track.loop = true
		voices[key].stream = track
		voices[key].volume_db = SILENT
	_seek(seconds)

func _seek(seconds:float):
	for player in voices.values():
		player.play(seconds)
	check_in = 1.0

func _near(pos:Vector3) -> float:
	var distance:float = game.me.position.distance_to(pos)
	var level := 1.0-smoothstep(3.0,EARSHOT,distance)
	if (pos.y< -0.7)!=(game.me.position.y< -0.7):
		level *= 0.18
	return level

func _mix(dt:float):
	var gains := {}
	for p in game.players.values():
		if p.state.play_slot>=0:
			var item:String = p.state.hands[p.state.play_slot]
			gains[item] = maxf(gains.get(item,0.0),_near(p.position))
	var loudest := 0.0
	var weight := 0.0
	for gain in gains.values():
		weight += gain*gain
		loudest = maxf(gain,loudest)
	audible = loudest
	var crowd := 0.0
	for g in game.patrol.guards:
		if g.get("clapping",false):
			crowd += _near(g.pos)
	gains.claps = minf(crowd,1.6)
	var master:float = game.music.gain/sqrt(maxf(1.0,weight))
	if game.comms.speaking or game.players.values().any(func(p): return p.state.talk>0):
		master *= 0.4
	for key in voices:
		var voice:AudioStreamPlayer = voices[key]
		var level:float = master*gains.get(key,0.0)
		var smooth := move_toward(voice.volume_linear,level,dt*6.0)
		voice.volume_db = linear_to_db(maxf(smooth,0.0001))

func update(dt:float):
	if not game.clock.has("band"):
		if not performance.is_empty():
			for player in voices.values():
				player.stop()
			performance = {}
		beat = 0.0
		audible = 0.0
		return
	var song:Dictionary = game.band.song(game.me)
	var length:float = song.beats*60.0/song.bpm
	var time:float = fposmod(game.clock.elapsed-game.clock.band.start,length)
	if performance!=game.clock.band:
		performance = game.clock.band.duplicate()
		_start(song,time)
	_mix(dt)
	var reference:AudioStreamPlayer = voices.harmonica
	var position := reference.get_playback_position()
	# A guest receives 15 snapshots per second. Use the local audio clock
	# between them and correct only substantial drift, together on all tracks.
	check_in -= dt
	var drift := wrapf(time-position,-length/2.0,length/2.0)
	if check_in<=0.0:
		if absf(drift)>0.15:
			_seek(time)
			position = time
		else:
			check_in = 1.0
	beat = position*song.bpm/60.0
