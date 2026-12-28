extends SceneTree
# PulseAudio fournit une vraie entrée système virtuelle, distincte de la sortie du jeu.
# Ne jamais substituer le flux du jeu ou appeler le signal recognized dans cet essai.
var game
var failed=false
var events=[]
var samples=OS.get_environment("DICTUM_VOICE_TEST_WAVS")
var player=OS.get_environment("VOICE_TEST_PAPLAY")
func _initialize():call_deferred("go")
func check(valid,msg):
	print("OK  " if valid else "ÉCHEC  ",msg)
	if !valid:failed=true
func wait_for(predicate,limit=4000):
	var end=Time.get_ticks_msec()+limit
	while !predicate.call() and Time.get_ticks_msec()<end:await process_frame
	if !predicate.call():print("Diagnostic ",game.screen," ",game.word," ",game.voice.status," ",game.voice.mic_detail," série=",game.voice._serial," dernière entrée=",game.voice._capture_last_signal,"ms, ",game.kit)
	return predicate.call()
func say(id):
	var file=samples.path_join("france/%d.wav"%id)
	check(OS.create_process(player,["--device=voice_test",file])>0,"Lecture de "+file.get_file())
func go():
	if player.is_empty() or samples.is_empty() or AudioServer.get_driver_name()!="PulseAudio":
		printerr("Lancer ce test avec PulseAudio, VOICE_TEST_PAPLAY et DICTUM_VOICE_TEST_WAVS.")
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.cfg.voice==2 and !game.cfg.chat,"Profil vierge en mode automatique sans chat")
	game.ui.options()
	check(await wait_for(func():return game.voice._worker_port>0,10000),"Service prêt dans les réglages")
	check(game.voice._microphone.stream is AudioStreamMicrophone,"Micro du système actif")
	say(8)
	check(await wait_for(func():return game.word=="Silence"),"Réglages, sort non équipé reconnu")
	game.back()
	check(game.voice._capture==null and game.cast==-1,"Pas de sort ni de capture au menu")
	game.ui.title_click(0)
	game.ui.validate()
	game.sim.fx.connect(func(e):events.append(e.kind))
	check(await wait_for(func():return game.voice._worker_port>0,10000),"Service prêt à Kasumi")
	check(game.voice._microphone.stream is AudioStreamMicrophone,"Microphone actif en jeu")
	var shortcut=InputEventKey.new()
	shortcut.physical_keycode=KEY_1
	shortcut.keycode=KEY_1
	shortcut.pressed=true
	game._input(shortcut)
	check(game.cast==-1,"Pas de raccourci de sort en mode vocal")
	var me=game.sim.players[1]
	var dummy=game.sim.players[-1]
	var start=me.position
	say(0)
	check(await wait_for(func():return "cast" in events),"Effacement vocal sans clic")
	check(dummy.stun>0 and dummy.position.distance_to(me.position)<1.65,"Cible attirée et étourdie")
	check(me.position.distance_to(start)<.15 and dummy.hp==100.,"Lanceur immobile et aucun dégât direct")
	var punch=InputEventMouseButton.new()
	punch.button_index=MOUSE_BUTTON_LEFT
	punch.pressed=true
	game._input(punch)
	punch.pressed=false
	game._input(punch)
	await create_timer(.14).timeout
	check(dummy.hp<83. and game.damage_numbers.size()==1,"Clic bref, dégâts et retour du poing")
	game.aim.y=.7
	say(5)
	check(await wait_for(func():return "shot" in events),"Gravité vocale dans le vide")
	check(!game.arena.fx.shots.is_empty() and !("miss" in events),"Trajet en cours avant le résultat")
	check(await wait_for(func():return "miss" in events),"Fin du tir sans cible")
	check(game.personal.cd[5]>0 and game.arena.fx.shots.is_empty(),"Recharge appliquée et projectile retiré")
	check(events.count("shot")==1 and events.count("cast")==1,"Pas de double déclenchement")
	check(game.result_line.contains("Gravité"),"Résultat de la visée sur le HUD")
	game.leave()
	await create_timer(.35).timeout
	await process_frame
	print("Parcours micro → jeu   ",events)
	quit(1 if failed else 0)
