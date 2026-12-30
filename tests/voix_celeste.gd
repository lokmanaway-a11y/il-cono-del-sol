extends SceneTree
var game
var events=[]
var launches: Array[int]=[]
func _initialize():run.call_deferred()
func run():
	var source=OS.get_environment("ICS_CELESTIAL_WAV")
	if not FileAccess.file_exists(source) or OS.get_environment("VOICE_TEST_PAPLAY").is_empty() or AudioServer.get_driver_name()!="PulseAudio":
		printerr("ICS_CELESTIAL_WAV, VOICE_TEST_PAPLAY et PulseAudio sont nécessaires.")
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice=2
	game.ui.title_click(0)
	game.kit=[2,19,3,5,13]
	game.ui.validate()
	game.sim.bots_active=false
	game.sim.players[1].reset_to(Vector3(1.40,.035,12.))
	var target=game.sim.players[-2]
	target.reset_to(Vector3(-2.6,.035,12.))
	target.spawn_guard=0.
	game.sim.fx.connect(func(e):
		if e.id==1 and e.spell in [2,19]:
			events.append([e.spell,e.kind,e.msg])
			if e.kind=="cast": launches.append(e.spell))
	var limit=Time.get_ticks_msec()+20000
	while game.voice._worker_port==0 and Time.get_ticks_msec()<limit:await process_frame
	if game.voice._worker_port==0:
		printerr("Le service vocal ne répond pas.")
		quit(3)
		return
	await create_timer(.76).timeout
	if OS.create_process(OS.get_environment("VOICE_TEST_PAPLAY"),["--device=voice_test","--latency-msec=45",source])<0:
		quit(4)
		return
	limit=Time.get_ticks_msec()+6500
	while events.is_empty() and Time.get_ticks_msec()<limit:await process_frame
	await create_timer(.69).timeout
	var ok=launches==[19] and game.word=="Répulsion céleste" and target.hp<100. and target.pin>0. and game.personal.cd[2]==0. and game.personal.cd[19]>0.
	print("Micro ",source.get_file()," ",game.voice.detail," · cible ",target.hp," PV · mur ",target.pin," s · lancements ",launches," · ", "OK" if ok else "ÉCHEC")
	game.leave()
	await create_timer(.4).timeout
	quit(0 if ok else 1)
