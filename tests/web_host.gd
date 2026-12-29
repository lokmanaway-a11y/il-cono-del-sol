extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.voice=0
	game.cfg.shadow=false
	game.ui.title_click(1)
	game.ui.fields.code.text="KASUMI"
	game.ui.fields.port.text="35876"
	game.ui.cloud=true
	game.ui.connect_room()
	game.net.ready_up(game.kit,game.cfg.skin)
	print("HOST READY")
	while game.net.roster.size()<2:await process_frame
	print("BROWSER IN LOBBY")
	while game.net.kits.size()<2:await process_frame
	if !game.net.launch():
		quit(2)
		return
	print("GAME STARTED")
	var start=null
	var moved=false
	var spell=false
	for i in 5400:
		await physics_frame
		for id in game.sim.players:
			if id==1:continue
			var actor=game.sim.players[id]
			var horizontal=Vector2(actor.position.x,actor.position.z)
			if start==null:start=horizontal
			if not moved and horizontal.distance_to(start)>.2:
				moved=true
				print("MOVE OK")
			if not spell and actor.cd[0]>0:
				spell=true
				print("SPELL OK")
	quit()
