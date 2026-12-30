extends SceneTree
# Tour du noyau à temps figé et comparaison du décor avec et sans réfraction.
var out=OS.get_environment("ICS_CAPTURES")
var game
var failures:=0
func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:
		push_error(label)
		failures+=1

func snap(label):
	if DisplayServer.get_name()=="headless":return
	RenderingServer.force_draw()
	if not out.is_empty():root.get_texture().get_image().save_jpg(out.path_join(label+".jpg"),.98)

func run():
	RenderingServer.render_loop_enabled=false
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"music":false,"shadow":false,"skin":0,"third":true,"shake":.68},true)
	game.kit=[0,1,2,5,13]
	game.begin(true)
	for i in 7:await process_frame
	game.ui.hide()
	game.set_process(false)
	game.set_physics_process(false)
	root.scaling_3d_scale=1.
	root.msaa_3d=Viewport.MSAA_2X
	var camera=Camera3D.new()
	game.arena.add_child(camera)
	camera.fov=52.
	camera.make_current()
	var center=Vector3(-1.,2.55,1.)
	var fx=game.arena.fx
	fx.infinite_space(center,6.5)
	var lens=fx.get_child(-1)
	lens.set_process(false)
	lens.pose(.72)
	check(lens.core.mesh is SphereMesh and lens.shell.mesh is SphereMesh,"deux volumes")
	check(lens.core.scale.x>1.4 and lens.core.position==Vector3.ZERO,"noyau à l'échelle")
	check(lens.grains.multimesh.instance_count==96,"éclats en orbite")
	for k in 4:
		camera.position=center+[Vector3(0,.35,8.5),Vector3(-7.3,1.05,4.),Vector3(3.5,6.2,4.7),Vector3(1.,.04,3.8)][k]
		camera.look_at(center)
		camera.force_update_transform()
		await process_frame
		snap("vue"+str(k))
		if k==0:
			lens.lens.set_shader_parameter("strength",0.)
			snap("sans")
			lens.lens.set_shader_parameter("strength",1.)
			lens.pose(1.34)
			await process_frame
			snap("onde")
			lens.pose(.72)
	lens.set_process(true)
	for i in 99:await process_frame
	check(not is_instance_valid(lens),"nettoyage du champ")
	print("Lentille · ",failures," échecs")
	game.leave()
	game.ui.music.stop()
	for i in 8:await process_frame
	quit(int(failures>0))
