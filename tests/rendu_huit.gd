extends SceneTree
# Coût de soumission de huit avatars visibles, en une passe sans ombres.
const Actor=preload("res://art/actor.gd")

func _initialize():
	_run.call_deferred()

func _run():
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.05,9.)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.size=10.4
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-42,-30,0)
	var base=await measure([])
	for entry in [["8 Mika",[3,3,3,3,3,3,3,3]],["8 Polly",[5,5,5,5,5,5,5,5]],["2 Rei, 2 Sora, Kai, Mika et 2 Polly",[0,1,2,3,5,0,1,5]]]:
		var group=[]
		for skin in entry[1]:
			var actor=Actor.new()
			root.add_child(actor)
			actor.build(skin)
			actor.position.x=(group.size()-3.5)*1.23
			actor.rotation.y=PI-.37
			group.append(actor)
		var count=await measure(group)-base
		print(entry[0]," · ",count.x," triangles · ",count.y," appels de rendu")
		if OS.has_environment("ICS_CAPTURES"):
			root.get_texture().get_image().save_png(OS.get_environment("ICS_CAPTURES").path_join("huit.png"))
		for actor in group:actor.free()
	quit()

func measure(actors):
	for frame in 16:
		for i in actors.size():actors[i].preview("Sprint_Loop",fmod(frame/30.+i*.12,1.))
		await RenderingServer.frame_post_draw
	return Vector2i(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
