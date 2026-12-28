extends SceneTree
# Tour complet d'entraînement, temps de jeu fixe et reproduction de plusieurs effets.
func _initialize():call_deferred("go")
func go():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.kit=[0,1,2,5,13]
	game.cfg.voice=0
	game.cfg.pact=0
	game.begin(true)
	game.sim.bots_active=true
	var start=Time.get_ticks_msec()
	var death_count=0
	var peak=0
	for tick in 21605:
		await physics_frame
		if game.screen=="results":break
		if tick%138==0:game.cast=game.kit[(tick/138)%5]
		if tick%101==0:game.jump=true
		if tick%51==0:game.aim.x+=.23
		if tick%60==0:
			peak=maxi(peak,int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			for player in game.sim.players.values():
				if !player.position.is_finite() or player.hp<0:
					quit(2)
					return
		if tick%5400==0:print("Chrono ",game.remaining, "  nœuds ",peak)
	for id in game.scores:
		death_count+=game.scores[id].deaths
	print("Manche ",game.screen," morts ",death_count," temps mur (ms) ",Time.get_ticks_msec()-start," pic mesuré de nœuds ",peak)
	var ok=game.screen=="results" and death_count>0
	game.leave()
	# Le mixeur rend ses références en temps réel, même avec --fixed-fps.
	for frame in range(10):
		await process_frame
		OS.delay_msec(20)
	quit(0 if ok else 1)
