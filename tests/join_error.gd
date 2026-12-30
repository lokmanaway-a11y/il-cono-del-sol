extends SceneTree

const Session := preload("res://net/session.gd")
const ADDRESS := "127.0.0.1"
const TIMEOUT_MS := 20000

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var silent_host := WebSocketMultiplayerPeer.new()
	if silent_host.create_server(Session.PORT, ADDRESS) != OK:
		printerr("Impossible d’ouvrir le serveur de test en boucle locale.")
		quit(5)
		return
	var connections := []
	silent_host.peer_connected.connect(func(id: int) -> void: connections.append(id))

	var game := preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.title_click(2)
	game.ui.fields.nick.text = "Test"
	game.ui.fields.address.text = ADDRESS
	var began := Time.get_ticks_msec()
	game.ui.connect_room()
	if game.screen != "waiting":
		printerr("La tentative n’a pas ouvert l’écran de connexion.")
		quit(2)
		return
	while game.screen == "waiting" and Time.get_ticks_msec() - began < TIMEOUT_MS + 3000:
		# Le transport aboutit, mais ce serveur n’envoie aucun message d’admission.
		silent_host.poll()
		await process_frame
	var elapsed := Time.get_ticks_msec() - began
	var timeout := "Délai de connexion dépassé (20 s). Vérifie le lien et le salon."
	if game.screen != "join" or game.join_error != timeout or elapsed < TIMEOUT_MS or connections.size() != 1:
		printerr("Attente : ", elapsed, " ms. Écran : ", game.screen, ". Connexions : ", connections.size(), ". Message : ", game.join_error)
		quit(2)
		return
	if game.ui.fields.address.text != ADDRESS or game.ui.fields.nick.text != "Test":
		printerr("Les champs du formulaire ont changé après le délai d’attente.")
		quit(3)
		return

	game.ui.connect_room()
	if game.screen != "waiting":
		printerr("Impossible de relancer la connexion.")
		quit(4)
		return
	game.back()
	await process_frame
	if game.screen != "title" or game.net._peer != null or game.net._join_deadline != 0:
		printerr("Annuler a laissé la connexion ouverte.")
		quit(4)
		return
	silent_host.close()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.ui.entrance.rush.stop()
	game.queue_free()
	await create_timer(.2).timeout
	print("Tentative unique, délai de 20 s, formulaire conservé et annulation OK")
	quit()
