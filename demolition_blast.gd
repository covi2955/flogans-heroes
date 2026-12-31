extends Node3D
## Local rendering of a single, time-stamped demolition event. No damage or
## game RNG. A joining peer can reconstruct the whole cloud at any age.
const LIFETIME := 11.0
const WAVE_SPEED := 240.0
var _heard := false
var _distance := -1.0

func sample(age:float, game) -> Vector3:
	_draw_cloud(age,game.daylight())
	if _distance<0:
		_distance = game.me.position.distance_to(position)
	var since := age - _distance/WAVE_SPEED
	if not _heard and since>=0:
		_heard = true
		if since<0.42:
			game.sounds.detonate(_distance)
	return shake(since,_distance)

# A short, sharp kick and a slower aftershock. Return camera angles so
# standing against a wall never moves the eye through it.
static func shake(since:float,meters:float) -> Vector3:
	if since<=0 or since>=1.85:
		return Vector3.ZERO
	var strength := 0.048/(1.0+meters/48.0)
	var pulse := (exp(-3.35*since)+0.25*exp(-6.0*absf(since-0.56)))
	var envelope := smoothstep(0.,0.033,since)*(1.-smoothstep(1.0,1.85,since))
	var pitch := sin(since*49.)+0.39*sin(since*87.)
	return strength*pulse*envelope*Vector3(pitch,0.51*cos(62.*since),0.35*sin(32.*since))

const PLUME = preload("res://plume.gdshader")
const UP := Vector3.UP
var _cloud:MultiMesh
var _count := 0
var _light := OmniLight3D.new()
var _day := 1.0

func _ready():
	# Share a single draw call for the ash column, rolling cap, shrapnel
	# and dust. Reserve enough for all phases overlapping on the first beat.
	var lobe := SphereMesh.new()
	lobe.radius = 1.
	lobe.height = 2.
	lobe.radial_segments = 12
	lobe.rings = 6
	var view := MultiMeshInstance3D.new()
	var paint := ShaderMaterial.new()
	paint.shader = PLUME
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud = MultiMesh.new()
	_cloud.transform_format = MultiMesh.TRANSFORM_3D
	_cloud.use_custom_data = true
	_cloud.mesh = lobe
	_cloud.instance_count = 256
	_cloud.visible_instance_count = 0
	view.multimesh = _cloud
	add_child(view)
	_light.light_color = Color("ffb245")
	_light.omni_range = 29.
	add_child(_light)

func _puff(at:Vector3,radii:Vector3,heat:float,tone:float,rotation:=Basis.IDENTITY):
	if radii.x<.012:
		return
	var axes := rotation * Basis.from_scale(radii)
	_cloud.set_instance_transform(_count,Transform3D(axes,at))
	_cloud.set_instance_custom_data(_count,Color(heat,tone,_day))
	_count += 1

