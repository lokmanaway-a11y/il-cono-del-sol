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
func go():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await shot("title")
	game.kit=[0,1,2,4,13]
	game.cfg.pact=0
	game.cfg.voice=0
	game.ui.title_click(0)
	await shot("loadout")
	game.ui.validate()
	await physics_frame
	await physics_frame
	await shot("training")
	game.cast=1
	await physics_frame
	await physics_frame
	await shot("power")
	game.cast=0
	await physics_frame
	await physics_frame
	await shot("fold")
	game.go("pause")
	await shot("pause")
	game.ui.options()
	await shot("options")
	game.leave()
	game.ui.title_click(1)
	await shot("create")
	game.leave()
	await process_frame
	quit()
