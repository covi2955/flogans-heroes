extends Node
## Short, original foley synthesized once at startup. No files or audio capture needed.
## Each layer is [onset, length, amplitude, start Hz, end Hz, texture].
## Texture > 0 adds filtered noise. Negative texture modulates pitch with noise.

const HZ := 22050
const CUES := {
	"dispatch": [
		[0,0.11,0.28,720,192,0.65],
		[0.09,0.09,0.32,921,245,0.61],
		[0.18,0.14,0.32,660,113,0.68],
		[0.22,0.61,0.28,1568,1561,0],
		[0.22,0.34,0.13,3201,3138,0],
	],
	"radio": [
		[0,0.28,0.22,2200,530,1],
		[0.08,0.13,0.24,831,834,0.02],
		[0.26,0.26,0.25,835,831,0.03],
		[0.58,0.11,0.23,831,835,0.02],
		[0.72,0.19,0.18,1950,500,1],
	],
	"dig": [
		[0,0.14,0.42,189,54,0.27],
		[0.01,0.15,0.51,3700,184,1],
		[0.07,0.18,0.34,1200,210,1],
		[0.19,0.09,0.20,1730,170,1],
	],
	"bark": [
		[0,0.15,0.53,337,109,-0.34],
		[0,0.143,0.33,681,249,-0.26],
		[0.015,0.13,0.22,1381,452,0.46],
		[0.182,0.188,0.47,324,118,-0.33],
		[0.182,0.171,0.30,645,205,-0.32],
	],
	"alarm": [
		[0,0.32,0.27,471,782,-0.011],
		[0,0.32,0.12,958,1580,0],
		[0.34,0.32,0.29,471,782,-0.011],
		[0.34,0.32,0.12,958,1580,0],
	],
	"wood": [
		[0,0.067,0.42,1932,411,0.82],
		[0,0.121,0.33,420,189,-0.07],
		[0.053,0.055,0.33,2485,175,0.82],
		[0.07,0.158,0.36,213,81,0.13],
		[0.123,0.072,0.24,2355,390,0.86],
	],
	"drink": [
		[0,0.13,0.32,238,688,-0.06],
		[0.03,0.323,0.25,809,387,1],
		[0.13,0.128,0.39,189,691,-0.05],
		[0.251,0.17,0.38,188,489,-0.05],
	],
	"collapse": [
		[0,0.18,0.49,2014,142,1],
		[0,0.82,0.61,96,31,0.52],
		[0.08,0.61,0.55,390,41,1],
		[0.14,0.54,0.48,117,54,0.4],
		[0.19,0.168,0.31,1796,135,1],
		[0.36,0.245,0.44,538,105,1],
		[0.52,0.25,0.39,1653,325,1],
		[0.67,0.19,0.28,471,145,1],
	],
	"coin": [
		[0,0.153,0.22,1864,1862,0],
		[0,0.122,0.14,3739,3710,0.04],
		[0.044,0.23,0.19,2556,2551,0],
		[0.044,0.092,0.08,4838,4822,0],
	],
	"ping": [
		[0,0.182,0.21,865,853,0],
		[0,0.107,0.09,1741,1713,0.03],
	],
	"whistle": [
		[0,0.30,0.18,1582,2147,-0.015],
		[0,0.30,0.12,1615,2180,-0.015],
		[0,0.34,0.11,2760,1180,1],
	],
	"step": [
		[0,0.106,0.084,133,46,0.34],
		[0.011,0.084,0.072,1670,130,1],
	],
	"error": [
		[0,0.187,0.22,216,112,-0.04],
		[0,0.174,0.15,408,214,-0.04],
	],
	"hiccup": [
		[0,0.085,0.31,132,410,-0.057],
		[0,0.096,0.235,270,820,-0.066],
		[0.084,0.097,0.225,408,145,-0.02],
		[0.1,0.098,0.16,754,121,0.88],
	],
	"hammer": [
		[0,0.072,0.56,2513,677,0.89],
		[0,0.195,0.38,228,115,0.08],
		[0,0.146,0.11,1761,1654,0],
		[0.135,0.142,0.28,185,128,0.15],
	],
	"ladder": [
		[0,0.115,0.301,340,129,0.36],
		[0.134,0.109,0.286,387,178,0.46],
		[0.24,0.105,0.29,451,202,0.38],
	],
	"boing": [
		[0,0.316,0.28,638,128,-0.02],
		[0,0.289,0.21,676,156,-0.02],
		[0.12,0.224,0.16,149,360,-0.014],
	],
	"jail": [
		[0,0.178,0.58,209,59,0.31],
		[0,0.11,0.44,3946,372,0.87],
		[0.011,0.539,0.21,845,831,0.02],
		[0.014,0.397,0.16,1195,1189,0.04],
		[0.24,0.143,0.41,1877,564,0.78],
		[0.247,0.22,0.24,531,517,0.13],
	],
	"rumble": [
		[0,0.125,0.28,258,52,0.53],
		[0.004,0.36,0.40,89,32,-1.8],
		[0.012,0.45,0.27,60,37,-1.1],
		[0.021,1.95,1.35,282,41,1],
		[0.10,0.63,0.18,113,45,-2.7],
		[0.152,0.88,0.67,426,89,1],
		[0.315,1.8,1.20,166,43,1],
		[0.488,0.74,0.60,246,48,1],
		[0.93,1.58,0.7,136,46,1],
	],
	"debris": [
		[0,0.069,0.46,3880,476,1],
		[0.018,0.245,0.29,2250,635,1],
		[0.041,0.96,0.37,1075,127,1],
		[0.114,0.131,0.25,1709,642,1],
		[0.19,0.65,0.25,1360,466,1],
		[0.347,0.14,0.21,1849,410,1],
		[0.51,0.22,0.16,2657,680,1],
		[0.672,0.18,0.108,3420,430,1],
		[0.797,0.19,0.068,1426,580,1],
		[1.035,0.22,0.066,2364,395,1],
	],
}

