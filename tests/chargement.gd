extends SceneTree
# Tour du chargeur public et deux manches sans passer par le raccourci de test.
func _initialize():run.call_deferred()

func run():
	var start=Time.get_ticks_msec()
	change_scene_to_file("res://ui/amorce.tscn")
	var previous:=0.
	var at_end:=false
	var visible_bar:=false
	var passes:=0
	for i in 6000:
		await process_frame
		if current_scene and current_scene.get("opening_bar")!=null:
			var progress:float=current_scene.opening_bar
			if progress<previous or progress>1.:
				printerr("Régression de la progression ",previous," → ",progress)
				quit(5)
				return
			previous=progress
			if current_scene.get("opening"):
				visible_bar=true
				if progress==1.:
					at_end=true
					if current_scene.preparation.fraction()<1.:
						quit(6)
						return
				if current_scene.preparation.step==7:passes+=1
		if current_scene and current_scene.scene_file_path.ends_with("main.tscn") and not current_scene.opening and current_scene.preparation.fraction()>=1.:break
		if Time.get_ticks_msec()-start>45000:break
	if visible_bar and (not at_end or passes<4):
		printerr("La préparation graphique doit être fractionnée et finir à 100 %")
		quit(7)
		return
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
