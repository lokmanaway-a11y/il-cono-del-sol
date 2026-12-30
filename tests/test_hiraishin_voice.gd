extends SceneTree

const HIRAISHIN := 16

var _game: Node
var _effects: Array[Dictionary] = []
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var player := OS.get_environment("VOICE_TEST_PAPLAY")
	var samples := OS.get_environment("DICTUM_VOICE_TEST_WAVS")
	var sample := samples.path_join("france/16.wav")
	if AudioServer.get_driver_name() != "PulseAudio" or player.is_empty() or not FileAccess.file_exists(sample):
		printerr("Ce test requiert PulseAudio, VOICE_TEST_PAPLAY et DICTUM_VOICE_TEST_WAVS/france/16.wav.")
		quit(2)
		return

	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	_game.kit = [HIRAISHIN, 1, 2, 3, 13]
	_game.cfg.voice = 2
	_game.cfg.third = false
	_game.cfg.chat = false
	_game.begin(true)
	_game.sim.fx.connect(func(effect: Dictionary):
		if effect.spell == HIRAISHIN and effect.id == 1:
			_effects.append(effect))
	if not await _wait_until(func(): return _game.voice._worker_port > 0, 30000):
		printerr(_game.voice.status)
		quit(2)
		return
	_check(_game.voice._microphone.stream is AudioStreamMicrophone, "Entrée micro du système active")

	var fighter = _game.sim.players[1]
	var start: Vector3 = fighter.position
	_game.aim = Vector2(0.0, -0.32)
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.physical_keycode = KEY_X
	key.pressed = true
	_game._input(key)
	_check(await _wait_until(func(): return _count("shot") == 1), "Un appui sur X lance un kunai")
	var planted := await _wait_until(func(): return _count("impact", "Planté") == 1)
	_check(planted, "Le kunai se plante")
	var marker: Vector3 = _effects.back().b if planted else Vector3.INF
	_check(_game.personal.get("marked", false) and fighter.position.distance_to(start) < 0.1,
		"Le joueur reste en place avant de parler")

	_check(OS.create_process(player, ["--device=voice_test", "--latency-msec=45", sample]) > 0, "Prise Hiraishin envoyée au micro virtuel")
	_check(await _wait_until(func(): return _count("cast", "Hiraishin") > 0, 5500), "Hiraishin vocal téléporte le joueur")
	_check(_game.word == "Hiraishin" and fighter.position.distance_to(start) > 1.0 and fighter.center().distance_to(marker) < 2.0,
		"La formule reconnue déplace le joueur jusqu’au marqueur")
	await create_timer(0.3).timeout
	_check(_count("shot") == 1 and _count("cast", "Hiraishin") == 1 and not _game.personal.get("marked", true),
		"Un lancer, une téléportation et un marqueur consommé")
	_game.leave()
	await create_timer(0.35).timeout
	await process_frame
	quit(int(_failures > 0))

func _count(kind: String, message := "") -> int:
	var total := 0
	for effect in _effects:
		if effect.kind == kind and (message.is_empty() or effect.msg == message):
			total += 1
	return total

func _wait_until(condition: Callable, timeout_ms := 4000) -> bool:
	var limit := Time.get_ticks_msec() + timeout_ms
	while not condition.call() and Time.get_ticks_msec() < limit:
		await process_frame
	return condition.call()

func _check(condition: bool, label: String) -> void:
	if condition:
		print("OK  ", label)
	else:
		_failures += 1
		printerr("ÉCHEC  ", label, " · ", _game.voice.detail)
