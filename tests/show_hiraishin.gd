extends SceneTree
# Tournage du jeu à pas fixe, de la sélection au saut sur un kunaï en vol.
var game
var hits=[]
var folder=OS.get_environment("ICS_CAPTURES")
func _initialize():run.call_deferred()
func key(code):
	var k=InputEventKey.new()
	k.pressed=true
	k.physical_keycode=code
	k.keycode=code
	game._input(k)
func picture(name):
	if not folder:return
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	if name.ends_with("png"):img.save_png(folder.path_join(name))
	else:img.save_jpg(folder.path_join(name),.96)
func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice=0
	game.cfg.third=true
	game.cfg.shadow=false
	game.cfg.skin=3
	game.cfg.pact=0
	game.kit=[0,3,2,5,15]
	game.ui.title_click(0)
	game.ui.change_skin(1)
	game.ui.choose(16)
	game.ui.index=5
	for i in 12:await process_frame
	if game.cfg.skin!=5 or game.kit!=[16,3,2,5,15]:
		printerr("Erreur de sélection")
		quit(1)
		return
	await picture("Polly.png")
	if OS.has_environment("ICS_FILM"):
		for i in 66:await process_frame
	game.ui.validate()
	game.sim.fx.connect(func(e):
		if e.spell==16 and e.id==1:hits.append(e.kind))
	game.aim=Vector2(-.31,.18)
	for i in 10:await physics_frame
	var start=game.sim.players[1].position
	if OS.has_environment("ICS_TRAVELLING"):
		var cam=Camera3D.new()
		game.arena.add_child(cam)
		cam.position=start+Vector3(-4.3,1.56,2.)
		cam.look_at(start+Vector3(1.,1.43,-3.))
		cam.fov=52.
		cam.make_current()
		game.ui.hide()
	for frame in 115:
		if frame==22:key(KEY_X)
		if frame==47:key(KEY_1)
		if frame>52:game.aim.y=move_toward(game.aim.y,-.35,.025)
		await process_frame
		if frame==35:await picture("Lancer.png")
		if frame==52:await picture("Saut.png")
		if not OS.has_environment("ICS_FILM"):await picture("tp%03d.jpg"%frame)
	var dist=game.sim.players[1].position.distance_to(start)
	print("Polly / Hiraishin ",hits," déplacement ",snappedf(dist,.01)," m / vie ",game.sim.players[1].hp)
	var ok=hits==["shot","cast"] and dist>6. and not game.personal.marked
	game.leave()
	await create_timer(.4).timeout
	quit(0 if ok else 1)
