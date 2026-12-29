extends SceneTree

class LocalFailure extends "res://net/tunnel.gd":
	func connect_guest(_hostname: String) -> void:
		local_url = "ws://127.0.0.1:35992"

func _initialize():
	call_deferred("go")

func go():
	var listener=TCPServer.new()
	if listener.listen(35992,"127.0.0.1")!=OK:
		quit(5)
		return
	var game=load("res://main.tscn").instantiate()
	game.net.tunnel.free()
	game.net.tunnel=LocalFailure.new()
	root.add_child(game)
	await process_frame
	game.ui.title_click(2)
	game.ui.fields.nick.text="Test"
	game.ui.fields.code.text="KASUMI"
	var url="https://test-local.trycloudflare.com"
	game.ui.fields.address.text=url
	game.ui.connect_room()
	var deadline=Time.get_ticks_msec()+20000
	var attempts=0
	while game.screen=="waiting" and Time.get_ticks_msec()<deadline:
		if listener.is_connection_available():
			listener.take_connection().disconnect_from_host()
			attempts+=1
		await process_frame
	if game.screen!="join" or game.join_error.is_empty() or attempts!=4:
		printerr(game.screen, " ",game.join_error," ",attempts)
		quit(2)
		return
	if game.ui.fields.address.text!=url or game.ui.fields.code.text!="KASUMI" or game.ui.fields.nick.text!="Test":
		quit(3)
		return
	game.ui.connect_room()
	game.back()
	await process_frame
	if game.screen!="title" or game.net._joining_tunnel or game.net._peer!=null:
		quit(4)
		return
	print("4 essais, formulaire conservé et annulation OK")
	quit()
