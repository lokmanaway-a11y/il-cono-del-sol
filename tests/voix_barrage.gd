extends SceneTree
# Test de la vraie touche V et de la capture système. Le périphérique
# par défaut lit la sortie privée voice_test, distincte du son du jeu.
var game
var hits := 0
var heard := []
var confirmed_at := 0

func _initialize():
	run.call_deferred()

func set_key(pressed: bool):
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.physical_keycode = KEY_V
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func run():
	var source := OS.get_environment("ICS_BARRAGE_WAV")
	var player := OS.get_environment("VOICE_TEST_PAPLAY")
	if not FileAccess.file_exists(source) or player.is_empty() or AudioServer.get_driver_name() != "PulseAudio":
		printerr("ICS_BARRAGE_WAV, VOICE_TEST_PAPLAY et PulseAudio sont nécessaires.")
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice = 1
	game.cfg.third = true
	game.ui.title_click(0)
	game.kit = [17,3,2,5,15]
	game.ui.validate()
	game.sim.bots_active = false
	game.voice.recognized.connect(func(id, word):
		heard.append([id, word])
		confirmed_at = Time.get_ticks_msec())
	game.sim.fx.connect(func(e):
		if e.spell == 17 and e.id == 1 and e.kind == "impact": hits += 1)
	var target = game.sim.players[-2]
	var start := Vector3(0,.035,6.1)
	game.sim.players[1].reset_to(start)
	target.reset_to(start+Vector3.FORWARD*3.13)
	target.yaw = PI
	target.spawn_guard = 0.
	game.sim.players[-1].position = Vector3(0,.1,18)
	var limit := Time.get_ticks_msec()+20000
	while game.voice._worker_port==0 and Time.get_ticks_msec()<limit:await process_frame
	set_key(true)
	await create_timer(.8).timeout
	for i in 12:
		await process_frame
		var d:Vector3 = start+Vector3(0,1.27,-3.13)-game.arena.camera.position
		game.aim = Vector2(atan2(-d.x,-d.z),atan2(d.y,d.slide(Vector3.UP).length()))
	var active:bool = game.voice._held and game.voice._capture != null
	var sound := AudioStreamWAV.load_from_file(source)
	var data := sound.data
	# Attendre la fin du son utile, sans consulter le résultat du décodeur.
	var end := data.size()-2
	while end > 0 and absi(data.decode_s16(end)) < 350: end -= 2
	var started := Time.get_ticks_msec()
	if OS.create_process(player,["--device=voice_test","--latency-msec=45",source])<0:
		quit(3)
		return
	var earliest := started + int(end/32.)
	limit = earliest+800
	while Time.get_ticks_msec()<limit:
		if Time.get_ticks_msec()>=earliest and game.voice._utterance>=0 and game.voice._quiet_frames>=2: break
		await process_frame
	var release := Time.get_ticks_msec()
	set_key(false)
	limit = release+4000
	while heard.is_empty() and Time.get_ticks_msec()<limit:await process_frame
	await create_timer(1.7).timeout
	var ok:bool = active and not game.voice._held and confirmed_at>=release and heard==[[17,"Barrage"]] and hits==13 and game.personal.cd[17]>0.
	print("Micro ",source.get_file()," · V ",active," · ",game.voice.detail," · signal ",heard," · après V ",confirmed_at-release if confirmed_at else -1," ms · ",hits," impacts · ",target.hp," PV · ", "OK" if ok else "ÉCHEC")
	game.leave()
	await create_timer(.4).timeout
	quit(0 if ok else 1)
