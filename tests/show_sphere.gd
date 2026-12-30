extends SceneTree
# Prise à pas fixe pour voir l'aspiration de profil, dans la vraie arène.
func _initialize():run.call_deferred()

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice=0
	game.cfg.third=true
	game.cfg.shadow=false
	game.kit=[16,0,2,5,13]
	game.begin(true)
	game.sim.bots_active=false
	var dummy=game.sim.players[-1]
	dummy.position=Vector3(4.65,.05,0.)
	var cube=game.sim.props[0]
	cube.place_at(Vector3(-4.65,.44,0.),Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
	var cam=Camera3D.new()
	game.arena.add_child(cam)
	cam.position=Vector3(.1,4.35,8.35)
	cam.look_at(Vector3(0,.92,0.))
	cam.fov=49.
	cam.make_current()
	game.ui.hide()
	var centers=[]
	game.sim.fx.connect(func(event):
		if event.spell==13 and event.kind=="cast":centers.append(event.b))
	for i in 45:
		var delta=Vector3.ZERO-game.arena.camera.position
		game.aim=Vector2(atan2(-delta.x,-delta.z),atan2(delta.y,delta.slide(Vector3.UP).length()))
		await process_frame
	var key=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_F
	key.keycode=KEY_F
	game._input(key)
	for i in 145:
		await physics_frame
		if i%12==1 and centers.size():
			print("%4.2f s · centre %s · mannequin %.2f m · caisse %.2f m"%[i/60.,centers[0],dummy.center().distance_to(centers[0]),cube.position.distance_to(centers[0])])
	game.leave()
	await create_timer(.2).timeout
	quit(0 if centers.size()==1 else 1)
