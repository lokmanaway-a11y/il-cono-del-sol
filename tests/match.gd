extends SceneTree
# Deux processus exécutent la scène de production. Les seules conditions imposées
# sont la disposition initiale du duel, les PV de la cible et la durée de manche.
var game
var host=false
var failed=false
var seen=[]
var packets=0
func _initialize():call_deferred("go")
func check(valid,msg):
	if !valid:
		printerr("ÉCHEC ",msg)
		failed=true
func wait_for(predicate,desc):
	var limit=Time.get_ticks_msec()+9000
	while !predicate.call():
		if Time.get_ticks_msec()>limit:
			printerr("Délai dépassé ",desc," ",game.screen," ",game.toast)
			quit(2)
			await process_frame
			return
		await process_frame
func go():
	host=OS.get_cmdline_user_args()[0]=="host"
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var audio=!OS.get_environment("DICTUM_VOICE_TEST_WAVS").is_empty()
	game.cfg.voice=2 if audio and !host else 0
	game.cfg.chat=audio
	game.cfg.talk=!host
	game.net.speech.connect(func(_id,_data):packets+=1)
	game.ui.title_click(1 if host else 2)
	game.ui.fields.nick.text="Hôte" if host else "Invité"
	game.ui.fields.code.text="KASUMI"
	game.ui.fields.port.text="35876"
	game.ui.connect_room()
	await wait_for(func():return game.screen=="lobby" and game.net.roster.size()==2,"salon")
	game.ui.edit_kit()
	game.cfg.pact=0 if host else 1
	game.kit=[4,6,7,9,13] if host else [1,2,3,5,14]
	game.ui.validate()
	game.net.effect.connect(func(e):seen.append(e.kind))
	if host:
		await wait_for(func():return game.net.kits.size()==2,"sélection")
		check(game.net.launch(),"lancement")
		check(game.remaining>360.,"préparation")
		await wait_for(func():return game.remaining<=360.,"départ")
		game.remaining=6.5
		var attacker
		for id in game.sim.players:
			if id!=1:attacker=game.sim.players[id]
		check(attacker.hp==80.,"pacte Sacrifice")
		game.sim.players[1].position=Vector3(0,.1,0)
		game.sim.players[1].hp=7.
		attacker.position=Vector3(0,.1,9)
		game.sim.players[1].force_update_transform()
		attacker.force_update_transform()
	else:
		await wait_for(func():return game.playing and !game.state.is_empty(),"synchronisation")
		check(game.net.kits.is_empty() and game.net.pacts.is_empty(),"secrets")
		check(game.state.props.size()==12 and game.state.players.size()==2,"instantané")
		await wait_for(func():return game.remaining<10.,"manche raccourcie")
		game.aim=Vector2(0,-.055)
		if audio:
			await wait_for(func():return game.voice._worker_port!=0,"Vosk")
			var mic=game.voice._microphone
			mic.stop()
			mic.stream=AudioStreamWAV.load_from_file(OS.get_environment("DICTUM_VOICE_TEST_WAVS").path_join("france/1.wav"))
			game.voice._capture.clear_buffer()
			mic.play()
		else:
			var key=InputEventKey.new()
			key.pressed=true
			key.physical_keycode=KEY_1
			key.keycode=KEY_1
			Input.parse_input_event(key)
	await wait_for(func():return "kill" in seen,"élimination")
	await wait_for(func():return game.state.players[1].respawn>0,"mort")
	if audio:
		if host:
			print("Trames de voix reçues ",packets)
			check(packets>=4 and game.voice._peers.size()==1,"réception du chat spatial")
		else:check(game.word=="Paralysie","incantation reconnue")
	if !host:
		check(game.personal.cd[1]>0.,"recharge")
		check(game.state.players[game.mine].kills==1,"élimination créditée")
	await wait_for(func():return game.state.players[1].hp==100.,"réapparition")
	await wait_for(func():return game.screen=="results","classement")
	check(game.scores[1].deaths==1 and game.scores.size()==2,"score")
	if host:
		await create_timer(.3).timeout
		game.net.rematch()
	await wait_for(func():return game.screen=="lobby","rejouer")
	check(!game.net.roster[game.net.mine].ready,"remise à zéro")
	await create_timer(.35 if host else .12).timeout
	game.leave()
	await process_frame
	print("MATCH ", "HÔTE" if host else "CLIENT", " ",seen," ", "ÉCHEC" if failed else "OK")
	quit(1 if failed else 0)
