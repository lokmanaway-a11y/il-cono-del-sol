extends SceneTree

const Actor = preload("res://art/actor.gd")
const STEP = 1./120.
const IDLE = {"vel":Vector3.ZERO,"grounded":true,"crouch":false,"pitch":0.,
	"stun":0.,"charge":0.,"anchor":0.,"reflect":0.,"shield":0.,"silence":0.}
const READY = {"hp":100.}
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ",label)

func make_actor(skin: int, side: int) -> Node3D:
	var actor := Actor.new()
	root.add_child(actor)
	actor.build(skin)
	actor.next_fist = side
	return actor

func tick(actor, state: Dictionary, frames: int) -> void:
	for frame in frames:
		actor.pose(state,STEP)

func fist(actor, side: int) -> Vector3:
	return actor.limbs[side+2].transform * actor.elbows[side].transform * actor.PunchPose.GLOVE

func foot(actor, side: int) -> Transform3D:
	return actor.limbs[side+4].transform * actor.knees[side].transform * actor.shoes[side].transform

func check_stance(skin: int, side: int) -> void:
	var actor := make_actor(skin,side)
	var state := IDLE.merged({"charge":1.},true)
	var lead := 1-side
	tick(actor,state,28)
	var ready := fist(actor,side)
	var sole := foot(actor,lead)
	var held_rear := foot(actor,side)
	var hip: Vector3 = (actor.limbs[4].position+actor.limbs[5].position)*.5
	var chest: Basis = actor.body.basis
	var crown: Vector3 = actor.limbs[1].position
	check(ready.distance_to(crown)>.255 and absf(ready.x-crown.x)>.153,"Poing chargé dégagé du visage")
	check(fist(actor,lead).distance_to(crown)>.255,"Main libre en retrait du visage")
	actor.release_punch(side,1.)
	state.charge = 0.
	tick(actor,state,9)
	var extension := fist(actor,side)
	var back := foot(actor,side)
	var head: Vector3 = actor.limbs[1].position
	var shoulder: Vector3 = actor.limbs[2+side].position
	check(extension.z < ready.z-.65 and extension.distance_to(shoulder)>.537 and absf(extension.y-head.y)<.14,"Direct tendu à hauteur du menton")
	check(fist(actor,lead).distance_to(head)>.23 and fist(actor,lead).distance_to(head)<.35,"Main libre relevée et dégagée pendant le direct")
	var pelvis: Vector3 = (actor.limbs[4].position+actor.limbs[5].position)*.5
	check(pelvis.z < hip.z-.135 and actor.body.basis.y.angle_to(Vector3.UP)>.32 and actor.body.basis.y.z<-.23,"Poids sur l’avant et buste incliné")
	check(actor.body.basis.z.x*(side*2-1)>.45 and chest.z.x*(side*2-1)<-.14,"Rotation des épaules dans le direct")
	check(absf(actor.knees[lead].rotation.x)>absf(actor.knees[side].rotation.x)+.20,"Genou avant fléchi, jambe arrière tendue")
	check(sole.origin.distance_to(foot(actor,lead).origin)<.008,"Pied avant en appui")
	check((back*Vector3(0.,-.115,.085)).y>.075 and absf((back*actor.PunchPose.SOLE_TIP).y)<.008,"Pivot arrière sur la pointe")
	check(back.basis.z.distance_to(held_rear.basis.z)>.41,"Talon arrière tourné")
	tick(actor,state,4)
	check(fist(actor,side).distance_to(extension)<.015,"Bref maintien en extension")
	tick(actor,state,7)
	check(fist(actor,side).distance_to(actor.limbs[1].position)<.49 and fist(actor,side).z>extension.z+.52,"Retour contrôlé du poing")
	tick(actor,state,13)
	check(actor.punch_time == 0. and fist(actor,side).y<1.10,"Retour à la locomotion")
	actor.free()

func check_run() -> void:
	var running := IDLE.merged({"vel":Vector3(1.,0.,-8.)},true)
	var actor := make_actor(0,1)
	var baseline := make_actor(0,1)
	tick(actor,running,30)
	tick(baseline,running,30)
	actor.release_punch(1,1.)
	for frame in 29:
		tick(actor,running,1)
		tick(baseline,running,1)
		for i in [4,5,8,9,10,11]:
			check(actor.pieces[i].transform.is_equal_approx(baseline.pieces[i].transform),"Appuis préservés en course")
	actor.free()
	baseline.free()

