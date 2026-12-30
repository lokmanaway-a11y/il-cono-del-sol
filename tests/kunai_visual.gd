extends SceneTree

const Actor=preload("res://art/actor.gd")
const FX=preload("res://art/fx.gd")
var failures=0
var checks=0
var capture=OS.get_environment("ICS_CAPTURES")
var world=Node3D.new()
var fx=FX.new()
var eye=Vector3(0,1.56,0)
var target=Vector3(0,1.56,-8)

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("ÉCHEC ",label)

func snap(label:String):
	if capture=="" or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join("kunai-"+label+".png"))

func event(owner:int,kind:String,msg:String,a:Vector3,b:Vector3):
	fx.effect({"id":owner,"kind":kind,"spell":16,"msg":msg,"a":a,"b":b,"value":30.})

func run():
	root.add_child(world)
	world.add_child(fx)
	var cam=Camera3D.new()
	world.add_child(cam)
	cam.fov=52.
	cam.position=Vector3(1.59,1.19,-1.92)
	cam.look_at(Vector3(0,1.,0.))
	var sun=DirectionalLight3D.new()
	world.add_child(sun)
	sun.rotation=Vector3(-.84,2.1,0.)
	var ground=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(50,1,50)
	shape.position.y=-.5
	ground.add_child(shape)
	world.add_child(ground)
	var g=FX.G.new()
	g.box(shape.position,shape.shape.size,"302a4b")
	g.finish(world,false)
	for i in 4:
		var actor=Actor.new()
		world.add_child(actor)
		actor.build(i)
		check(actor.held_kunai==null,"sélection sans arme")
		actor.show_kunai(true)
		actor.show_kunai(true)
		check(actor.held_kunai.get_parent()==actor.elbows[1],"attaché au poignet droit")
		check(actor.held_kunai.visible and actor.elbows[1].get_child_count()==1,"une seule arme")
		if i==0:
			await snap("tenue")
			cam.position=Vector3(1.12,2.12,4.12)
			cam.rotation=Vector3.ZERO
			cam.fov=62.
			await snap("dos")
		actor.incant()
		for j in 17:
			actor.pose({"vel":Vector3.ZERO,"grounded":true,"stun":0.,"crouch":false,"pitch":0.,
				"charge":0.,"anchor":0.,"shield":0.,"reflect":0.,"silence":0.},1./60.)
		check(actor.scarf.material_override.get_shader_parameter("pull").x<-.12,"main gauche libre")
		actor.show_kunai(false)
		check(not actor.held_kunai.visible,"stock vide")
		actor.queue_free()
	await process_frame
	var fist=Actor.hand(cam,1,0)
	fist.position=Vector3(.375,-.316,-.511)
	fist.rotation=Vector3(.24,.24,-.28)
	Actor.show_kunai_fps(fist,true)
	check(fist.get_node("Kunai").visible,"vue subjective")
	cam.fov=78.
	await snap("fps")
	Actor.show_kunai_fps(fist,false)
	check(not fist.get_node("Kunai").visible,"masqué en vue subjective")
	fist.queue_free()
	var key=Vector2i(1,16)
	cam.position=Vector3(1,2.1,-3.15)
	cam.look_at(Vector3(0,1.56,-3.))
	cam.fov=55
	event(1,"shot","Kunai",eye,target)
	check(fx.shots.has(key),"vol")
	var blade=fx.shots[key]
	check(blade.basis.y.is_equal_approx(Vector3.FORWARD),"pointe orientée vers la cible")
	if capture!="" and DisplayServer.get_name()!="headless":
		blade.process_mode=Node.PROCESS_MODE_DISABLED
		cam.position=blade.position+Vector3(1.48,.46,-.08)
		cam.look_at(blade.position+Vector3.BACK*.71)
		await snap("vol")
	event(1,"impact","Planté",Vector3.FORWARD,target)
	check(fx.anchors.has(1) and not fx.shots.has(key),"ancre unique après le vol")
	var anchor=fx.anchors[1]
	check(anchor.position.is_equal_approx(target) and anchor.basis.y.is_equal_approx(Vector3.FORWARD),"position et axe de la balise")
	cam.position=target+Vector3(.75,.35,.9)
	cam.look_at(target+Vector3.BACK*.21)
	await create_timer(.3).timeout
	await snap("ancre")
	event(1,"shot","Kunai",eye,target)
	event(1,"deny","Refus",eye,eye)
	check(not fx.shots.has(key) and fx.anchors[1]==anchor,"refus sans perte de la balise")
	event(2,"impact","Planté",Vector3.DOWN,Vector3.ZERO)
	check(fx.anchors.size()==2,"deux balises indépendantes")
	var origin=Vector3(1.,1.,0.)
	cam.position=origin+Vector3(2.4,.51,-1.15)
	cam.look_at(origin)
	event(1,"cast","Hiraishin",origin,target)
	var drop=fx.get_child(-1)
	var sounds={}
	for child in fx.get_children():
		if child is AudioStreamPlayer3D and child.stream.resource_path.contains("hiraishin_"):
			sounds[child.stream.resource_path.get_file()]=child
	check(sounds.size()==2,"deux sons de téléportation")
	for clip in ["hiraishin_depart.ogg","hiraishin_arrivee.ogg"]:
		var audio=sounds.get(clip)
		check(audio!=null and audio.position.is_equal_approx(origin if "depart" in clip else target),
			"source sonore au point de l’échange "+clip)
		check(audio!=null and audio.pitch_scale==1. and audio.stream.get_length()<1.15 and not audio.stream.loop,
			"prise à vitesse normale sans boucle "+clip)
	check(drop is RigidBody3D and drop.position.is_equal_approx(origin),"chute au point de départ du saut")
	check(drop.collision_mask==1 and drop.collision_layer==0,"décor seul")
	check(fx.anchors.has(2) and not fx.anchors.has(1),"propriétaire distinct")
	if capture!="" and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture.path_join("kunai-saut.png"))
	event(2,"impact","Chute",Vector3.ZERO,Vector3.ZERO)
	var loose=fx.get_child(-1)
	check(loose is RigidBody3D and loose!=drop and fx.anchors.is_empty(),"chute en cas de perte")
	event(1,"shot","Kunai",eye,target)
	event(1,"cast","Hiraishin",origin,eye+Vector3.FORWARD*.8)
	check(fx.shots.is_empty() and fx.get_child(-1) is RigidBody3D,"saut en vol")
	event(1,"shot","Kunai",eye,target)
	event(1,"impact","Chute",target,target)
	check(fx.shots.is_empty() and fx.get_child(-1) is RigidBody3D,"perte en vol")
	for i in 94:await physics_frame
	check(drop.position.y<.35 and drop.position.y>0.,"collision avec le sol")
	check(drop.strikes>0 and drop.strikes<=4,"tintement sur rebond")
	for id in ["metal_click","metal_latch","draw_knife_2","knife_slice"]:
		check(fx.clips.has(id) and fx.clips[id].get_length()>0.,id+" chargé")
	print("Kunai · ",checks," vérifications, ",drop.strikes," tintement(s), ",failures," échec(s)")
	quit(int(failures>0))
