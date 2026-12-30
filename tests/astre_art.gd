extends SceneTree

const Astre=preload("res://art/astre.gd")
const Actor=preload("res://art/actor.gd")
const Pose=preload("res://art/ultimate_pose.gd")
var capture=OS.get_environment("ICS_CAPTURES")
var checks:=0
var failures:=0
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
	env.background_color=Color("728dad")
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
	camera.position=Vector3(0,1.41,6)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.size=1.2
	for skin in 4:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(skin)
		actor.rotation.y=PI
		actor.start_ultimate(20)
		for time in [0.,.11,.26,.7,1.45,2.25,2.39,2.47,2.66]:
			actor.preview("Idle_Loop",0.)
			Pose.body(actor,time)
			actor.rig.follow(actor.pieces)
			Pose.fingers(actor,time)
			for k in 56:
				check(actor.rig.skeleton.get_bone_pose(k).is_finite(),"os valide")
			if time>=.26 and time<2.4:
				var right=actor.rig._bone[11]
				var left=actor.rig._bone[32]
				check(right.origin.distance_to(left.origin)<.065,"poignets joints")
				check(right.basis.z.dot(left.basis.z)<-.95,"paumes face à face")
				check(right.basis.y.y>.95 and left.basis.y.y>.95,"doigts vers le haut")
				check(actor.rig._bone[9].origin.x>.21 and actor.rig._bone[30].origin.x<-.21,"coudes ouverts")
				if skin==2 and time==.7:await snap("astre-pose")
		for i in 2:
			var hand=Actor.hand(actor,i*2-1,skin)
			var original=hand.mesh
			actor.ultimate_time=.65
			actor.ultimate_hands(hand,i)
			check(hand.mesh!=original and hand.basis.y.normalized().y>.94,"main levée en vue subjective")
			check(absf(hand.position.x)<.04 and hand.position.y<-.19,"visée dégagée")
			actor.ultimate_time=-1.
			actor.ultimate_hands(hand,i)
			check(hand.mesh==original,"poing rétabli")
			hand.free()
		actor.free()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.fov=78.
	if capture!="" and DisplayServer.get_name()!="headless":
		var first_person=Actor.new()
		root.add_child(first_person)
		first_person.start_ultimate(20)
		first_person.ultimate_time=.6
		for i in 2:
			var hand=Actor.hand(camera,i*2-1,2)
			first_person.ultimate_hands(hand,i)
		await snap("astre-premiere-personne")
		for hand in camera.get_children():hand.free()
		first_person.free()
	camera.fov=52.
	var star=Astre.new()
	root.add_child(star)
	star.set_process(false)
	var initial=Vector3(0,1.,0.)
	var final=Vector3(0,9.,0.)
	var before=Time.get_ticks_usec()
	star.setup(initial,final,2.4)
	print("Coque de ",star.rocks.mesh.get_faces().size()/3," triangles, préparation ",Time.get_ticks_usec()-before," µs")
	for t in [.36,.70,1.14,1.72,2.07,2.36]:
		star.age=t
		star._draw_phase()
		check(star.position.distance_to(initial.lerp(final,smoothstep(0.,1.4,t)))<.002,"suivi du centre")
		camera.position=star.position+Vector3(0.,-3.,11.1)
		camera.look_at(star.position)
		await snap("astre-"+str(roundi(100.*t)))
	star.explode()
	star._process(.20)
	await snap("astre-eclats")
	check(star.burst>.19,"explosion")
	star._process(1.)
	check(star.is_queued_for_deletion(),"dispersion")
	var backup=Astre.new()
	root.add_child(backup)
	backup.setup(initial,final,2.4)
	backup._process(2.4)
	backup._process(.17)
	check(backup.burst>=0.,"explosion de secours")
	backup._process(1.1)
	check(backup.is_queued_for_deletion(),"nettoyage de secours")
	print("Astre · ",checks," vérifications, ",failures," échecs")
	quit(int(failures>0))
