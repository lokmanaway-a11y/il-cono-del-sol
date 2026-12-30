extends SceneTree
const Actor=preload("res://art/actor.gd")
const Pose=preload("res://art/ultimate_pose.gd")
var capture=OS.get_environment("ICS_CAPTURES")
var checks:=0
var failures:=0
var chamber=[]
var camera=Camera3D.new()

func _initialize():run.call_deferred()

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		if failures<8:printerr("ÉCHEC ",message)
		failures+=1

func snap(label:String):
	if capture=="" or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(capture.path_join(label+".jpg"),.97)

func run():
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("4a4b67")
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
	root.add_child(camera)
	camera.position=Vector3(0,1.02,6)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.size=4.5
	for skin in [0,1,2,3]:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(skin)
		actor.rotation.y=PI
		actor.position.x=(skin-1.5)*1.84
		chamber.append(actor)
	camera.size=7.6
	for spell in [15,13]:
		for actor in chamber:actor.visible=true
		camera.position=Vector3(0,1.05,6.)
		camera.size=7.6
		for a in chamber:
			a.start_ultimate(spell)
			for time in [0.,.03,.12,.33,.41,.58]:
				a.preview("Idle_Loop",0.)
				Pose.body(a,time)
				a.rig.follow(a.pieces)
				Pose.fingers(a,time)
				for k in 56:
					check(a.rig.skeleton.get_bone_pose(k).is_finite(),"os valide")
			var right=a.rig._bone[11]
			var left=a.rig._bone[32]
			if spell==15:
				check(right.basis.z.y>.94 and left.basis.z.y>.94,"paumes tournées vers le ciel")
				check(right.origin.x>.5 and left.origin.x<-.5,"bras ouverts")
				check(a.rig._bone[50].origin.y>.29 and a.rig._bone[54].origin.y>.29,"lévitation")
			else:
				check(right.origin.y>1.36 and abs(right.origin.x)<.27,"main droite près du visage")
				check(right.basis.y.y>.92 and left.origin.y>1.24,"signe vertical et prise du col")
				check(a.rig.skeleton.get_bone_pose(12).basis.y.x<-.21 and a.rig.skeleton.get_bone_pose(15).basis.y.x>.21,"doigts croisés")
			for i in 2:
				var hand=Actor.hand(a,i*2-1,a.skin)
				var normal=hand.mesh
				a.ultimate_time=.4
				a.ultimate_hands(hand,i)
				check(hand.mesh!=normal,"main FPS spéciale")
				a.ultimate_time=-1.
				a.ultimate_hands(hand,i)
				check(hand.mesh==normal,"poing rétabli")
				hand.free()
		await snap("paumes" if spell==15 else "sphere")
		for actor in chamber:actor.visible=actor==chamber[2]
		camera.position=Vector3(chamber[2].position.x,1.485 if spell==13 else 1.08,6.)
		camera.size=1.28 if spell==13 else 3.94
		await snap("paumes-kai" if spell==15 else "sphere-kai")
	print("Deux techniques ultimes, quatre tenues, ",checks," vérifications, ",failures," échec(s)")
	quit(int(failures>0))
