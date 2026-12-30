extends SceneTree

class Capture extends "res://net/session.gd":
	var requests: Array[Dictionary] = []

	func join_room(address: String, nick: String, skin: int) -> bool:
		requests.append({"address": address, "nick": nick, "skin": skin})
		return true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		printerr("Presse-papiers indisponible sur cet affichage.")
		quit(2)
		return
	var game := preload("res://main.tscn").instantiate()
	game.net.tunnel.free()
	game.net.free()
	var capture := Capture.new()
	game.net = capture
	root.add_child(game)
	await process_frame
	game.ui.title_click(2)
	game.ui.fields.nick.text = " Test "
	var address := "https://test-local.trycloudflare.com"
	var previous := DisplayServer.clipboard_get()
	DisplayServer.clipboard_set("  " + address + "\n")
	await RenderingServer.frame_post_draw

	var paste := Callable(game.ui, "paste_invite")
	var has_paste_button := false
	for area in game.ui.areas:
		if area[1] == paste:
			has_paste_button = true
			area[1].call()
			break
	DisplayServer.clipboard_set(previous)
	var expected := [{"address": address, "nick": "Test", "skin": game.cfg.skin}]
	var success: bool = has_paste_button and game.screen == "waiting" and capture.requests == expected
	if success:
		print("Bouton Coller et rejoindre OK")
	else:
		printerr("Invitation non transmise par le bouton Coller et rejoindre : ", capture.requests)
	game.leave()
	game.ui.music.stop()
	await create_timer(.2).timeout
	await process_frame
	quit(0 if success else 1)
