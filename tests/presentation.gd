extends SceneTree
# Banc visuel local. Le salon est une liste de démonstration, le test
# de connexion des deux jeux se trouve dans match.gd.
var game
var out=OS.get_environment("ICS_CAPTURES")
var film=OS.has_environment("ICS_FILM")
var failures=0
func _initialize():run.call_deferred()
func check(ok,label):
	if !ok:
		failures+=1
		printerr("ÉCHEC ",label)
func snap(label):
	if out=="" or DisplayServer.get_name()=="headless":return
	if !film:RenderingServer.force_draw()
	else:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(label+".jpg"),.96)
# Le décompte dure trois secondes à toutes les fréquences de rendu.
# Les jalons du tournage sont exprimés en pas à 60 Hz.
func frames(n):
	for i in n:await physics_frame
	await process_frame
func run():
	if !film:RenderingServer.render_loop_enabled=false
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"music":false,"skin":0,"nick":"Corbeau","third":true,"shadow":false,"shake":.68},true)
	game.kit=[16,17,5,2,15]
	game.go("loadout")
	game.ui.entrance.close()
	game.ui.avatar_age=0.
	check(game.Session.SKINS==[0,1,2,3],"quatre tenues")
	for i in 4:
		if i:game.ui.change_skin(1)
		await frames(13)
		var a=game.ui.doll
		match i:
			0:check(a.position.z<-1.,"approche de Rei")
			1:check(a.motion.current=="Crouch_Idle_Loop","garde de Sora")
			2:check(absf(a.rotation.y)<.45,"dos de Kai")
			3:check(a.position.y>.1,"saut de Mika")
		await snap("entree%d"%i)
		await frames(77)
		check(a.motion.current=="Idle_Loop" and a.position.is_zero_approx(),"retour au repos")
		await snap("pose%d"%i)
	game.solo=false
	game.ui.validate()
	game.net.mine=12
	game.net.phase="lobby"
	game.net.roster={1:{"nick":"Kuma","skin":3,"ready":true},23:{"nick":"Soleil","skin":3,"ready":true},12:{"nick":"Corbeau","skin":3,"ready":false},9:{"nick":"Koï","skin":3,"ready":false}}
	game.go("lobby")
	game.ui.index=-1
	await frames(5)
	var seen={}
	for id in game.net.roster:seen[game.lobby_dye(id,3)]=true
	check(seen.size()==4 and game.ui.doll.dye==2,"4 variantes")
	await snap("salon")
	await frames(16)
	game.net.roster[12].ready=true
	await frames(12)
	await snap("pret")
	game.net.phase="idle"
	game.net.roster={}
	game.queue_free()
	# Les lecteurs audio libèrent leurs ressources sur l’horloge du mixeur.
	for i in 12:
		await process_frame
		OS.delay_msec(15)
	await frames(4)
	print("Entrées, poses, salon à 4 · ",failures," échecs")
	quit(failures)
