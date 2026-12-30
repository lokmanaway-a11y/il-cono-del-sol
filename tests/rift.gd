extends SceneTree
# Un véritable lancer avec un rendu à l'épaule, de côté ou sans écran.
const Wire=preload("res://net/wire.gd")
const Rift=preload("res://art/rift.gd")
var game
var hits=[]
var failures=0
var folder=OS.get_environment("ICS_CAPTURES")
func _initialize():run.call_deferred()
func check(ok,label):
	if not ok:
		failures+=1
		printerr("ÉCHEC ",label)
func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice=0
	game.cfg.third=true
	game.cfg.shadow=false
	game.kit=[0,3,2,5,15]
	game.begin(true)
	game.sim.fx.connect(func(e):
		if e.kind=="cast" and e.spell==0:hits.append(e))
	var target=game.sim.players[-1]
	target.position.z=-1.5
	for i in 12:await physics_frame
	for i in 4:
		var delta=target.center()-game.arena.camera.position
		game.aim=Vector2(atan2(-delta.x,-delta.z),atan2(delta.y,delta.slide(Vector3.UP).length()))
		await process_frame
	var initial=target.center()
	var side=OS.has_environment("ICS_SIDE")
	if side:
		var cam=Camera3D.new()
		game.arena.add_child(cam)
		cam.position=Vector3(-5.8,4.45,3.8)
		cam.look_at(Vector3(0,1.52,4.2))
		cam.fov=64.
		cam.make_current()
		game.ui.hide()
	var front
	var last_distance=0.
	var final_distance=0.
	var actual_distance=0.
	for frame in 64:
		if frame==8:game.cast=0
		await process_frame
		check(not game.arena.fold.visible,"Pas de balayage de la caméra")
		if hits and front==null and actual_distance==0.:
			var event=Wire.read_effect(Wire.effect(11,hits[0]),11)
			check(event.b.distance_to(initial)<.025,"Origine transmise")
			check(event.a.distance_to(target.center())<.025,"Arrivée transmise")
			actual_distance=event.a.distance_to(event.b)
			check(actual_distance>8.,"Segment complet")
			for node in game.arena.fx.get_children():
				if node is Rift:front=node
			check(front!=null,"Déchirure créée")
		if is_instance_valid(front):
			var point=front.sheets[0].position
			var traveled=point.distance_to(front.origin)
			check(traveled+.001>=last_distance,"Sens de l’attraction")
			check(point.distance_to(Geometry3D.get_closest_point_to_segment(point,front.origin,front.arrival))<.001,"Front sur le trajet physique")
			last_distance=traveled
			final_distance=point.distance_to(front.arrival)
		if folder:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(folder.path_join(("side" if side else "jeu")+"%03d.jpg"%frame),.97)
	check(hits.size()==1 and actual_distance>0. and final_distance<.005,"Arrivée à la position attirée")
	check(not is_instance_valid(front),"Suppression du front")
	print("Effacement ",snappedf(actual_distance,.01)," m / écart final ",final_distance," / échecs ",failures)
	game.leave()
	await create_timer(.3).timeout
	quit(1 if failures>0 else 0)
