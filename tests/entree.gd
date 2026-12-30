extends SceneTree
# Tournage à pas fixe, sans établir de connexion au tunnel.
var game
var out=OS.get_environment("ICS_CAPTURES")
var film=OS.has_environment("ICS_FILM")
var failures=0
func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:
		failures+=1
		printerr("ÉCHEC ",label)

func snap(label):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	if out and DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_jpg(out.path_join(label+".jpg"),.97)

func frames(n):
	for i in n:await process_frame

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.voice=0
	game.cfg.shadow=false
	game.cfg.shake=.68
	game.cfg.third=true
	game.cfg.skin=0
	game.cfg.nick="Rei"
	game.cfg.pact=0
	game.kit=[16,0,2,5,13]
	game.ui.music.stop()
	await frames(50)
	await snap("titre")
	for idx in [1,2,0]:
		var dest=["loadout","create","join"][idx]
		game.ui.index=idx
		await frames(20 if film else 2)
		game.ui.play_click()
		game.ui.title_click(idx)
		check(game.screen==dest,"Le mode s’ouvre immédiatement")
		await frames(14)
		check(game.ui.entrance.visible or DisplayServer.get_name()=="headless","Animation "+dest)
		await snap(dest+"-entree")
		await frames(32)
		check(not game.ui.entrance.visible and not game.ui.entrance.portrait,"Fin "+dest)
		await snap(dest)
		if idx!=0:
			await frames(13 if film else 1)
			game.back()
			await frames(21 if film else 1)
	for skin in [0,1,2,3]:
		if skin!=0:
			game.ui.play_click()
			game.ui.change_skin(1)
		await frames(32 if film else 28)
		var a=game.ui.doll
		check(game.cfg.skin==skin and a.rig.skeleton.get_bone_count()==56,"Squelette %d"%skin)
		await snap("perso%d"%skin)
	game.ui.play_click()
	game.ui.validate()
	await frames(14)
	await snap("partie-entree")
	await frames(27)
	await snap("partie")
	check(game.playing and game.screen=="game" and not game.ui.entrance.visible,"Entrée en jeu")
	game.leave()
	await frames(3)
	game.cfg.shake=0.
	game.ui.title_click(2)
	check(not game.ui.entrance.portrait,"Mode réduit")
	game.back()
	await frames(3)
	check(not game.ui.entrance.visible,"Annulation")
	print("Lancement des modes, sélection et accès à Kasumi · ",failures," échecs")
	game.ui.sound.stop()
	game.ui.entrance.rush.stop()
	game.queue_free()
	await frames(5)
	quit(failures)
