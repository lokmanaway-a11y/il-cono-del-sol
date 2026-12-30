extends SceneTree
# Tournage à pas fixe du portail, du poing et de la réaction. Deux combattants
# sur le simulateur local, sans dépendance au DNS ni à la latence réseau.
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
	game.cfg.merge({"voice":0,"music":false,"skin":0,"third":true,"shadow":false,"shake":.68},true)
	game.net.mine=1
	game.net.hosting=true
	game.net.phase="game"
	game.net.roster={1:{"nick":"Rei","skin":0,"ready":true},2:{"nick":"Kai","skin":2,"ready":true}}
	game.net.kits={1:game.kit,2:game.kit}
	game.begin(false)
	var me=game.sim.players[1]
	var rival=game.sim.players[2]
	me.position=Vector3(0,.1,9)
	rival.position=Vector3(0,.1,4)
	rival.yaw=PI
	await frames(46)
	var scene=game.arena
	check(scene.portals.size()==2 and me.is_on_floor(),"arrivées au sol")
	await snap("ouverture")
	await frames(40)
	await snap("surgit")
	await frames(37)
	await snap("debout")
	await frames(62)
	check(game.remaining<360. and scene.portals.is_empty() and scene.actors[1].visible,"sortie du portail")
	await snap("depart")
	await frames(36)
	me.position=Vector3(0,.01,5.02)
	rival.force_update_transform()
	me.force_update_transform()
	await frames(8)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.hide()
	for i in 103:
		if i==30:game.sim.combat.punch(me,.1)
		if i==68:game.sim.combat.punch(me,1.)
		var snapshot=game.sim.snapshot()
		snapshot.players[2].grounded=true
		snapshot.players[2].vel=Vector3.ZERO
		if i<30:snapshot.players[1].charge=i/300.
		scene.render(snapshot,1./60.)
		scene.camera.position=Vector3(2.66,1.12,5.01)
		scene.camera.look_at(Vector3(0,.98,4.51))
		scene.camera.fov=49.
		if i==34:
			check(scene.actors[2].melee.reaction!="" and rival.hp<100.,"réaction de la cible")
			await snap("poing")
		if i==49:
			await snap("reprise")
		if i==73:
			check(scene.actors[2].melee.reaction=="Hit_Head" and scene.actors[1].punch_fist==0,"alternance et réaction du visage")
			await snap("gauche")
		await process_frame
	game.dispose_match()
	game.net.hosting=false
	game.net.phase="idle"
	game.net.roster={}
	game.queue_free()
	# Les lecteurs audio libèrent leurs ressources sur l’horloge du mixeur.
	for i in 12:
		await process_frame
		OS.delay_msec(15)
	await frames(8)
	print("Portail, départ, croisé, direct, réactions · ",failures," échecs")
	quit(failures)
