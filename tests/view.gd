extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var map=load("res://world/kasumi.gd").new()
	root.add_child(map)
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=78
	cam.position=Vector3(0,1.59,10)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://view.png")
	quit()
