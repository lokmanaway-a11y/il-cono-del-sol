extends SceneTree

const HOST := 1
const SILENCE_MESSAGE := "L’hôte ne répond plus depuis 10 secondes."
const DISCONNECT_MESSAGE := "Connexion avec l’hôte interrompue."
const LINK_ERROR := "Lien invalide. Colle le lien Cloudflare, son nom ou une IP locale."

var game
var dropped: Dictionary = {}
var last_heartbeat := 0
var remote := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Paramètres du scénario manquants")
		return
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.voice = 0
	game.cfg.chat = false
	game.cfg.music = false
	game.cfg.shadow = false
	game.cfg.third = false
	if args[0] == "clipboard":
		await _invalid_invite()
		return
	if args.size() != 3 or args[0] not in ["host", "client"] or args[1] not in ["guest_loss", "host_loss", "silence"]:
		_fail("Paramètres du scénario non reconnus")
		return
	var is_host := args[0] == "host"
	var scenario := args[1]
	game.ui.title_click(1 if is_host else 2)
	game.ui.fields.nick.text = "Hôte d’essai" if is_host else "Invité d’essai"
	if is_host:
		if not game.net.host("Hôte d’essai", 0, false, false):
			_fail("Impossible d’ouvrir le salon sur 127.0.0.1:7777")
			return
		print("ECOUTE 127.0.0.1:7777")
	else:
		game.ui.fields.address.text = args[2]
		game.ui.connect_room()
	if not await _until(func(): return game.screen == "lobby" and game.net.roster.size() == 2, 30000):
		_fail("Le salon à deux n’a pas été synchronisé")
		return
	game.ui.edit_kit()
	game.kit = [0, 2, 4, 5, 13] if is_host else [1, 3, 5, 7, 14]
	game.ui.validate()
	game.ui.toggle_ready()
	if is_host:
		for id: int in game.net.roster:
			if id != HOST:
				remote = id
		game.net.dropped.connect(_on_dropped)
		if not await _until(func(): return game.net.kits.size() == 2, 12000) or not game.net.launch():
			_fail("Deux joueurs prêts n’ont pas pu lancer la manche")
			return
	else:
		remote = HOST
	if not await _until(_playing_with_both, 20000):
		_fail("La manche active n’a pas été confirmée côté " + args[0])
		return
	print("JEU ", JSON.stringify({"mine": game.mine, "distant": remote, "seed": game.net.match_seed,
		"joueurs": game.state.players.size(), "écran": game.screen, "phase": game.net.phase,
		"temps_restant": game.remaining}))
	var expected_to_die := (scenario == "guest_loss" and not is_host) or (scenario == "host_loss" and is_host)
	if expected_to_die:
		await create_timer(26.0).timeout
		_fail("Le processus d’essai désigné n’a pas été arrêté")
		return
	if is_host:
		await _expect_results(scenario)
	else:
		await _expect_menu(scenario)

func _playing_with_both() -> bool:
	return game.playing and game.screen == "game" and game.net.phase == "game" \
		and game.remaining < 360.0 and game.state.get("players", {}).size() == 2 \
		and game.state.players.has(game.mine) and game.state.players.has(remote) \
		and game.net._peer != null and game.net._peer.get_peer(remote) != null \
		and game.net._peer.get_peer(remote).get_ready_state() == WebSocketPeer.STATE_OPEN

func _on_dropped(id: int) -> void:
	dropped = {"id": id, "temps_ms": Time.get_ticks_msec(), "absent_du_salon": not game.net.roster.has(id),
		"absent_de_la_simulation": game.sim != null and not game.sim.players.has(id),
		"session_privée_effacée": not game.net.kits.has(id) and not game.net.pacts.has(id) and not game.net._inputs.has(id)}

