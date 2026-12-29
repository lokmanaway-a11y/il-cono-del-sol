extends SceneTree
# Deux voix humaines, via une entrée système indépendante de la sortie du jeu.
var game
var hits := []
var errors := 0
var folder := OS.get_environment("ICS_HUMAN_WAVS")
var paplay := OS.get_environment("VOICE_TEST_PAPLAY")

func _initialize():
	call_deferred("go")

func check(value, label):
	print("OK  " if value else "ÉCHEC  ",label)
	if not value: errors += 1

func go():
	if paplay.is_empty() or folder.is_empty() or AudioServer.get_driver_name()!="PulseAudio":
		printerr("ICS_HUMAN_WAVS, VOICE_TEST_PAPLAY et PulseAudio sont nécessaires.")
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for i in 2:
		hits.clear()
		game.ui.title_click(0)
		await create_timer(.8).timeout
		game.kit=[0,1,4,5,13] if i==0 else [0,2,4,5,13]
		game.ui.validate()
		game.sim.fx.connect(func(e):
			if e.kind=="cast" and e.spell==2: hits.append(e))
		var mannequin=game.sim.players[-1]
		await create_timer(.4).timeout
		var start=mannequin.position
		var file=folder.path_join("répulsion%d.wav"%i)
		var time=Time.get_ticks_msec()
		check(OS.create_process(paplay,["--device=voice_test","--latency-msec=45",file])>0,"Lecture micro de "+file.get_file())
		while hits.is_empty() and Time.get_ticks_msec()-time<6500:
			await process_frame
		print("Résultat ",game.voice.detail," · début de lecture à déclenchement ",Time.get_ticks_msec()-time," ms · décodage ",game.voice.last_decode_ms," ms")
		await create_timer(.48).timeout
		check(hits.size()==1 and game.personal.cd[2]>0,"Une seule Répulsion "+("hors sélection" if i==0 else "équipée"))
		check(mannequin.position.z < start.z-1.0 and mannequin.hp<100,"Projection et dégâts mesurés %.2f m, %.1f PV restants"%[start.z-mannequin.position.z,mannequin.hp])
		game.leave()
		await create_timer(.25).timeout
	game.ui.title_click(0)
	await create_timer(.8).timeout
	game.ui.validate()
	await create_timer(.3).timeout
	var path=OS.get_environment("DICTUM_VOICE_TEST_WAVS").path_join("france/13.wav")
	check(OS.create_process(paplay,["--device=voice_test","--latency-msec=45",path])>0,"Lecture de la nouvelle formule longue par synthèse")
	var limit=Time.get_ticks_msec()+8000
	while game.personal.cd[13] <= 0. and Time.get_ticks_msec()<limit:await process_frame
	print(game.voice.detail)
	check(game.personal.cd[13]>0 and game.word=="Sphère de l’espace infini","Préparation puis activation de la sphère")
	game.leave()
	await process_frame
	await create_timer(.35).timeout
	quit(1 if errors else 0)
