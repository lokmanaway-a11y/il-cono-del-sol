extends SceneTree
var game
func _initialize():run.call_deferred()
func shot(label):
	await process_frame
	await RenderingServer.frame_post_draw
	var output=OS.get_environment("ICS_CAPTURES")
	if output=="":output="user://"
	root.get_texture().get_image().save_png(output.path_join(label+".png"))
	print("CAPTURE ",label)
func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.voice=0
	game.cfg.third=true
	game.cfg.shadow=false
	game.kit=[0,3,2,5,15]
	game.ui.title_click(0)
	game.selection=15
	await shot("cards")
	game.ui.validate()
	for i in 12:await physics_frame
	var film=OS.get_environment("ICS_FILM")
	if not film.is_empty():
		for id in [1,-1]:game.sim.players[id].position.z-=4.
		for i in 9:await process_frame
	# Viser le mannequin depuis la caméra à l'épaule.
	for i in 4:
		var delta=game.sim.players[-1].center()-game.arena.camera.position
		game.aim=Vector2(atan2(-delta.x,-delta.z),atan2(delta.y,delta.slide(Vector3.UP).length()))
		await process_frame
	if not film.is_empty():
		await record(film)
		return
	await shot("shoulder")
	Engine.time_scale=.064
	game.cast=15
	while game.sim.players[1].ult>99.:await physics_frame
	await create_timer(.165).timeout
	await shot("palm-player")
	game.set_process(false)
	var cam=game.arena.camera
	cam.position=Vector3(-2.2,3.8,-7.3)
	cam.look_at(Vector3(0,3.72,10.))
	cam.fov=43
	await shot("palm-front")
	await create_timer(.125).timeout
	await shot("palm-clap")
	cam.position=Vector3(5.5,1.5,2.1)
	cam.look_at(Vector3(0,1.25,3.2))
	cam.fov=52
	await create_timer(.078).timeout
	await shot("impact")
	await create_timer(.125).timeout
	print("Paume PV ",game.sim.players[-1].hp)
	var passed=game.sim.players[-1].hp==54.
	game.set_process(true)
	Engine.time_scale=1.
	await create_timer(.9).timeout
	Engine.time_scale=.15
	game.cast=0
	await create_timer(.22).timeout
	await shot("erase")
	Engine.time_scale=1.
	await create_timer(.74).timeout
	game.set_process(false)
	cam.position=Vector3(0,14.4,22.)
	cam.look_at(Vector3(0,3,-7))
	cam.fov=64
	await shot("rooftop")
	game.leave()
	await process_frame
	quit(0 if passed else 1)

# Capture reproductible du même lancer depuis trois points de vue, à 120 i/s.
func record(view):
	var cam=Camera3D.new()
	game.arena.add_child(cam)
	if view!="jeu":cam.make_current()
	game.ui.music.stop()
	for frame in 166:
		if frame==18:game.cast=15
		await process_frame
		await RenderingServer.frame_pre_draw
		if view!="jeu":
			game.ui.hide()
			if view=="face":
				cam.position=Vector3(-1.6,3.8,-11.3)
				cam.look_at(Vector3(0,3.95,6.))
				cam.fov=43
			else:
				cam.position=Vector3(-6.7,1.54,-1.54)
				cam.look_at(Vector3(0,1.38,-1.45))
				cam.fov=50.
		await RenderingServer.frame_post_draw
		var folder=OS.get_environment("ICS_CAPTURES")
		root.get_texture().get_image().save_jpg(folder.path_join("%s%03d.jpg"%[view,frame]),.97)
	var hp=game.sim.players[-1].hp
	print("Fin de prise ",view," ",hp)
	game.leave()
	await process_frame
	quit(0 if hp==54. else 1)
