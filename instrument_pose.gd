extends Node3D
## A single instrument and its moving parts, shared by the world and camera
## rigs. Each wrist target is relative to the instrument, in unscaled metres.

var item := ""
var wrists: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var palms: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _view := false
var _notes: Array[Node3D] = []

func build(mesh, kind: String, first_person: bool) -> void:
	item = kind
	_view = first_person
	mesh.perform(self, item)
	if not _view:
		const BRASS := Color("ffb52e")
		var note := Node3D.new()
		add_child(note)
		mesh.bulb(note,Vector3(-0.023,-0.042,0),Vector3(0.083,0.057,0.039),BRASS,Vector3.BACK*0.36)
		mesh.block(note,Vector3(0.008,0.016,0),Vector3(0.021,0.119,0.024),BRASS)
		mesh.block(note,Vector3(0.032,0.053,0),Vector3(0.062,0.023,0.024),BRASS,Vector3.BACK*-0.48)
		_notes.append(note)
	mesh.finish()
	if not _view:
		_notes[0].get_node("Facets").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_notes.append(_notes[0].duplicate())
		add_child(_notes[1])

func play(beat: float, mouth: Vector3) -> void:
	var swing := sin(PI * beat)
	var tap := cos(TAU * beat)
	match item:
		"harmonica":
			# Slide to a different reed, then open the cup on the right.
			position = mouth + Vector3(0,-0.003,-0.044)
			if _view:
				position = Vector3(0,-0.113,-0.226)
				rotation.x = 0.72
			position.x += 0.025 * swing + 0.009 * tap
			wrists[0] = Vector3(-0.145,-0.031,0.0)
			wrists[1] = Vector3(0.159+0.018*tap,-0.035,-0.009)
			palms[0] = Basis(Vector3.UP, -PI/2)
			palms[1] = Basis(Vector3.UP, PI/2 + tap*0.36)
		"guitar":
			_mount(Vector3(0.135,0.292,-0.233),Vector3(0.075,0,-0.209),
				Vector3(0.104,-0.209,-0.418),Vector3(2.39,0,0.245))
			wrists[0] = Vector3(-0.423 + 0.047*swing,-0.04,-0.012)
			wrists[1] = Vector3(-0.04 + tap*0.018,-0.087*sin(TAU * beat),-0.124)
			palms[0] = basis * Basis(Vector3.RIGHT, PI)
			palms[1] = basis * Basis(Vector3.RIGHT, PI/2)
		"violin":
			_mount(Vector3(-0.09,0.507,-0.238),Vector3(1.256,-1.055,0),
				Vector3(0,-0.163,-0.337),Vector3(2.12,-0.39,0.065))
			wrists[0] = Vector3(-0.226 + tap*0.014,-0.017,-0.019)
			# Translate the bow along its own length, keeping the hair on the strings.
			wrists[1] = Vector3(-0.018,-0.181 + 0.09*swing,-0.087)
			$Bow.position = wrists[1]
			palms[0] = basis * Basis(Vector3.RIGHT, PI)
			palms[1] = basis
		"accordion":
			_mount(Vector3(0,0.307,-0.281),Vector3(0.01,0,-0.082),
				Vector3(0,-0.19,-0.398),Vector3(2.48,0,0.036))
			var travel := 0.044 * sin(PI * beat * 0.5)
			$Keys.position.x = 0.21 + travel
			$Bass.position.x = -0.21 - travel
			$Bellows.scale.x = 1.0 + travel/0.14
			wrists[0] = Vector3(-0.265-travel,0.033*swing,-0.068)
			wrists[1] = Vector3(0.232+travel,0.061*swing+0.019*tap,-0.121)
			palms[0] = basis * Basis(Vector3.UP, -1.21)
			palms[1] = basis * Basis(Vector3.UP, 2.16)
		"snare":
			_mount(Vector3(0,0.117,-0.374),Vector3.ZERO,
				Vector3(0,-0.254,-0.44),Vector3(0.44,0,0))
			for i in 2:
				var side := 2*i-1
				var stroke := absf(sin(PI * (beat + i*0.5)))
				wrists[i] = Vector3(side*0.229,0.173+stroke*0.036,0.124)
				var stick := $StickR if i else $StickL
				stick.position = wrists[i]
				var aim := Vector3(-side*0.553,-0.235 + stroke*0.96,-0.8).normalized()
				stick.basis = Basis(Quaternion(Vector3.FORWARD,aim))
				palms[i] = stick.basis * Basis(Vector3.UP,side*1.23)
	if _view:
		scale = Vector3.ONE * 0.55
		position.y -= tap * 0.005
	else:
		_float_notes(beat)

# Alternate two reusable eighth notes. Anchor to the torso so moving the
# instrument doesn't sweep the floating notes through the player's face.
func _float_notes(beat: float) -> void:
	var to_local_pose := transform.inverse()
	for i in 2:
		var t := fposmod((beat+i)*0.5,1.0)
		var side := 2*i-1
		var at := Vector3(side*(0.335 + t*0.18),0.68 + t*0.73,-0.215)
		var tilt := Basis.from_euler(Vector3(0.0,PI + 0.34*side,0.25*sin(TAU*t)))
		var size := maxf(0.001,smoothstep(0,0.18,t)*(1.0-smoothstep(0.57,1.0,t)))
		_notes[i].transform = to_local_pose * Transform3D(tilt.scaled(Vector3.ONE * size),at)

# The camera rig brings the playing surface into the lower part of the frame.
func _mount(at: Vector3, angle: Vector3, view_at: Vector3, view_angle: Vector3) -> void:
	position = view_at if _view else at
	rotation = view_angle if _view else angle
