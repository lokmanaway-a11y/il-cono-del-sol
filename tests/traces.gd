extends SceneTree
# La séquence utilise les commandes et la physique du jeu à 60 Hz.
const DT := 1./60.
var game
var failures := 0
var checks := 0
var side := OS.has_environment("ICS_SIDE")
var folder := OS.get_environment("ICS_CAPTURES")
func _initialize():run.call_deferred()

func check(ok:bool, label:String):
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ",label)

func show(label:String):
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.96)

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.voice=0
	game.cfg.skin=0
	game.cfg.third=true
	game.cfg.shadow=false
	game.cfg.shake=.68
	game.begin(true)
	game.ui.music.stop()
	game.set_process(false)
	game.set_physics_process(false)
	var arena=game.arena
	var traces=arena.traces
	var sim=game.sim
	var player=sim.players[1]
	player.reset_to(Vector3(1.3,.05,12.))
	player.spawn_guard=0.
	game.aim=Vector2(0.,-.23)
	var land=false
	var cam:Camera3D
	if side:
		cam=Camera3D.new()
		arena.add_child(cam)
		cam.fov=42.
		cam.make_current()
		game.ui.hide()
	for i in 216:
		await physics_frame
		var cmd={"move":Vector2.UP if i<166 else Vector2.ZERO,"run":true,"dash":i==28,"crouch":i==44,"jump":i in [90,113]}
		sim.step(DT,{1:cmd})
		var state=sim.snapshot()
		game.receive(state,sim.private_state(1))
		arena.render(state,DT)
		if side:
			cam.position=pivot(player)+Vector3(-3.23,.71,2.38)
			cam.look_at(pivot(player),Vector3.UP)
			traces.draw_marks(cam.position)
		if i in [24,34,52,65,98,118,124,180]:
			print(i," · ",player.position," · ",player.velocity," · traits ",traces.strokes.size()," · éclats ",traces.chips.size()," · focale ",snappedf(arena.camera.fov,.1))
			await show("course-%03d"%i)
		if i==24:check(traces.strokes.size()>=2,"Sprint")
		if i==28:check(traces.pulse>4. and traces.chips.size()>=12,"Impulsion de ruée")
		if i==52:check(traces.chips.size()>4 and player.slide>0.,"Glissade")
		if i==90:check(traces.pulse>1. and player.velocity.y>4.,"Décollage")
		if i==113:check(traces.pulse>3. and player.air_jump_used,"Double saut")
		if i>114 and not land and player.is_on_floor():
			land=true
			check(traces.pulse<0. and traces.chips.size()>=6,"Réception")
			await show("reception")
		check(arena.crosshair==Vector2(720,405) and game.aim==Vector2(0.,-.23),"Réticule et angles d’entrée conservés")
	check(land,"Le joueur rejoint le sol")
	check(traces.strokes.is_empty() and traces.chips.is_empty(),"Disparition complète")
	game.cfg.shake=0.
	# Deuxième départ sur le flanc est de l'immeuble de la rue commerçante.
	player.reset_to(Vector3(-6.08,.05,20.5))
	player.spawn_guard=0.
	for i in 53:
		await physics_frame
		sim.step(DT,{1:{"move":Vector2.UP,"run":true,"jump":i in [8,43],"climb":i>=8 and i<41}})
		var state=sim.snapshot()
		game.receive(state,sim.private_state(1))
		arena.render(state,DT)
		if side:
			cam.position=pivot(player)+Vector3(3.35,.61,1.08)
			cam.look_at(pivot(player),Vector3.UP)
			traces.draw_marks(cam.position)
		if i in [31,43]:
			print(i," · mur ",player.wall_mode," · ",player.position," · ",player.velocity," · traits ",traces.strokes.size()," · éclats ",traces.chips.size())
		if i==31:
			check(player.wall_mode==1 and traces.chips.size()>0 and traces.strokes.size()>0,"Appuis au mur")
			await show("mur")
		if i==43:
			check(player.velocity.x>5. and traces.pulse>4. and traces.chips.size()>=16,"Rebond")
			check(is_zero_approx(arena.camera.rotation.z) and absf(arena.camera.fov-62.)<.08,"Caméra stable si effets coupés")
		if i==48:await show("rebond")
	traces.advance(1.)
	player.reset_to(Vector3(0.,.04,13.))
	sim.step(DT,{1:{"move":Vector2.UP,"dash":true}})
	arena.render(sim.snapshot(),DT)
	check(traces.strokes.is_empty(),"Pas de traînée après téléportation")
	game.leave()
	# Sous --fixed-fps, le pilote audio travaille en temps réel.
	for j in 8:
		await process_frame
		OS.delay_msec(24)
	print("Appuis · ",checks," vérifications · ",failures," échecs")
	quit(1 if failures>0 else 0)


func pivot(player):
	return player.position+Vector3(0,.84,.05)
