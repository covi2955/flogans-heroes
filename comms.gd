extends Node
## Push-to-talk only. The capture bus is muted locally, PCM frames are
## downsampled to 12 kHz, and playback is spatial at the speaker's position.
var capture:AudioEffectCapture
var mic:AudioStreamPlayer
var outputs = {}
var muted := false
var speaking := false

func talk(down:bool):
	if speaking == down:
		return
	speaking = down
	if down:
		if not mic:
			AudioServer.add_bus()
			var bus = AudioServer.bus_count-1
			AudioServer.set_bus_name(bus,"Radio")
			AudioServer.set_bus_mute(bus,true)
			capture = AudioEffectCapture.new()
			AudioServer.add_bus_effect(bus,capture)
			mic = AudioStreamPlayer.new()
			mic.bus = "Radio"
			mic.stream = AudioStreamMicrophone.new()
			add_child(mic)
		capture.clear_buffer()
		mic.play()
	elif mic:
		mic.stop()

func _process(_dt):
	if not speaking:
		return
	var count = roundi(AudioServer.get_mix_rate()*0.04)
	while capture.can_get_buffer(count):
		var frames = capture.get_buffer(count)
		var data = PackedByteArray()
		data.resize(960)
		for i in 480:
			var sample = frames[int(i*count/480.0)]
			data.encode_s16(i*2,clampi(roundi((sample.x+sample.y)*16383),-32767,32767))
		get_parent().link.speak(data)

func receive(id,p,data):
	var game = get_parent()
	if game.link.host:
		p.state.talk = 0.25
		for i in range(0,960,12):
			if absi(data.decode_s16(i))>15000:
				game.patrol.noise(p.position,8.0)
				break
	if muted or p.local:
		return
	if not is_instance_valid(outputs.get(id)):
		var source = AudioStreamPlayer3D.new()
		source.stream = AudioStreamGenerator.new()
		source.stream.mix_rate = 12000
		source.stream.buffer_length = 0.24
		source.max_distance = 18.0
		source.unit_size = 5.0
		source.position.y = 1.5
		p.add_child(source)
		source.play()
		outputs[id] = source
	var stream = outputs[id].get_stream_playback()
	if stream and stream.can_push_buffer(480):
		var samples = PackedVector2Array()
		for i in 480:
			samples.append(Vector2.ONE * (data.decode_s16(i*2)/32768.0))
		stream.push_buffer(samples)

func _exit_tree():
	talk(false)
	if mic and AudioServer.get_bus_index("Radio")>0:
		AudioServer.remove_bus(AudioServer.get_bus_index("Radio"))
