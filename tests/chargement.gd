extends SceneTree
# Tour du chargeur public et deux manches sans passer par le raccourci de test.
func _initialize():run.call_deferred()

func run():
	var start=Time.get_ticks_msec()
	change_scene_to_file("res://ui/amorce.tscn")
	for i in 2000:
		await process_frame
		if current_scene and current_scene.scene_file_path.ends_with("main.tscn") and not current_scene.opening and current_scene.preparation.fraction()>=1.:break
		if Time.get_ticks_msec()-start>45000:break
	var g=current_scene
	if not g or g.get("screen")!="title" or g.opening:
		printerr("L’écran titre est inaccessible")
		quit(1)
		return
	print("Titre et scène prêts en ",Time.get_ticks_msec()-start," ms")
	g.ui.music.stop()
	g.cfg.merge({"voice":0,"music":false,"shadow":false},true)
	for i in 2:
		var a=g.preparation.next_arena
		if not a or a.spare_actors.size()!=5 or a.camera.current==false or a.staging==null:
			quit(2)
			return
		g.ui.title_click(0)
		g.cfg.skin=3-i
		g.ui.validate()
		for j in 6:await process_frame
		if a!=g.arena or a.staging or a.actors.size()!=4 or a.actors[1].skin!=3-i or a.boxes.size()!=20 or not a.camera.current:
			quit(3)
			return
		g.leave()
		for j in 10:await process_frame
		if is_instance_valid(a) or g.screen!="title":
			quit(4)
			return
	print("Chargement → sélection → Kasumi → retour × 2 OK")
	g.set_process(false)
	for i in 8:
		OS.delay_msec(15)
		await process_frame
	quit(0)