var _players := {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 3721
	for key in CUES:
		var voice := AudioStreamPlayer.new()
		voice.name = key
		voice.stream = _synthesize(CUES[key],key=="rumble")
		voice.max_polyphony = 1 if key in ["rumble","debris"] else 3
		add_child(voice)
		_players[key] = voice
	_rng.randomize()

func play(key: String) -> void:
	var voice: AudioStreamPlayer = _players.get(key)
	if not voice:
		return
	voice.pitch_scale = _rng.randf_range(0.92,1.075)
	voice.play()

# The crack and scattering debris drop off faster than the rolling boom.
# Keep the nearer impact when two synchronized blasts arrive together.
func detonate(distance: float) -> void:
	var rumble: AudioStreamPlayer = _players.rumble
	var debris: AudioStreamPlayer = _players.debris
	var gain := 1.0 / sqrt(1.0 + pow(distance/54.0,2))
	if rumble.playing and rumble.get_playback_position()<0.06 and rumble.volume_linear>=gain:
		return
	rumble.volume_linear = gain
	debris.volume_linear = 1.0 / sqrt(1.0 + pow(distance/20.0,2))
	rumble.play()
	debris.play()

func _synthesize(layers: Array, muffle := false) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	for layer in layers:
		var first := int(layer[0] * HZ)
		var count := int(layer[1] * HZ)
		if first + count > mix.size():
			mix.resize(first + count)
		var level: float = layer[2]
		var low: float = layer[3]
		var high: float = layer[4]
		var texture: float = layer[5]
		var filtered := 0.0
		var phase := 0.0
		for i in count:
			var progress := float(i) / count
			var hz := lerpf(low,high,progress)
			var noise := _rng.randf_range(-1.0,1.0)
			filtered = lerpf(filtered,noise,clampf(TAU*hz/HZ,0.035,1.0))
			var envelope := minf(i/44.0,1.0) * (1.0-progress) * (1.0-progress)
			var sample := filtered
			if texture<1.0:
				phase += TAU * hz * (1.0 + minf(texture,0)*noise) / HZ
				sample = lerpf(sin(phase),filtered,maxf(0,texture))
			mix[first+i] += level * envelope * sample
	if muffle:
		# Roll off more treble as the echoes recede.
		var low := 0.0
		for i in mix.size():
			low = lerpf(low,mix[i],0.196 / (1.0 + 1.8*i/HZ))
			mix[i] = low
	var pcm := PackedByteArray()
	pcm.resize(mix.size()*2)
	for i in mix.size():
		pcm.encode_s16(i*2,int(clampf(mix[i],-1.0,1.0)*23000.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = HZ
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav
