extends SceneTree
# Un extrait entre dans un micro virtuel PulseAudio. Seul tinyASR peut lancer
# l'ultime. Aucune commande clavier ni émission d'un signal artificiel.
var game
var events=[]
func _initialize():run.call_deferred()

func run():
	var source=OS.get_environment("ICS_RIKA_WAV")
	if source.is_empty() or AudioServer.get_driver_name()!="PulseAudio":
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice=2
	game.ui.title_click(0)
	game.ui.choose(18)
	if game.kit[4]!=18:
		quit(3)
		return
	game.ui.validate()
	game.sim.fx.connect(func(e):
		if e.spell==18:events.append(e.kind))
	var limit=Time.get_ticks_msec()+20000
	while game.voice._worker_port==0 and Time.get_ticks_msec()<limit:await process_frame
	await create_timer(.65).timeout
	var player := OS.get_environment("VOICE_TEST_PAPLAY")
	var witness := OS.get_environment("ICS_RIKA_WITNESS_WAV")
	if not witness.is_empty():
		var clip := AudioStreamWAV.load_from_file(witness)
		if clip == null or OS.create_process(player, ["--device=voice_test", "--latency-msec=45", witness]) < 0:
			quit(4)
			return
		await create_timer(clip.get_length() + 1.5).timeout
		if not events.is_empty():
			printerr("Incantation déclenchée par le témoin ", witness.get_file(), " : ", game.voice.detail)
			game.leave()
			quit(1)
			return
		print("Micro virtuel, témoin ", witness.get_file(), " rejeté")
	if OS.create_process(player,["--device=voice_test","--latency-msec=45",source])<0:
		quit(4)
		return
	limit=Time.get_ticks_msec()+6500
	while "shot" not in events and Time.get_ticks_msec()<limit:await process_frame
	var ok=game.word=="Rika aide-moi" and events.count("cast")==1 and events.count("shot")==1 and game.sim.players[1].ult<100. and game.arena.rikas.has(1)
	print("Micro virtuel, ",source.get_file(),", ",game.voice.detail,", ",events,", apparition ",game.arena.rikas.has(1),", ", "OK" if ok else "ÉCHEC")
	game.leave()
	await create_timer(.4).timeout
	quit(0 if ok else 1)
