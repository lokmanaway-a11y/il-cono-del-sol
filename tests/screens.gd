extends SceneTree
var game
func _initialize():call_deferred("go")
func shot(label):
	await process_frame
	await RenderingServer.frame_post_draw
	var output=OS.get_environment("DICTUM_CAPTURE")
	if output=="":output="user://"
	root.get_texture().get_image().save_png(output.path_join(label+".png"))
	print("CAPTURE ",label," draw ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," FPS ",Engine.get_frames_per_second())
func frames(count):
	for i in count:await physics_frame
func go():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await shot("title")
	game.kit=game.DEFAULT_KIT.duplicate()
	game.cfg.pact=0
	game.cfg.voice=2
	game.ui.title_click(0)
	await shot("loadout")
	game.ui.validate()
	await frames(24)
	await shot("training")
	game.cast=0
	await frames(3)
	await shot("fold")
	game.fist_tap=true
	await frames(4)
	await shot("punch")
	game.aim.y=.32
	game.cast=5
	await frames(6)
	await shot("projectile")
	await frames(39)
	await shot("miss")
	game.go("pause")
	await shot("pause")
	game.ui.options()
	await frames(50)
	await shot("options")
	game.leave()
	game.ui.title_click(1)
	await shot("create")
	game.leave()
	await process_frame
	quit()
