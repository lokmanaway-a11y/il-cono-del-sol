extends SceneTree

class Capture extends "res://net/tunnel.gd":
	var received=""
	func connect_guest(hostname: String) -> void:
		received=hostname

func _initialize():
	call_deferred("go")

func go():
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		quit(2)
		return
	var game=load("res://main.tscn").instantiate()
	game.net.tunnel.free()
	game.net.tunnel=Capture.new()
	root.add_child(game)
	await process_frame
	game.ui.title_click(2)
	game.ui.fields.nick.text="Test"
	var address="https://test-local.trycloudflare.com"
	var link=game.ui.Invite.make(address,"0_A-B")
	DisplayServer.clipboard_set(link)
	await process_frame
	game.ui.paste_invite()
	var success=game.screen=="waiting" and game.code=="0_A-B" and game.net.tunnel.received=="test-local.trycloudflare.com"
	game.leave()
	await process_frame
	if success:print("Invitation par presse-papiers OK")
	quit(0 if success else 1)
