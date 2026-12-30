extends SceneTree
## Exercise the real capsule against the terrain mesh and covers.
const Pawn = preload("res://pawn.gd")
const Terrain = preload("res://terrain.gd")
const TOP := Vector3i(0,-1,0)
const LOWER := TOP+Vector3i.DOWN
const DT := 1.0/60.0
class Fixture extends Node3D:
	var terrain = Terrain.new()
var game := Fixture.new()
var pawn = Pawn.new()
var failures := 0
var checks := 0
var longest := 0.0

func _initialize():
	run.call_deferred()

func check(ok:bool,description:String):
	checks += 1
	if not ok:
		push_error("%s at %s (shaft %s)" % [description,pawn.position,pawn.state.ladder])
		failures += 1

func move(axis:Vector2,count:int,predict:=false):
	for i in count:
		var previous = pawn.position
		pawn.axis = axis
		pawn.input_age = 0
		pawn.walk(DT,predict)
		longest = maxf(longest,pawn.position.distance_to(previous))

func run():
	root.add_child(game)
	game.add_child(game.terrain)
	game.add_child(pawn)
	pawn.build(1,"Spoons",true)
	game.terrain.dig(TOP,true)
	pawn.warp(Vector3(0,0.04,1.47))
	await physics_frame
	await physics_frame
	move(Vector2.UP,65)
	move(Vector2.ZERO,24)
	check(pawn.state.ladder==TOP and pawn.position.y>-0.1,"walk onto the lip and catch the ladder")
	pawn.sneak = true
	move(Vector2.DOWN,20)
	check(absf(pawn.position.y+0.30)<0.06,"slow climb while crouching")
	pawn.sneak = false
	move(Vector2.DOWN,35)
	check(pawn.position.y< -1.0 and pawn.position.y> -1.7,"stop halfway down")
	check(pawn.ladder.blocks_cover(TOP),"do not install a lid over a climber")
	var held = pawn.position
	move(Vector2.ZERO,60)
	check(pawn.position.is_equal_approx(held),"release to hang still")
	pawn.state.capture = 0.5
	move(Vector2.DOWN,15)
	check(pawn.position.is_equal_approx(held),"freeze in a capture")
	pawn.state.capture = 0.0
	move(Vector2.UP,20)
	check(pawn.position.y>held.y+0.5,"reverse on the rungs")
	move(Vector2.DOWN,85)
	check(not pawn.ladder.active() and absf(pawn.position.y+3)<0.1,"step off on solid floor")
	check(not pawn.ladder.blocks_cover(TOP),"close after descending")
	game.terrain.cover(TOP,true)
	pawn.warp(Vector3(0.75,-2.99,1.0))
	move(Vector2.UP,24)
	check(pawn.ladder.active(),"approach rungs from the side")
	pawn.warp(Vector3(-0.9,-2.99,0))
	pawn.yaw = -PI/2
	move(Vector2.UP,60)
	check(pawn.ladder.can_peek(),"press against rungs to climb to a closed lid")
	check(pawn.position.y< -2.2,"hold beneath the hatch")
	check(pawn.ladder.peek(),"peek")
	var eye = pawn.position.y+1.61
	var low = pawn.ladder.camera_y(eye,DT)
	var high = pawn.ladder.camera_y(eye,1)
	check(low>eye and low<high and absf(high-0.24)<0.001,"ease eyes just above ground")
	check(absf(pawn.ladder.camera_y(eye-0.43,DT)-0.24)<0.001,"crouching does not reveal more of the peeker")
	move(Vector2.DOWN,6)
	check(not pawn.state.peeking and not pawn.ladder.can_peek(),"back down to cancel")
	move(Vector2.UP,12)
	check(pawn.ladder.peek(),"second peek")
	var friend = Pawn.new()
	game.add_child(friend)
	friend.build(2,"Kettle",false)
	friend.state = pawn.state.duplicate()
	friend.sync_pose(pawn.position,0,Vector3.ZERO)
	friend.render(1.0,true)
	check(friend.ladder.active() and friend.model.position.y>0.7 and not friend.tag.visible,"remote head clears the hatch with no floating tag")
	friend.state.fade = 1.0
	friend.render(DT,true)
	check(not friend.model.visible,"remote model fades")
	friend.free()
	game.terrain.cover(TOP,false)
	move(Vector2.ZERO,5)
	check(not pawn.state.peeking,"another player opens hatch")
	move(Vector2.UP,100)
	check(not pawn.ladder.active() and absf(pawn.position.y)<0.1,"step onto the surface")
	game.terrain.dig(LOWER,true)
	pawn.warp(Vector3(-1.1,0.01,0))
	check(pawn.ladder.enter(TOP),"grab with assist")
	move(Vector2.DOWN,158)
	check(pawn.state.ladder==LOWER and pawn.position.y< -3.4,"cross an intermediate landing")
	move(Vector2.DOWN,96)
	check(not pawn.ladder.active() and absf(pawn.position.y+6)<0.1,"reach lowest floor")
	check(pawn.ladder.enter(LOWER),"grab from below")
	move(Vector2.UP,158,true)
	check(pawn.state.ladder==TOP and pawn.position.y> -2.7,"continue upward on stacked ladders")
	move(Vector2.DOWN,28,true)
	move(Vector2.ZERO,10,true)
	check(pawn.ladder.active(),"hold at landing")
	pawn.warp(Vector3(0.30,-2.975,0))
	check(not pawn.ladder.active() and not pawn.state.peeking,"warp clears traversal state")
	check(pawn.ladder.enter(TOP) and pawn.ladder.enter(TOP),"step onto a narrow ledge")
	move(Vector2.ZERO,40)
	check(not pawn.ladder.active() and absf(pawn.position.y+3)<0.1,"step off between floors")
	check(pawn.ladder.enter(TOP),"re-grab upper ladder")
	move(Vector2.UP,52)
	game.terrain.collapse(TOP)
	move(Vector2.ZERO,1)
	check(not pawn.ladder.active(),"stale attachment cleared")
	check(longest < 0.081,"no single-frame warp during traversal (max %f m)" % longest)
	print("%d ladder checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