func check_breathing() -> void:
	var silhouettes: Array[Vector3] = []
	for skin in 4:
		var actor := make_actor(skin,1)
		var state := IDLE.merged(READY)
		tick(actor,state,42)
		var at_rest: Vector3 = actor.body.position
		var left := foot(actor,0).origin
		var right := foot(actor,1).origin
		var excursion := 0.
		for sample in 24:
			tick(actor,state,8)
			excursion = maxf(excursion,actor.body.position.distance_to(at_rest))
			check(foot(actor,0).origin.distance_to(left)<.009 and foot(actor,1).origin.distance_to(right)<.009,
				"Semelles immobiles pendant la respiration")
		var skull: Vector3 = actor.limbs[1].position
		check(excursion>.012 and excursion<.054,"Respiration et balancement légers")
		for i in 2:
			var hand := fist(actor,i)-skull
			check(hand.y<-.208 and hand.length()>.28,"Mains basses et à distance du visage au repos")
		var signature := Vector3((fist(actor,0)-fist(actor,1)).y,actor.body.basis.y.z, left.z-right.z)
		for previous in silhouettes:
			check(signature.distance_to(previous)>.085,"Silhouette propre à chaque personnage")
		silhouettes.append(signature)
		actor.pose(state,STEP,true)
		check(actor.combat_idle==0.,"La posture de repos cède la place au geste spécial")
		actor.free()

func lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("263244")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0d9eb")
	env.ambient_light_energy = .66
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38.,-62.,0.)
	light.light_energy = 1.43
	light.shadow_enabled = true
	root.add_child(light)

func tile(size: Vector3, at: Vector3) -> void:
	var floor := MeshInstance3D.new()
	floor.mesh = BoxMesh.new()
	floor.mesh.size = size
	floor.material_override = StandardMaterial3D.new()
	floor.material_override.albedo_color = Color("435065")
	root.add_child(floor)
	floor.position = at

func board() -> void:
	root.size = Vector2i(1460,900)
	lighting()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 8.90
	camera.position = Vector3(0.,2.15,10.5)
	camera.look_at(Vector3(0.,2.15,0.))
	camera.make_current()
	var actors := []
	var state := IDLE.merged(READY)
	for row in 2:
		for skin in 4:
			var actor := make_actor(skin,1)
			actor.position = Vector3((skin-1.5)*2.12,2.27 if row==0 else .0,.0)
			actor.rotation.y = PI if row==0 else PI*.5
			tile(Vector3(1.82,.040,1.3),actor.position+Vector3(0.,-.020,0.))
			tick(actor,state,78)
			actors.append(actor)
			var title := Label3D.new()
			title.text = actor.Rig56.NAMES[skin]+("  /  face" if row==0 else "  /  profil")
			title.font_size = 57
			title.pixel_size = .002
			title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			root.add_child(title)
			title.position = actor.position+Vector3(0.,1.92,.1)
	var output := OS.get_environment("ICS_CAPTURES")
	if not output.is_empty():
		await capture(output,"postures-repos.jpg")
		for actor in actors:
			tick(actor,state,96)
		await capture(output,"postures-respiration.jpg")
		state.charge = 1.
		for actor in actors:
			tick(actor,state,48)
			actor.punch_glow.hide()
		await capture(output,"postures-charge.jpg")
		quit(int(failures>0))
	else:
		while not actors.is_empty():
			await process_frame
			for actor in actors:
				actor.pose(state,actor.get_process_delta_time())

func capture(output: String, filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_jpg(output.path_join(filename),.95)!=OK:
		check(false,"Capture "+filename)

func preview() -> void:
	root.size = Vector2i(1350,620)
	lighting()
	tile(Vector3(20.,.04,20.),Vector3(0.,-.02,0.))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 7.65
	camera.position = Vector3(7.,1.98,.70)
	camera.look_at(Vector3(0.,.95,-.22))
	camera.make_current()
	for i in 3:
		var actor := make_actor(0,1)
		actor.position.z = (1-i)*2.29
		var state := IDLE.merged({"charge":1.},true)
		tick(actor,state,28)
		if i>0:
			actor.release_punch(1,1.)
			state.charge = 0.
			tick(actor,state,10 if i==1 else 20)
		var title := Label3D.new()
		title.text = ["GARDE","DIRECT","RETOUR EN GARDE"][i]
		title.font_size = 56
		title.pixel_size = .002
		title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		actor.add_child(title)
		title.position = Vector3(0.,1.94,-.15)
	var output := OS.get_environment("ICS_CAPTURES")
	if not output.is_empty():
		await capture(output,"direct-boxe.jpg")
		quit(int(failures>0))

func run() -> void:
	for skin in Actor.SKIN.size():
		for side in 2:
			check_stance(skin,side)
	check_run()
	check_breathing()
	print("Direct de boxe, garde et appuis : ",failures," échec(s)")
	if DisplayServer.get_name()=="headless":
		quit(int(failures>0))
	elif OS.get_environment("ICS_POSTURES")=="1":
		await board()
	else:
		await preview()
