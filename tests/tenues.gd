extends SceneTree
# Tour de contrôle des tenues de Kasumi sous lumière de studio.
const Actor=preload("res://art/actor.gd")
var actors=[]
var camera=Camera3D.new()
func _initialize():
	run.call_deferred()

func shot(label):
	await process_frame
	await RenderingServer.frame_post_draw
	var output=OS.get_environment("ICS_CAPTURES")
	if output=="":output="user://"
	root.get_texture().get_image().save_png(output.path_join(label+".png"))
	print("CAPTURE ",label)

func run():
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202033")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b1bde8")
	env.ambient_light_energy=.55
	root.world_3d.environment=env
	for i in 3:
		var light=DirectionalLight3D.new()
		root.add_child(light)
		light.light_energy=[1.16,.54,1.88][i]
		light.rotation_degrees=[Vector3(-36,-41,0),Vector3(-5,58,0),Vector3(-32,160,0)][i]
		light.light_color=Color(["ffe4cf","b2d8ff","ffa273"][i])

	for k in 4:
		var avatar=Actor.new()
		root.add_child(avatar)
		avatar.build(k)
		avatar.position.x=(k-1.5)*.98
		avatar.rotation.y=PI-.24
		avatar.preview("Idle_Loop",.3)
		actors.append(avatar)
		var n=0
		var mesh=avatar.rig.surface.mesh
		for i in mesh.get_surface_count():n+=mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
		print(k,"   triangles ",n)
	root.add_child(camera)
	camera.position=Vector3(0,1.01,6)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.24
	await shot("tenues")
	for avatar in actors:avatar.rotation.y=-.18
	await shot("tenues-dos")
	for i in 4:
		actors[i].rotation.y=PI-.23
		actors[i].position.x=(i-1.5)*.46
	camera.position=Vector3(0,1.52,6)
	camera.size=1.16
	await shot("masques")
	quit()
