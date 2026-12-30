extends Node
## Keep the host and all guests connected until every process has checked the
## final snapshot. Sleeping for a fixed time can drop a slow peer mid-check.
var arrived := {}
var released := false

@rpc("any_peer","reliable")
func arrived_at_host():
	if multiplayer.is_server():
		arrived[multiplayer.get_remote_sender_id()] = true

@rpc("authority","reliable")
func release():
	released = true

func finish(guest_count:int):
	var tree := get_tree()
	var scene := get_parent()
	var deadline := Time.get_ticks_msec()+12000
	if multiplayer.is_server():
		while arrived.size()<guest_count and Time.get_ticks_msec()<deadline:
			await tree.process_frame
		release.rpc()
		while not multiplayer.get_peers().is_empty() and Time.get_ticks_msec()<deadline:
			await tree.process_frame
		released = arrived.size()==guest_count and multiplayer.get_peers().is_empty()
	else:
		arrived_at_host.rpc_id(1)
		while not released and Time.get_ticks_msec()<deadline:
			await tree.process_frame
	if not released:
		push_error("Not all peers confirmed the final state")
		tree.quit(1)
		return
	multiplayer.multiplayer_peer.close()
	scene.queue_free()
	tree.create_timer(0.3).timeout.connect(tree.quit)
