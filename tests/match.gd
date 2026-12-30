extends SceneTree
# Deux processus exécutent la scène de production. Les seules conditions imposées
# sont la disposition initiale du duel, les PV de la cible et la durée de manche.
var game
var host=false
var failed=false
var seen=[]
var packets=0
var with_bots=OS.has_environment("ICS_BOTS")
var blades=OS.has_environment("ICS_HIRAISHIN")
var rika=OS.has_environment("ICS_RIKA")
var priorities=[]
var recipients=[]
var rika_hits=[]
var rika_ko_at=0
var barrage=OS.has_environment("ICS_BARRAGE")
var full=OS.has_environment("ICS_FULL_MATCH")
var folder=OS.get_environment("ICS_CAPTURES")
func shot(stage):
	if folder.is_empty():return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(("host" if host else "client")+"-"+stage+".png"))
func _initialize():call_deferred("go")
func check(valid,msg):
	if !valid:
		printerr("ÉCHEC ",msg)
		failed=true
func wait_for(predicate,desc):
	var limit=Time.get_ticks_msec()+(650000 if full and desc=="classement" else 45000 if desc=="salon" else 25000)
	while !predicate.call():
		if Time.get_ticks_msec()>limit:
			printerr("Délai dépassé ",desc," ",game.screen," ",game.toast," ",seen)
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
	var brawl=!audio and OS.get_environment("CONO_DUEL")=="1"
	game.cfg.voice=2 if audio and !host else 0
	game.cfg.chat=audio
	game.cfg.talk=!host
	game.net.speech.connect(func(_id,_data):packets+=1)
	game.ui.title_click(1 if host else 2)
	game.net.direct_allowed=OS.has_environment("ICS_DIRECT") and not (host and OS.has_environment("ICS_GUEST_ONLY"))
	game.ui.fields.nick.text="Hôte" if host else "Invité"
	game.cfg.third=false
	game.cfg.shadow=false
	game.cfg.skin=0 if host or OS.has_environment("ICS_SAME_SKIN") else 1
	if host:
		game.ui.cloud=false
	else:game.ui.fields.address.text=OS.get_environment("ICS_WS") if OS.has_environment("ICS_WS") else "127.0.0.1"
	if host:
		check(game.net.host(game.ui.fields.nick.text,game.cfg.skin,false,false),"ouverture locale")
	else:game.ui.connect_room()
	await wait_for(func():return game.screen=="lobby" and game.net.roster.size()==2,"salon")
	print("LOBBY ",game.net.roster, " WS 127.0.0.1:7777")
	var remote=game.net.roster.keys().filter(func(id):return id!=game.net.mine)[0]
	if OS.has_environment("ICS_REQUIRE_DIRECT"):
		await wait_for(func():return game.net.using_direct(remote),"liaison directe")
		print("DIRECT établi")
	elif OS.has_environment("ICS_GUEST_ONLY"):
		await create_timer(.5).timeout
		check(game.net._paths.is_empty(),"aucune négociation unilatérale")
	await shot("lobby")
	game.ui.edit_kit()

	game.kit=[4,6,7,9,13] if host else [1,2,3,5,14]
	if brawl and !host:game.kit=[0,5,2,7,14]
	if blades and !host:game.kit=[1,2,3,16,14]
	if rika and !host:game.kit=[1,2,3,5,18]
	if barrage and !host:game.kit=[17,2,3,5,14]
	game.ui.validate()
	check(game.screen=="lobby" and !game.net.roster[game.net.mine].ready,"validation locale avant prêt")
	if OS.has_environment("ICS_SAME_SKIN"):
		check(game.lobby_dye(game.net.mine,0)==(0 if host else 1),"teinte distincte")
	game.ui.toggle_ready()
	game.net.effect.connect(func(e):seen.append(e.kind))
	if rika:
		game.net.effect.connect(func(e):
			if e.spell!=18:return
			if e.kind=="focus":priorities.append(e.target)
			if e.kind=="impact":recipients.append(e.target)
			if e.kind=="hit":rika_hits.append(e.value)
			if e.kind=="kill" and e.target==1:rika_ko_at=recipients.size())
	if host:
		await wait_for(func():return game.net.kits.size()==2,"sélection")
		game.net.bots=with_bots
		check(game.net.launch(),"lancement")
		check(game.remaining>360.,"préparation")
		if OS.has_environment("ICS_FALLBACK"):
			await wait_for(func():return game.net._paths[remote].received>=5,"commandes directes")
			game.net._paths[remote].close()
			print("DIRECT interruption en cours de jeu")
		await wait_for(func():return game.remaining<=360.,"départ")
		print("START seed=",game.net.match_seed," spawn=",game.points[0])
		if not full:game.remaining=6.5
		var attacker
		for id in game.sim.players:
			if id>1:attacker=game.sim.players[id]
		check(attacker.hp==100.,"PV initiaux uniformes")
		if with_bots:
			# Les points aléatoires de l’avenue peuvent placer une IA entre les duellistes.
			for id in [-2,-3]:
				var bot=game.sim.players[id]
				print("IA ",id," départ ",bot.position)
				bot.reset_to(Vector3(-10. if id==-2 else 12.,7.4,17.))
				bot.force_update_transform()
		var me=game.sim.players[1]
		me.reset_to(Vector3(13,.03,-4.1))
		me.yaw=0.
		me.pitch=0.
		me.force_update_transform()
		game.sim.combat.punch(me,1.)
		check(game.sim.shutters.masks[0]!=0,"ouverture de la supérette par l’hôte")
		game.sim.combat.cast(me,2,false)
		check(me.cd[2]==0.,"refus de Répulsion hors kit en réseau")
		game.sim.players[1].position=Vector3(0,.1,0)
		game.sim.players[1].hp=20. if brawl else 6.
		attacker.position=Vector3(0,.1,9)
		if rika:
			game.sim.players[1].hp=9. if with_bots else 13.
			if with_bots:game.sim.bots_active=false
			attacker.position.z=3.5
			attacker.ult=100.
		if barrage:
			game.sim.players[1].hp=48.
			attacker.position.z=3.12
		game.sim.players[1].force_update_transform()
		attacker.force_update_transform()
		if OS.has_environment("ICS_DANSES"):
			await wait_for(func():return game.arena.actors[remote].dance.current==8,"danse de l’invité chez l’hôte")
			print("HÔTE · Back on 74 · lancement ",game.net.dances[remote].serial)
			await wait_for(func():return not game.net.dances.has(remote),"arrêt de la danse")
	else:
		await wait_for(func():return game.playing and !game.state.is_empty(),"synchronisation")
		print("START seed=",game.net.match_seed," spawn=",game.points[0])
		check(game.net.kits.is_empty(),"secrets")
		await wait_for(func():return game.state.props.size()==game.arena.City.PROPS.size(),"objets complets")
		check(game.state.players.size()>=2,"instantané")
		await wait_for(func():return game.remaining<=(360. if full else 10.),"début")
		await wait_for(func():return game.arena.city.shutters.masks[0]!=0,"réplication de la brèche")
		if with_bots:
			check(game.state.players.has(-2) and game.state.players.has(-3) and game.net._bot_serial>0,"deux IA transmises en groupe")
			print("BOTS ",game.net._bot_serial," / PLAYERS ",game.net._state_serial)
		var gap=PhysicsRayQueryParameters3D.create(Vector3(13,1.3,-4.6),Vector3(13,1.3,-6.8),1)
		await physics_frame
		check(game.arena.get_world_3d().direct_space_state.intersect_ray(gap).is_empty(),"passage dégagé chez l’invité")
		game.aim=Vector2(0,-.055)
		if OS.has_environment("ICS_DANSES"):
			await wait_for(game.dances.can_start,"état disponible pour danser")
			check(game.dances.request(8),"demande de danse")
			await wait_for(func():return game.arena.actors[game.mine].dance.current==8,"danse de l’invité confirmée")
			print("INVITÉ · Back on 74 · lancement ",game.net.dances[game.mine].serial)
			await create_timer(.48).timeout
			check(game.dances.request(-1),"arrêt de la danse")
			await wait_for(func():return not game.dances.local_active(),"arrêt confirmé par l’hôte")
		await shot("duel")
		if blades:
			check(game.personal.kunai==1 and not game.personal.marked,"réserve privée initiale")
			game.aim=Vector2(0,-.37)
			_press(KEY_X)
			await wait_for(func():return game.personal.marked and game.mine in game.arena.fx.anchors,"ancre réseau")
			check(game.personal.kunai==0 and game.state.players[1].hp==6.,"aucun dégât à la pose")
			await shot("ancre")
			_press(KEY_4)
			await wait_for(func():return not game.personal.marked and game.state.players[game.mine].pos.z<6.,"téléportation réseau")
			check(game.mine not in game.arena.fx.anchors and game.personal.cd[16]>0.,"marque consommée")
			print("HIRAISHIN CLIENT ",game.state.players[game.mine].pos," stock ",game.personal.kunai)
			game.aim=Vector2(0,-.10)
		if brawl:
			# Tir dans le ciel, attraction puis clic court dans la même frame.
			game.aim.y=.85
			game.cast=5
			await wait_for(func():return "shot" in seen,"départ")
			check("miss" not in seen and !game.arena.fx.shots.is_empty(),"projectile visible")
			await wait_for(func():return "miss" in seen,"tir sans cible")
			check(game.personal.cd[5]>0 and game.arena.fx.shots.is_empty(),"recharge et retrait")
			game.aim.y=-.055
			game.cast=0
			await wait_for(func():return game.state.players[1].stun>0,"attraction")
			var position=game.state.players[game.mine].pos
			check(position.distance_to(game.state.players[1].pos)<1.65,"à portée de poing")
			check(absf(position.z-9.)<.1 and game.state.players[1].hp==20.,"lanceur immobile et dégâts nuls")
			var click=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=true
			game._input(click)
			click.pressed=false
			game._input(click)
		elif audio:
			await wait_for(func():return game.voice._worker_port!=0,"tinyASR")
			var mic=game.voice._microphone
			mic.stop()
			mic.stream=AudioStreamWAV.load_from_file(OS.get_environment("DICTUM_VOICE_TEST_WAVS").path_join("france/1.wav"))
			game.voice._capture.clear_buffer()
			mic.play()
		else:
			var key=InputEventKey.new()
			key.pressed=true
			if rika:await wait_for(func():return game.personal.ult>=100.,"ultime chargé")
			key.physical_keycode=KEY_F if rika else KEY_1
			key.keycode=key.physical_keycode
			Input.parse_input_event(key)
	if rika:
		await wait_for(func():return "shot" in seen,"apparition")
		check(game.arena.rikas.size()==1,"une gardienne sur chaque poste")
		if host and with_bots:
			var other=game.sim.players[-2]
			await wait_for(func():return recipients.size()>=1,"frappe sur l’hôte")
			game.sim.place(other,Vector3(1.65,.03,3.5),Vector3.ZERO)
			other.spawn_guard=0.
			await wait_for(func():return recipients.size()>=2,"frappe sur l’IA")
			game.sim.place(other,Vector3(4.35,.03,3.5),Vector3.ZERO)
		await wait_for(func():return seen.count("impact")>=3,"troisième frappe")
		check(seen.count("impact")==3 and seen.count("shot")==1,"une seule série")
		if with_bots:
			print("RIKA priorités ",priorities," / frappes ",recipients)
			check(priorities.slice(0,3)==[1,-2,1] and recipients==[1,-2,1],"les deux postes suivent le changement en pleine rafale")
	if barrage:
		await wait_for(func():return game.state.players[1].barrage_locked,"prise du Barrage")
		check(game.arena.barrages.size()==1,"une seule invocation")
		if game.arena.barrages.size()==1:
			var echo=game.arena.barrages.values()[0]
			print("BARRAGE prise ",echo.age," s, cri ",echo.cri.playing,", échelle ",echo.actor.scale)
			await wait_for(func():return seen.count("impact")>=5,"milieu de la rafale")
			print("BARRAGE en cours ",echo.age," s, cri ",echo.cri.playing,", échelle ",echo.actor.scale)
			check(echo.cri.playing and echo.actor.scale.is_equal_approx(Vector3.ONE*1.4),"cri et double agrandi sur les deux postes")
	await wait_for(func():return "kill" in seen,"élimination")
	if rika:
		# Chaque griffe retire 5 PV, dans la limite de la vie restante.
		check(rika_ko_at==3 and rika_hits.slice(0,3)==[5.,5.,4. if with_bots else 3.],"dégâts transmis et KO à la troisième frappe")
		print("RIKA dégâts ",rika_hits.slice(0,3)," / KO à la frappe ",rika_ko_at)
	if barrage:
		await wait_for(func():return seen.count("impact")==13,"treizième impact")
	if blades:
		check("shot" in seen and "impact" in seen and "cast" in seen, "lancer, ancrage et échange transmis")
		if host:check(game.personal.kunai==0 and not game.personal.marked, "inventaire de l’hôte isolé")
	# La notification de KO peut précéder le paquet de positions transmis à 60 Hz.
	await wait_for(func():return game.state.players[1].respawn>0,"mort")
	if barrage:check(not game.state.players[1].barrage_locked,"libération au KO")
	if audio:
		if host:
			print("Trames de voix reçues ",packets)
			check(packets>=4 and game.voice._peers.size()==1,"réception du chat spatial")
		else:check(game.word=="Paralysie","incantation reconnue")
	if !host:
		check(game.personal.cd[18 if rika else 17 if barrage else (0 if brawl else 1)]>0.,"recharge")
		if brawl:check(game.damage_numbers[0][1]=="Coup de poing","affichage de la cause")
		check(game.state.players[game.mine].kills==1,"élimination créditée")
	var route=game.net._paths.get(remote)
	var direct=game.net.using_direct(remote)
	if route:print("TRANSPORT ",route.rtc.is_open()," direct ",route.rtt," ms WS ",route.ws_rtt," ms, confirmations ",route._samples," dernière ",Time.get_ticks_msec()-route._last_ack," ms")
	print("KILL ",game.state.players[1].deaths," t=",game.remaining," RTT ",game.net.ping_ms," ms direct=",direct," paquets directs envoyés/reçus ",route.sent if route else 0,"/",route.received if route else 0," WS=",roundi(game.net._ping_ms))
	if OS.has_environment("ICS_REQUIRE_DIRECT"):
		check(route and route.sent>0 and route.received>0,"échanges directs réels")
		check(direct!=OS.has_environment("ICS_FALLBACK"),"chemin attendu après fermeture éventuelle")
	await shot("kill")
	await wait_for(func():return game.state.players[1].hp==100.,"réapparition")
	print("RESPAWN ",game.state.players[1].hp," t=",game.remaining)
	await shot("respawn")
	if full:
		game.cfg.third=true
		for t in [300,240,180,120,60,10]:
			await wait_for(func():return game.remaining<t,"classement")
			print("TIME ",game.remaining)
			if t==180:await shot("middle")
	await wait_for(func():return game.screen=="results","classement")
	await shot("results")
	print("RESULTS ",game.scores)
	check(game.scores[1].deaths==1 and game.scores.size()==(4 if with_bots else 2),"score")
	if host:
		await create_timer(2. if full else .5).timeout
		game.net.rematch()
	await wait_for(func():return game.screen=="lobby","rejouer")
	await shot("return")
	print("LOBBY RETURN ",game.net.roster)
	check(!game.net.roster[game.net.mine].ready,"remise à zéro")
	await create_timer(.35 if host else .12).timeout
	game.leave()
	# Laisser au mixeur le temps de relâcher la piste en boucle avant la fermeture.
	game.ui.music.stop()
	await create_timer(.2).timeout
	print("MATCH ", "HÔTE" if host else "CLIENT", " ",seen," ", "ÉCHEC" if failed else "OK")
	quit(1 if failed else 0)


func _press(code):
	var key=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=code
	key.keycode=code
	game._input(key)
