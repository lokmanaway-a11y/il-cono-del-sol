extends SceneTree
# Contrôle de la peau d'origine, indépendant des matériaux et du menu du jeu.
const Rig=preload("res://art/rig56.gd")
const Motion=preload("res://art/motion.gd")
const IK=preload("res://art/pose_ik.gd")
const Kunai=preload("res://art/kunai.gd")
var capture=OS.get_environment("ICS_CAPTURES")
var checks=0
var failures=0
var rigs=[]
var avatars=[]
var fixtures=[]
var knives=[]
var motion=Motion.new()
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
	root.get_texture().get_image().save_jpg(capture.path_join(label+".jpg"),.96)

func fixture(index:int):
	var holder=Node3D.new()
	root.add_child(holder)
	avatars.append(holder)
	holder.position.x=(index-1.5)*1.25
	holder.rotation.y=PI
	var pieces=[]
	for n in 12:
		var pivot=Node3D.new()
		if n<6:holder.add_child(pivot)
		else:
			var side=2*(n%2)-1
			pieces[n-4 if n<10 else n-2].add_child(pivot)
			pivot.position=Vector3(.014*side,-.266,0) if n<8 else Vector3(.009*side,-.393,0) if n<10 else Vector3(0,-.393,.012)
		pieces.append(pivot)
	fixtures.append(pieces)
	var rig=Rig.new()
	rig.setup(holder,index)
	check(rig.skeleton.get_bone_count()==56 and rig.surface.skin.get_bind_count()==56,"56 articulations et influences")
	check(rig.surface.get_node(rig.surface.skeleton)==rig.skeleton,"peau raccordée au squelette")
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	rig.surface.set_surface_override_material(rig.surface.mesh.get_surface_count()-1,mat)
	rigs.append(rig)
	var blade=Kunai.model(pieces[7])
	blade.position=Vector3(-.031,-.276,-.004)
	blade.basis=Basis.from_euler(Vector3(-1.95,-.58,-.19))
	blade.hide()
	knives.append(blade)

func transform_at(rig,index:int)->Transform3D:
	return rig.model.transform*rig.skeleton.get_bone_global_pose(index)

func check_feet(rig):
	# Mesurer le bas des semelles déformées par les influences du GLB.
	var mesh=rig.surface.mesh
	var arrays=mesh.surface_get_arrays(mesh.get_surface_count()-1)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var bones=arrays[Mesh.ARRAY_BONES]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]
	var ankle=[]
	for j in 56:
		ankle.append(transform_at(rig,j)*rig.surface.skin.get_bind_pose(j))
	var height=[10.,10.]
	for i in vertices.size():
		if vertices[i].y>.014:continue
		var point=Vector3.ZERO
		for j in 4:point+=ankle[bones[i*4+j]]*vertices[i]*weights[i*4+j]
		var side=int(vertices[i].x<0.)
		height[side]=minf(height[side],point.y)
	for y in height:check(absf(y)<.004,"semelle à moins de 4 mm du sol")

func pose(clip:String,phase:float,action:=""):
	for i in 4:
		var rig=rigs[i]
		var parts=fixtures[i]
		motion.sample(parts,clip,phase,0.,0.)
		knives[i].visible=action=="kunai"
		if action=="cast":
			var goal=parts[1].transform*Vector3(.064,-.09,-.18)
			IK.reach(parts[3],parts[7],Vector3(0,-.293,-.02),goal,Vector3(.92,-.9,-.35),1.)
		elif action=="punch":
			parts[3].basis=Basis(Vector3.RIGHT,1.52)
			parts[7].basis=Basis(Vector3.RIGHT,.09)
		rig.follow(parts,1. if action=="punch" else 0.,action=="kunai")
		var head=transform_at(rig,5)
		check(head.basis.y.dot(parts[1].basis.y)>.999 and head.basis.z.dot(-parts[1].basis.z)>.999,"orientation "+clip)
		check(head.origin.distance_to(transform_at(rig,4).origin)<.13,"cou "+clip)
		for j in 2:
			var arm=28 if not j else 7
			var shoulder=transform_at(rig,arm)
			var elbow=transform_at(rig,arm+2)
			var wrist=transform_at(rig,arm+4)
			var lower=parts[2+j].transform*parts[6+j].transform
			check(elbow.origin.distance_to(lower.origin)<.0002,"coude "+clip)
			check(wrist.origin.distance_to(lower*Vector3(0,-.23,-.008))<.0002,"poignet "+clip)
			check(shoulder.basis.y.dot(shoulder.origin.direction_to(elbow.origin))>.998,"visée du bras "+clip)
			check(absf(wrist.basis.determinant()-1.)<.001,"rotation rigide "+clip)
		if action=="kunai":
			var finger=transform_at(rig,14)
			check(finger.origin.distance_to(avatars[i].to_local(knives[i].global_position))<.09,"phalanges refermées")
		if action=="punch":
			var tip=transform_at(rig,17)
			var root_knuckle=transform_at(rig,15)
			check(tip.origin.distance_to(root_knuckle.origin)<.062,"poing fermé")

func run():
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-35,-16,0)
	root.add_child(camera)
	camera.position=Vector3(0,.92,6.)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.size=4.8
	for i in 4:fixture(i)
	pose("Idle_Loop",0.)
	await snap("idle")
	for rig in rigs:check_feet(rig)
	for avatar in avatars:avatar.rotation.y=-.21
	await snap("back")
	for avatar in avatars:avatar.rotation.y=PI+.64
	for action in ["cast","punch","kunai"]:
		pose("Idle_Loop",.22,action)
		await snap(action)
		if capture!="":
			avatars[0].rotation.y=PI+1.52
			camera.position=avatars[0].position+Vector3(0,1.27,6.)
			camera.size=2.2
			await snap("profil-"+action)
			avatars[0].rotation.y=PI+.64
			camera.position=Vector3(0,.92,6.)
			camera.size=4.8
	pose("Crouch_Idle_Loop",.24)
	for rig in rigs:check_feet(rig)
	await snap("crouch")
	for clip in ["Sprint_Loop","Jump_Loop","Roll","WallRun_R_Loop"]:
		pose(clip,.32)
		await snap(clip)
	for group in Motion.GROUPS:
		for clip in group[1]:
			for tick in 9:pose(clip,tick/9.)
	var echo=Node3D.new()
	root.add_child(echo)
	var shade=StandardMaterial3D.new()
	rigs[0].snapshot(echo,shade)
	var image=echo.find_children("*","MeshInstance3D",true,false)[0]
	check(image.material_override==shade and image.skin.get_bind_count()==56,"après-image")
	rigs[0].ragdoll(echo,fixtures[0])
	await process_frame
	check(echo.find_children("*","Skeleton3D",true,false).size()==2,"corps articulé")
	print("Raiden · 4 modèles × 56 os, ",checks," vérifications, ",failures," échec(s)")
	quit(int(failures>0))
