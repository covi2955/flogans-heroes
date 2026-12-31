extends SceneTree
## Exercise the optional provider boundary without a developer account.
## A delayed provider returns a real ENet peer, never contacts internet services.
class LocalProvider extends RefCounted:
	signal interrupted(message:String)
	signal found
	signal opened
	var published := {}
	var stopped := false

	func configuration_error() -> String:
		return ""

	func browse(version:int,code:String) -> Dictionary:
		await found
		return {"rooms":[{"version":version,"code":code}]}

	func host(room:Dictionary) -> Dictionary:
		published = room
		await opened
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(0,5)!=OK:
			return {"error":"Test socket unavailable"}
		return {"peer":peer}

	func update_room(room:Dictionary):
		published = room

	func stop():
		stopped = true

var checks := 0
var failures := 0
var received := []
func _initialize():
	run.call_deferred()

func check(ok:bool,description:String):
	checks += 1
	if not ok:
		push_error(description)
		failures += 1

func _rooms(rooms:Array):
	received.append(rooms)

func run():
	var provider := LocalProvider.new()
	set_meta("camp_directory",provider)
	var game = load("res://camp.tscn").instantiate()
	game.host_save = false
	root.add_child(game)
	var directory = game.lobbies
	directory.rooms_changed.connect(_rooms)
	check(directory.internet_available,"configured provider available")
	directory.browse("internet")
	directory.stop_browsing()
	provider.found.emit()
	check(received.is_empty(),"ignore results after leaving the browser")
	directory.browse("internet","AbcD2345")
	provider.found.emit()
	check(received==[[{"version":game.Link.VERSION,"code":"ABCD2345"}]],"look up the correct invite and version")
	directory.configure_host("internet","  Escape Club  ",4,true)
	game.ui.resume.button_pressed = false
	game.ui.code.text = "never-list-this"
	game.start("host",{"cash":23})
	check(not game.active and game.link.deadline>0,"wait for provider")
	check(provider.published.name=="Escape Club" and provider.published.capacity==4 and provider.published.players==1,"name and size")
	check(provider.published.private and directory.valid_invite(provider.published.invite),"unlisted with generated code")
	check(provider.published.locked and not str(provider.published).contains(game.ui.code.text),"password stays on the host")
	provider.opened.emit()
	check(game.active and game.link.deadline==0 and game.link.online and game.link.host,"enter through existing game host")
	check(game.stock.cash==23 and game.link.capacity==4,"apply rules and limit")
	check(not directory.lan.is_processing(),"no network crossover")
	game.ui.toggle_pause()
	check(game.ui.invite.visible and not game.ui.copy_ip.visible,"only share internet invite")
	game.clock.day = 3
	directory._process(0)
	check(provider.published.day==3,"changed day updates listing")
	game.multiplayer.multiplayer_peer.close()
	game.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	game.queue_free()
	await create_timer(0.3).timeout
	check(provider.stopped,"leaving camp stops provider")
	remove_meta("camp_directory")
	print("%d provider checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
