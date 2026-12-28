extends SceneTree
func _initialize():call_deferred("go")
func go():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.kit=[0,1,2,4,13]
	game.cfg.voice=0
	game.cfg.shadow=false
	game.begin(true)
	game.sim.bots_active=false
	await physics_frame
	for i in 4:await RenderingServer.frame_post_draw
	var start=Time.get_ticks_msec()
	for i in 25:
		game.aim.x+=.018
		await RenderingServer.frame_post_draw
	print("FPS ",25000./float(Time.get_ticks_msec()-start)," Résolution ",root.size," Appels ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
