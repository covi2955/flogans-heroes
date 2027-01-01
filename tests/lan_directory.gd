extends SceneTree
## Real UDP queries between two discovery sockets. Reserve an ephemeral port
## so regular camp hosts and parallel tests do not compete for port 27146.
const Directory = preload("res://lan_directory.gd")
var host := Directory.new()
var browser := Directory.new()
var rooms := []
var failures := 0
var changes := 0
var camp := {
	"id":"709ace", "name":"Camp 47", "players":1, "capacity":4, "day":2,
	"security":"LOW", "locked":true, "version":host.version, "port":27505,
	"invite":"DK97BM24", "password":"guest lock", "private":false
}

func _initialize():
	run.call_deferred()

func check(ok:bool,description:String):
	if not ok:
		push_error(description)
		failures += 1

func changed(list:Array):
	rooms = list
	changes += 1

func search(invite:String=""):
	check(browser.browse(invite)==OK,"browser opens a fresh socket")
	for i in 6:
		await process_frame

func run():
	root.add_child(host)
	root.add_child(browser)
	browser.rooms_changed.connect(changed)
	check(not host.is_processing() and not browser.is_processing(),"no polling in idle menus")
	host.discovery_port = 0
	check(host.host(camp)==OK,"host opens discovery port")
	browser.discovery_port = host._udp.get_local_port()
	var noisy := PacketPeerUDP.new()
	noisy.bind(0,"127.0.0.1")
	noisy.set_dest_address("127.0.0.1",browser.discovery_port)
	for packet in [
		"[broken JSON", '[{},%d,"000000000000000000000000",{}]' % host.version,
		"[true,{},123,[]]", "[null,%d,{},null]" % host.version
	]:
		noisy.put_packet(packet.to_utf8_buffer())
	await search()
	check(noisy.get_available_packet_count()==0,"ignore malformed queries")
	noisy.close()
	check(rooms.size()==1,"one camp even if the host answers on two interfaces")
	var initial_changes := changes
	browser._next_query = 0
	for i in 6:
		await process_frame
	check(changes==initial_changes,"unchanged replies do not rebuild the browser")
	if rooms.size()==1:
		var row:Dictionary = rooms.front()
		check(row.name==camp.name and row.address=="127.0.0.1" and row.port==camp.port and row.scope=="lan","use datagram source and advertised game port")
		check(not row.has("password") and not row.has("invite") and row.locked,"no passwords or join codes in results")
	check(not host._room.has("password") and not host._room.has("invite"),"strict wire allowlist")
	camp.players = camp.capacity
	camp.security = "HIGH"
	camp.day = 3
	host.update_room(camp)
	browser._next_query = 0
	for i in 6:
		await process_frame
	check(rooms.size()==1 and rooms[0].players==4 and rooms[0].security=="HIGH" and rooms[0].day==3,"live metadata including full rooms")
	await search("invalid1")
	check(rooms.is_empty(),"bad invite also filters public camps")
	await search(camp.invite)
	check(rooms.size()==1,"find public camp by code")
	camp.private = true
	host.update_room(camp)
	await search()
	check(rooms.is_empty(),"public discovery hides private camps")
	await search("invalid1")
	check(rooms.is_empty(),"wrong code cannot discover private camp")
	browser.version -= 1
	await search(camp.invite)
	check(rooms.is_empty(),"ignore other game versions")
	browser.version = host.version
	await search(" dk97bm24 ")
	check(rooms.size()==1 and rooms[0].private,"correct code discovers private camp")
	host.stop()
	browser._seen[camp.id] = Time.get_ticks_msec()-Directory.STALE_MS-1
	await process_frame
	await process_frame
	check(rooms.is_empty(),"expire hosts that close or stop responding")
	check(not host.is_processing() and not host._udp.is_bound(),"host stops listening")
	check(host._local("192.168.0.7") and host._local("172.16.0.3") and not host._local("174.1.2.3"),"local source addresses only")
	for pair in [
		["name","fake\nrow"],["port",70000],["capacity",7],["players",5],["locked",1],
		["day",0.2],["version",4],["version",{}],["id",[]],["security",{}]
	]:
		var invalid := camp.duplicate()
		invalid[pair[0]] = pair[1]
		check(not browser._accept(invalid,"127.0.0.1",0),"rejected invalid field "+pair[0])
	browser.stop()
	check(not browser.is_processing() and not browser._udp.is_bound(),"browser closes its socket")
	if failures==0:
		print("PASS LAN discovery")
	quit(int(failures!=0))