func _expect_results(scenario: String) -> void:
	if not await _until(func(): return game.screen == "results", 20000):
		_fail("L’hôte n’a pas atteint les résultats")
		return
	if dropped.is_empty() or dropped.id != remote or not dropped.absent_du_salon \
		or not dropped.absent_de_la_simulation or not dropped.session_privée_effacée \
		or game.net.roster.size() != 1 or game.scores.size() != 1 or not game.scores.has(HOST) \
		or game.scores[HOST].nick != "Hôte d’essai" or game.net.phase != "results" or game.playing \
		or game.sim != null or not game.net.hosting or game.net._peer == null:
		_fail("Le retrait de l’invité ou le classement a laissé un état incohérent")
		return
	var quiet_ms: int = dropped.temps_ms - last_heartbeat
	if scenario == "silence" and (last_heartbeat <= 0 or quiet_ms < 10000 or quiet_ms > 12500):
		_fail("Le retrait après silence n’est pas intervenu au seuil prévu (%d ms)" % quiet_ms)
		return
	print("RESULTATS ", JSON.stringify({"écran": game.screen, "phase": game.net.phase, "retrait": dropped,
		"scores": game.scores, "silence_ms": quiet_ms}))
	await _finish()

func _expect_menu(scenario: String) -> void:
	if not await _until(func(): return game.screen == "title", 20000):
		_fail("L’invité n’est pas revenu au menu")
		return
	var expected := SILENCE_MESSAGE if scenario == "silence" else DISCONNECT_MESSAGE
	if game.toast != expected or Time.get_ticks_msec() >= game.toast_end or game.playing \
		or game.net.phase != "idle" or game.net._peer != null or not game.net.roster.is_empty() \
		or game.sim != null or game.arena != null or game.prediction != null or not game.state.is_empty():
		_fail("La session ou le message de retour au menu ne correspond pas au scénario")
		return
	var quiet_ms := Time.get_ticks_msec() - last_heartbeat
	if scenario == "silence" and (last_heartbeat <= 0 or quiet_ms < 10000 or quiet_ms > 12500):
		_fail("Le retour après silence n’est pas intervenu au seuil prévu (%d ms)" % quiet_ms)
		return
	print("MENU ", JSON.stringify({"écran": game.screen, "phase": game.net.phase, "message": game.toast,
		"session_fermée": game.net._peer == null, "silence_ms": quiet_ms}))
	await _finish()

func _invalid_invite() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_fail("Ce test exige le presse-papiers X11")
		return
	game.ui.title_click(2)
	game.ui.fields.nick.text = "Invité d’essai"
	await process_frame
	await RenderingServer.frame_post_draw
	var paste_button := -1
	for index: int in game.ui.areas.size():
		if game.ui.areas[index][1] == Callable(game.ui, "paste_invite"):
			paste_button = index
			break
	if paste_button < 0:
		_fail("Le bouton Coller et rejoindre n’est pas accessible")
		return
	var invalid := "https://invitation.example.invalid/salon"
	var previous := DisplayServer.clipboard_get()
	DisplayServer.clipboard_set("  " + invalid + "\n")
	if DisplayServer.clipboard_get().strip_edges() != invalid:
		DisplayServer.clipboard_set(previous)
		_fail("L’invitation d’essai n’est pas lisible dans le presse-papiers X11")
		return
	var focused := root.gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	game.ui.index = paste_button
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	root.push_input(key)
	await process_frame
	DisplayServer.clipboard_set(previous)
	if game.screen != "join" or game.join_error != LINK_ERROR or game.net._peer != null \
		or game.net._join_deadline != 0 or game.ui.fields.address.text != invalid \
		or game.ui.fields.nick.text != "Invité d’essai":
		_fail("Le formulaire n’a pas refusé correctement le lien collé")
		return
	print("PRESSE-PAPIERS ", JSON.stringify({"affichage": DisplayServer.get_name(), "écran": game.screen,
		"message": game.join_error, "adresse": game.ui.fields.address.text, "socket_ouverte": game.net._peer != null}))
	await _finish()

func _until(predicate: Callable, timeout_ms: int) -> bool:
	var limit := Time.get_ticks_msec() + timeout_ms
	while not predicate.call():
		if Time.get_ticks_msec() >= limit:
			return false
		if remote != 0:
			last_heartbeat = maxi(last_heartbeat, int(game.net._heard.get(remote, 0)))
		await process_frame
	return true

func _finish() -> void:
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.queue_free()
	await create_timer(0.25).timeout
	quit()

func _fail(reason: String) -> void:
	printerr("ÉCHEC ", reason, " · écran=", game.screen if game != null else "—",
		" · message=", game.toast if game != null else "—", " · erreur=", game.join_error if game != null else "—")
	quit(1)
