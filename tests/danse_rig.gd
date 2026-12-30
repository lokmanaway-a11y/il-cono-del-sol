extends SceneTree
# ICS_CAPTURES peut désigner un dossier d'images de contrôle en mode graphique.
const Actor=preload("res://art/actor.gd")
const Dance=preload("res://art/danse.gd")
const Catalog=preload("res://art/emotes.gd")
const IDLE={"vel":Vector3.ZERO,"grounded":true,"crouch":false,"pitch":.4,
	"stun":0.,"charge":0.,"anchor":0.,"reflect":0.,"shield":0.,"silence":0.}
var failures:=0
var checks:=0
var capture:=OS.get_environment("ICS_CAPTURES")
var camera:=Camera3D.new()

func _initialize():
	run.call_deferred()

func check(ok:bool,message:String):
	checks+=1
	if not ok:
		if failures<10:printerr("ÉCHEC ",message)
		failures+=1

func snap(label:String):
	if capture=="" or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(capture.path_join(label+".jpg"),.96)

func run():
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("2d3145")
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
	var floor_mesh=MeshInstance3D.new()
	floor_mesh.mesh=BoxMesh.new()
	floor_mesh.scale=Vector3(10.,.02,6.)
	floor_mesh.position=Vector3(0.,-.01,0.)
	root.add_child(floor_mesh)
	root.add_child(camera)
	camera.position=Vector3(0,1.12,6)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.size=6.9
	var dancers:=[]
	for skin in 4:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(skin)
		actor.rotation.y=PI
		actor.position.x=(skin-1.5)*1.62
		dancers.append(actor)
	var count:=0
	for entry in Catalog.DANCES:
		var clip:Animation=Dance.LIB.get_animation(str(entry.id))
		check(clip!=null and clip.get_track_count()==20 and clip.resource_name==entry.name,"extrait complet")
		check(absf(clip.get_meta("duration")-entry.duration)<.000001,"durée exacte")
		check((clip.loop_mode==Animation.LOOP_LINEAR)==entry.loop,"boucle unique")
		var n:=clip.track_get_key_count(0)
		count+=n
		var ymin:=1.
		var ymax:=-1.
		var x_min:=1.
		var x_max:=-1.
		for frame in n:
			var elapsed:float=entry.duration*frame/(n-1.)
			for actor in dancers:
				var previous:Vector3=actor.position
				actor.set_dance(entry.id,entry.id+1,elapsed)
				actor.pose(IDLE,1./60.)
				check(actor.position==previous,"la capsule ne bouge pas")
				var hip:Vector3=actor.rig._bone[0].origin
				x_min=minf(x_min,hip.x)
				x_max=maxf(x_max,hip.x)
				var sole:=INF
				for bone in [50,54]:
					var ankle:Transform3D=actor.rig._bone[bone]
					var axis:=ankle.basis
					var toe:Basis=actor.rig.skeleton.get_bone_pose(bone+1).basis
					var tip:=Vector3(0.,-.044,.054)
					var toe_height:float=(axis*(toe*tip-tip)).y
					sole=minf(sole,ankle.origin.y-.115*axis.y.y-.052*absf(axis.x.y)+minf(.179*axis.z.y+toe_height,-.085*axis.z.y))
				ymin=minf(ymin,sole)
				ymax=maxf(ymax,sole)
				check(sole>=-.001 and sole<.35,"appui des pieds, %s %d = %.4f"%[entry.name,frame,sole])
				if frame%35==0:
					for k in 56:
						check(actor.rig.skeleton.get_bone_pose(k).is_finite(),"os valide")
				if frame==n/2:
					check(actor.rig._bone[11].origin.distance_to(actor.rig._bone[32].origin)>.025,"poignets distincts")
			if frame==n/3:await snap("danse-%d"%entry.slot)
		print(entry.name," · ",n," poses · semelles ",snappedf(ymin,.001)," à ",snappedf(ymax,.001)," m · amplitude du bassin ",snappedf(x_max-x_min,.001)," m")
	check(count==6106,"neuf clips complets")
	for actor in dancers:
		actor.set_dance(8,19,.45)
		actor.pose(IDLE,.225)
		var base:Transform3D=actor.limbs[1].transform
		actor.set_dance(8,19,.45+412.*Catalog.DANCES[8].duration)
		actor.pose(IDLE,.011)
		check(actor.limbs[1].transform.is_equal_approx(base),"phase conservée sur 412 tours")
		actor.set_dance(8,20,.02)
		actor.pose(IDLE,.01)
		check(actor.dance.previous==8 and actor.dance.old_time>1.,"redémarrage sans figer la transition")
		var walking=IDLE.duplicate()
		walking.vel=Vector3(0.,0.,-6.2)
		for j in 17:
			actor.set_dance(8,20,.03+j*.021)
			actor.pose(walking,.021)
		check(actor.limbs[4].transform.is_equal_approx(actor.motion.last[4]),"la marche commande les jambes")
		check(not actor.limbs[2].basis.is_equal_approx(actor.motion.last[2].basis),"le buste continue")
		actor.set_dance(-1,20,0.)
		actor.pose(IDLE,.1)
		check(actor.dance.active(),"fondu de sortie")
		actor.pose(IDLE,.13)
		check(not actor.dance.active(),"retour complet")
	print("Danses · ",count," poses × 4 tenues · ",checks," vérifications · ",failures," échecs")
	quit(int(failures>0))
