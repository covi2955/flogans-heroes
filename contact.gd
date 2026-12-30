extends "res://actor.gd"
## A local costume on the same articulated rig as the prisoners and guards.

const COAT := Color("bd864c")
const FELT := Color("324361")
const LEATHER := Color("703922")

func _person() -> void:
	_shirt = COAT
	super._person()
	_mesh.loft(_body, Vector3.ZERO, [
		Vector4(-0.238,0.622,0.445,0), Vector4(0.044,0.54,0.4,0)], COAT)
	_box(_body, Vector3(0,0.336,-0.178), Vector3(0.19,0.357,0.027), ECRU)
	_box(_body, Vector3(0,0.341,-0.196), Vector3(0.052,0.336,0.013), Color("a53637"))
	for side in [-1, 1]:
		_box(_body, Vector3(side * 0.113,0.356,-0.203), Vector3(0.104,0.405,0.04),
			COAT.lightened(0.2), Vector3(0,0,-side * 0.365))
		_mesh.loft(_elbows[(side + 1) / 2], Vector3.ZERO, [
			Vector4(-0.212,0.165,0.188,0), Vector4(0,0.17,0.18,0)], COAT)
		_mesh.bulb(_body, Vector3(side * 0.085,-0.048,-0.201), Vector3.ONE * 0.038, BOOT)
	# Small leather dispatch case with two brass catches.
	var case := _pivot(carry_palm(), "Briefcase", Vector3(0.006,-0.194,-0.052))
	case.rotation.z = -0.144
	case.rotation.x = -0.18
	_box(case, Vector3.ZERO, Vector3(0.166,0.277,0.44), LEATHER)
	_box(case, Vector3(0,0.191,0), Vector3(0.044,0.046,0.19), INK)
	for side in [-1, 1]:
		_box(case, Vector3(0,0.153,0.082 * side), Vector3(0.04,0.066,0.031), INK)
		_box(case, Vector3(0.081,0.07,0.132 * side), Vector3(0.022,0.078,0.054), GOLD)


func _face() -> void:
	super._face()
	# A dipped fedora and dark glasses.
	var hat := _pivot(_head, "Fedora", Vector3(0,0.194,-0.013))
	hat.rotation.z = -0.069
	_mesh.loft(hat, Vector3.ZERO, [Vector4(-0.017,0.757,0.78,0),
		Vector4(0.014,0.746,0.78,0)], FELT, 12)
	_mesh.loft(hat, Vector3.ZERO, [Vector4(0.009,0.597,0.652,0),
		Vector4(0.221,0.493,0.536,0), Vector4(0.239,0.426,0.47,0)], FELT, 12)
	_mesh.loft(hat, Vector3.ZERO, [Vector4(0.018,0.605,0.661,0),
		Vector4(0.089,0.577,0.627,0)], INK, 12)
	_box(_head, Vector3(0,0.068,-0.275), Vector3(0.412,0.025,0.052), INK)
	for side in [-1, 1]:
		_box(_head, Vector3(0.215 * side,0.069,-0.158), Vector3(0.025,0.03,0.262), INK)
		_mesh.bulb(_head, Vector3(0.113 * side,0.051,-0.269), Vector3(0.192,0.143,0.064), INK)
		_box(_head, Vector3(0.113 * side - 0.026,0.068,-0.3), Vector3(0.025,0.061,0.006),
			Color("7594a0"), Vector3(0,0,-0.48))


func _process(dt: float) -> void:
	animate(dt, 0.0, false, 0.0, false, "")
	_head.rotation.y += 0.41 * sin(_clock * 1.14)
