extends SceneTree
const Machine = preload("res://machine.gd")
const View = preload("res://factory_view.gd")
class Camp extends Node3D:
	var machine_views := {}
	var drive := {"links":[]}
func _initialize():
	run.call_deferred()
func run():
	var camp := Camp.new()
	root.add_child(camp)
	var view := View.new(camp)
	for kind in ["bench","still","gunpress","press","mill","bonepress","chemist","spa","boiler","bin"]:
		var model := Machine.new()
		camp.add_child(model)
		model.build(kind)
		model.configure({})
		model.animate(0.12,false)
		var maker: bool = kind not in ["spa","boiler","bin"]
		assert(is_instance_valid(model._input)==(maker or kind=="bin"))
		assert(is_instance_valid(model._output)==maker)
		assert(is_instance_valid(model._drive)==(kind in ["boiler","bin"]))
		if kind!="spa":
			var job := {"geared":true,"powered":true,"load":7,"supply":10,"input":{"dirt":5},"output":{"goods":2}}
			model.configure(job)
			model.animate(0.1,true)
			assert(model._drive.visible)
			assert(not is_zero_approx(model._cog.rotation.z))
			if maker:
				assert(model._input.visible and model._output.visible)
			var rotation: float = model._cog.rotation.z
			job.powered = false
			model.configure(job)
			model.animate(0.33,false)
			assert(is_equal_approx(rotation,model._cog.rotation.z))
			model.configure({})
			if maker:
				assert(not model._input.visible and not model._output.visible and not model._drive.visible)
		model.free()
	for kind in ["bin","still"]:
		for dest_kind in ["bin","press"]:
			var a := Machine.new()
			var b := Machine.new()
			camp.add_child(a)
			camp.add_child(b)
			a.build(kind)
			b.build(dest_kind)
			camp.machine_views = {0:a,1:b}
			for step in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
				for span in [1,6]:
					b.position = step*span*3
					for link_kind in ["belt","conveyor"]:
						var link := {"kind":link_kind,"a":0,"b":1,"powered":true,"phase":0.0,"item":"sugar"}
						camp.drive.links = [link]
						view.render(0.1)
						assert(view._runs.size()==1)
						var run = view._runs.values()[0]
						var strip = run._strips[0]
						var pos: Vector3 = strip.position
						view.render(0.2)
						assert(strip.position!=pos)
						var cargo = run._parcel
						for phase in [0.0,0.3,0.5,0.92,1.0]:
							link.phase = phase
							camp.drive.links = [link.duplicate()]
							view.render(0.2)
							assert(view._runs.values()[0]==run)
							if link_kind=="conveyor":
								assert(cargo.visible and cargo.position.is_finite() and cargo.position.y>=0.55)
						pos = strip.position
						camp.drive.links[0].powered = false
						view.render(0.123)
						assert(strip.position==pos)
						camp.drive.links.clear()
						view.render(0.1)
						assert(view._runs.is_empty() and run.is_queued_for_deletion())
					await process_frame
			a.free()
			b.free()
	print("Factory view: 10 stations, 64 spans, running/frozen/stale states PASS")
	quit()