static func _arm(angle:float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func _draw_cloud(age:float,day:float):
	_day = day
	_count = 0
	var height := 0.7+22.5*(1.-exp(-age*0.96))+age*1.22
	var crown := UP*height+Vector3(.32,0,.18)*age
	var radius := 1.-exp(-3.75*age)
	_light.position.y = height*.4
	_light.light_energy = 11.*exp(-age*3.72)
	_light.visible = age<1.45
	if age<3.8:
		_burst(age)
	_column(age,crown,radius)
	_cap(age,crown,radius)
	_cloud.visible_instance_count = _count

func _burst(t:float):
	# An expanding skirt of dust, close to the ground and well below
	# the rising fire. Its center clears to reveal the wrecked building.
	for i in 28:
		var a := i*TAU/28.
		var size := (1.-smoothstep(1.0,3.35+.4*sin(i*52.),t))*(1.-exp(-6.*t))
		var at := _arm(a)*((11.+2.45*cos(7.*i))*(1.-exp(-t*3.72))+t*1.6)
		at.y = -.55+t*(.42+.3*cos(i*9.))
		_puff(at,Vector3(2.41,1.28+.36*sin(4.*i),2.43)*size,.67*exp(-4.28*t),.58+.25*sin(7.*i))
	if t>=2.65:
		return
	for i in 33:
		var arm := _arm(i*2.39996)
		var speed := 8.0+4.1*sin(13.*i)
		var lift := 16.+7.*cos(3.81*i)
		var point := arm*speed*t+UP*t*(lift-12.5*t)
		if point.y<-.75:
			continue
		var direction := (arm*speed+UP*(lift-25.*t)).normalized()
		var rot := Basis(Quaternion(UP,direction))
		if i%3==0:
			# Tumbling fragments.
			_puff(point,Vector3(.18,.51,.24),0.,.0,rot*Basis(Vector3.RIGHT,t*9.))
		else:
			_puff(point,Vector3(.079,.78,.079),.99-.24*t,.3,rot)
			for j in range(1,4):
				var trail := point-direction*(.81*j)
				var size := .145*(4.-j)*(1.-smoothstep(.54,1.52,t))
				_puff(trail,Vector3.ONE*size,.88-.16*j-.28*t,.12)
	if t<.88:
		var flash := (2.6+7.62*(1.-exp(-6.*t)))*(1.-smoothstep(.28,.86,t))
		_puff(UP*(.58+t*2.),Vector3(1.,.86,1.)*flash,1.-.65*t,.24)

func _column(t:float,top:Vector3,growth:float):
	for i in 26:
		var f := (i+1.)/28.
		var angle := i*2.4+t*.54
		var width := 3.65+1.62*cos(TAU*f)+.51*sin(i*4.68)
		var shrink := 1.-smoothstep(3.5+2.41*f,6.54+2.95*f,t)
		var at := top*f+_arm(angle)*(1.32+.58*sin(i*6.18))*growth
		at.y += .55*sin(i*2.95+t*3.)
		var heat := (.85+.15*sin(i*4.5))*exp(-t*.64)+f*.16
		_puff(at,Vector3(.95,1.28,.95)*width*growth*shrink,heat,.11+.1*sin(i*4.1))
	# Thin, cooler collar wraps around the stem beneath the fiery cap.
	var size := smoothstep(.48,1.14,t)*(1.-smoothstep(2.2,4.75,t))
	if size>0.:
		for i in 24:
			var a := i*TAU/24.
			var at := top*.56+_arm(a)*(4.4+t*1.82)
			at.y += sin(3.*a+.4*t)*.37
			_puff(at,Vector3(1.87,.46+.15*cos(i*21.),1.87)*size,.0,.91)

func _cap(t:float,top:Vector3,growth:float):
	# Outer billows roll upward over a bright inner rim. Cool from the
	# top down, then break the silhouette apart and let the last ash drift.
	var open := growth*(.7+.3*smoothstep(.42,2.05,t))
	var fade := 1.-smoothstep(6.,10.3,t)
	var fire := 1.-smoothstep(.12,4.38,t)
	_puff(top,Vector3(10.6,7.1,10.6)*open*fade,.59*fire,.08)
	for i in 16:
		var angle := TAU*i/16.
		var arm := _arm(angle+.025*t)
		var wave := .5+.5*sin(4.37*i)
		var roll := clampf(t*.82-.81+wave*.85,-.9,2.7)
		var spread := (7.1+1.41*cos(roll)+1.65*wave+.74*t)*open
		var at := top+arm*spread
		at.y += (-1.6+3.22*sin(roll)+wave*1.64)*open
		var dissolve := 1.-smoothstep(6.28+wave*1.47,9.18+wave*1.82,t)
		var size := (4.18+1.51*wave)*open*dissolve
		_puff(at,Vector3(1.12,.95,1.1)*size,(.36+.18*wave)*fire,.09+.22*wave)
		var rim := top+arm.rotated(UP,.21)*(spread+.41)
		rim.y -= (2.94+1.27*wave)*open
		_puff(rim,Vector3(1.02,.83,1.02)*size*.71,(.74+.18*wave)*fire,.05)
		var crown := top+arm*.53*spread
		crown.y += (3.59+wave*1.49)*open
		_puff(crown,Vector3.ONE*size*.81,(.28+.20*wave)*fire,.18+.27*wave)
