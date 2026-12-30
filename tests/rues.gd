extends SceneTree
# Même angle sur la rue et les vitrines, avec et sans ombres dynamiques.
var folder:=OS.get_environment("ICS_CAPTURES")
func _initialize():run.call_deferred()

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.cfg.voice=0
	game.cfg.shadow=true
	game.cfg.skin=0
	game.begin(true)
	game.ui.hide()
	game.ui.music.stop()
	game.set_process(false)
	game.set_physics_process(false)
	var a=game.arena
	var sim=game.sim
	var player=sim.players[1]
	player.reset_to(Vector3(1.,.04,9.))
	player.spawn_guard=0.
	sim.bots_active=false
	await physics_frame
	for i in 12:sim.step(1./60.,{1:{}})
	var state=sim.snapshot()
	game.receive(state,sim.private_state(1))
	for i in 12:a.render(state,.016)
	var c=a.camera
	var points=[Vector3(1.63,1.48,12.05),Vector3(-3.05,1.48,9.75),Vector3(3.55,3.8,20.)]
	var sight=[Vector3(0.,1.56,0.),Vector3(-8.,1.65,7.15),Vector3(-2.,1.5,12.)]
	for j in 4:
		if j==3:a.quality(false)
		c.position=points[j%3]
		c.look_at(sight[j%3])
		c.fov=55.
		await RenderingServer.frame_post_draw
		var t:=Time.get_ticks_usec()
		for i in 4:await RenderingServer.frame_post_draw
		print("Rue ",j," · ",(Time.get_ticks_usec()-t)/4000.," ms")
		if folder:root.get_texture().get_image().save_jpg(folder.path_join("Rue%d.jpg"%j),.96)
	game.leave()
	await process_frame
	quit()
