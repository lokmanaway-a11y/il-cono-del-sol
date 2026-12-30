extends SceneTree
const Actor=preload("res://art/actor.gd")
const Pose=preload("res://art/barrage_pose.gd")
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

func local_fist(actor,i):
	return actor.to_local(Pose.fist(actor,i))

func verify(actor):
	for age in [.0,.075,.2,.77,1.30,1.45,1.6]:
		actor.preview("Sprint_Loop",.21)
		var prev=[]
		for part in actor.pieces:prev.append(part.transform)
		Pose.command(actor,age)
		for index in [4,5,8,9,10,11]:
			check(prev[index].is_equal_approx(actor.pieces[index].transform),"appuis de course")
		if age==0. or age==1.6:
			for i in 12:check(prev[i].is_equal_approx(actor.pieces[i].transform),"transition sans décalage")
		if age>=.2 and age<=1.30:
			var arm=actor.to_local(Pose.shoulder(actor,1))
			var hand=local_fist(actor,1)
			check(hand.z-arm.z<-.54,"bras droit tendu")
			check(absf(hand.x-arm.x)<.09 and hand.y>arm.y,"direction de commande")
			check(local_fist(actor,0).distance_to((actor.limbs[4].position+actor.limbs[5].position)*.5)<.242,"main gauche à la hanche")
			if actor.skin==5:
				check(actor.rig.surface.mesh!=actor.rig.MODEL,"index Polly")
			else:
				var sk=actor.rig.skeleton
				check(sk.get_bone_pose(13).basis.is_equal_approx(Basis.IDENTITY),"index droit")
				check(sk.get_bone_pose(16).basis.y.z>.7,"majeur replié")
	if actor.skin==5:check(actor.rig.surface.mesh==actor.rig.MODEL,"restauration du maillage de Polly")
	Pose.command(actor,.8)
	actor.preview("Idle_Loop",0.)
	Pose.command(actor,-1.)
	if actor.skin==5:check(actor.rig.surface.mesh==actor.rig.MODEL,"interruption de l'ordre")
	if actor.skin==5:
		Pose.command(actor,.8)
		actor.preview("Idle_Loop",0.)
		Pose.rush(actor,.2)
		check(actor.rig.surface.mesh==actor.rig.MODEL,"poing fermé après un changement de rôle")
	var peaks=[]
	for strike in 13:
		var age=1.30 if strike==12 else .20+strike*.085
		var side=1-strike%2
		actor.preview("Idle_Loop",0.)
		Pose.rush(actor,age)
		var shoulder=actor.to_local(Pose.shoulder(actor,side))
		var hit=local_fist(actor,side)
		peaks.append(hit)
		check(hit.z<shoulder.z-.53,"allonge du coup %d"%strike)
		check(hit.z<local_fist(actor,1-side).z-.32,"alternance du coup %d"%strike)
		for dt in [-.034,.046]:
			actor.preview("Idle_Loop",0.)
			Pose.rush(actor,age+dt)
			check(local_fist(actor,side).z>hit.z+.055,"contact à %.3f s"%age)
	check(peaks[12].z<peaks[0].z-.11,"dernier direct plus appuyé")
	check(absf(peaks[3].y-peaks[2].y)>.045,"hauteurs variées")
	for t in [0.,1.55]:
		actor.preview("Idle_Loop",0.)
		var fist=Pose.fist(actor,0)
		Pose.rush(actor,t)
		check(Pose.fist(actor,0).is_equal_approx(fist),"fondu du double")
	var prior=[]
	var angles=[]
	for frame in 190:
		actor.preview("Idle_Loop",0.)
		Pose.rush(actor,frame/120.)
		for i in 2:
			var point=Pose.fist(actor,i)
			if not frame:prior.append(point)
			check(point.is_finite() and point.distance_to(prior[i])<.224,"trajectoire continue")
			prior[i]=point
			var q=actor.elbows[i].global_basis.get_rotation_quaternion()
			if not frame:angles.append(q)
			check(angles[i].angle_to(q)<.68,"pas de retournement du poignet")
			angles[i]=q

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
	for skin in [0,1,2,3,5]:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(skin)
		actor.rotation.y=PI+1.24
		actor.position.x=(chamber.size()-2)*1.47-.21
		chamber.append(actor)
		verify(actor)
	if capture!="":
		camera.size=8.16
		for cue in [["garde",.067,false],["ordre",.41,false],["droite",.20,true],["gauche",.285,true],["retrait",1.20,true],["final",1.30,true]]:
			for actor in chamber:
				actor.preview("Idle_Loop",0.)
				if cue[2]:Pose.rush(actor,cue[1])
				else:Pose.command(actor,cue[1])
			await snap(cue[0])
		camera.size=2.14
		camera.position=Vector3(chamber[0].position.x+.29,1.29,6.)
		for i in [0,4]:
			var actor=chamber[i]
			actor.preview("Idle_Loop",0.)
			Pose.command(actor,.7)
			camera.position.x=actor.position.x+.29
			await snap("index-"+str(i))
		camera.size=3.76
		camera.position=Vector3(0,.92,6.)
		for i in chamber.size():
			var actor=chamber[i]
			actor.visible=i<2
			actor.position.x=1.42*i-.81
			actor.rotation.y=PI+.47 if i==0 else .44
			actor.preview("Idle_Loop",0.)
			Pose.command(actor,.53)
		await snap("face-dos")
	print("Barrage · 5 tenues, 13 frappes, ",checks," vérifications, ",failures," échec(s)")
	quit(int(failures>0))
