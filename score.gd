extends AudioStreamPlayer
## An external file takes precedence over the bundled track.
const FILE := "Mind-the-Floor.mp3"
var gain := 0.42
var game

func _ready():
	game = get_parent()
	for path in ["user://"+FILE, OS.get_executable_path().get_base_dir().path_join(FILE)]:
		if FileAccess.file_exists(path) and load_mp3(path):
			return
	if ResourceLoader.exists("res://"+FILE):
		_start(load("res://"+FILE))

func load_mp3(path:String, persist:=false) -> bool:
	var file = FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>48*1024*1024:
		return false
	var data = file.get_buffer(file.get_length())
	file.close()
	var track = AudioStreamMP3.load_from_buffer(data)
	if not track or track.get_length()<=0:
		return false
	if persist:
		var output = FileAccess.open("user://"+FILE,FileAccess.WRITE)
		if not output:
			return false
		output.store_buffer(data)
		output.close()
	_start(track)
	return true

func _start(track:AudioStreamMP3):
	stream = track
	track.loop = true
	volume_db = -55.0
	play()

func _process(dt):
	if not stream:
		return
	var target = linear_to_db(maxf(0.0001,gain))-5
	if game.active:
		target -= 6+game.band_audio.audible*22.0
		if game.me.position.y < -1:
			target -= 3
		if game.comms.speaking or game.players.values().any(func(p): return p.state.talk>0):
			target -= 10
	volume_db = move_toward(volume_db,target,dt*(68 if volume_db>target else 19))
