extends SceneTree
# Deux directs ralentis à 50 % pour contrôler le suivi du poing. La scène
# utilise l'avatar, les effets de combat et la caméra réels de Kasumi.
var folder:=OS.get_environment("ICS_CAPTURES")
var errors:=0
func _initialize():run.call_deferred()

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"shake":.68},true)
	game.begin(true)
	game.ui.hide()
	game.ui.music.stop()
	game.set_process(false)
	game.set_physics_process(false)
	root.scaling_3d_scale=1.
	var arena=game.arena
	var sim=game.sim
	var player=sim.players[1]
	player.reset_to(Vector3(1.,.04,9.))
	player.spawn_guard=0.
	sim.bots_active=false
	await physics_frame
	for i in 12:sim.step(1./60.,{1:{}})
	var state=sim.snapshot()
	game.receive(state,sim.private_state(1))
	var camera=arena.camera
	var p=state.players[1]
	for i in 16:arena.render(state,1./60.)
	var actor=arena.actors[1]
	for side in [1,0]:
		arena.punch_arms[1]=side
		for i in 50:
			var charge:=smoothstep(.10,.39,float(i)/50.) if i<22 else 0.
			p.charge=charge
			if i==22:arena.wind_punch(1,1.)
			arena.render(state,1./60.)
			if DisplayServer.get_name()!="headless":
				camera.fov=39.
				var center:Vector3=actor.global_position+Vector3(0,1.04,-.20)
				camera.position=center+Vector3(3.20 if side else -2.54,.22,.62 if side else -1.48)
				camera.look_at(center)
			arena.traces.draw_marks(camera.position)
			var line=arena.streaks.get(1)
			if line:line.follow(actor,camera)
			if i==25:
				if not line or not line.visible:errors+=1
				else:
					var fist=actor.elbows[side].to_global(Vector3(0.,-.284,-.029))
					if (line.global_transform*Vector3(.5,0,0)).distance_to(fist)>.15:errors+=1
			if i>34 and line and line.visible:errors+=1
			if not folder.is_empty() and DisplayServer.get_name()!="headless" and i in [3,20,25]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(folder.path_join("Poing%d-%d.jpg"%[side,i]),.97)
			else:await process_frame
	game.leave()
	game.ui.sound.stop()
	game.ui.music.stop()
	for i in 10:
		await process_frame
		OS.delay_msec(15)
	print("Direct · déplacement des deux traits et extinction · ",errors," échecs")
	quit(1 if errors else 0)
