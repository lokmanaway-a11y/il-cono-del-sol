extends SceneTree
# Partie locale reproductible, entrées injectées au même endroit que la souris.
var game
var failures:=0
var checks:=0
var out:=OS.get_environment("ICS_CAPTURES")
var hits:=0
func _initialize():run.call_deferred()

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("ÉCHEC ",what)

func wait(n:int):
	for i in n:await process_frame

func capture(name:String):
	if out.is_empty():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(name+".jpg"),.96)

func key(k,down=true):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func mouse(b,down):
	var e=InputEventMouseButton.new()
	e.button_index=b
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func event(e):
	if e.spell==game.S.RASENGAN and e.kind=="hit" and e.target==-2:hits+=1

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(2)
	game.opening=false
	game.ui.music.stop()
	var old=game.cfg.duplicate()
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"shake":.68},true)
	game.ui.title_click(0)
	game.kit=[0,5,21,22,15]
	game.ui.choose(22)
	game.ui.entrance.elapsed=2.
	game.ui.entrance.age=3.
	game.ui.index=17
	await wait(15)
	await capture("Rasengan-selection")
	game.begin(true)
	game.sim.fx.connect(event)
	game.sim.bots_active=false
	var player=game.sim.players[1]
	var victim=game.sim.players[-2]
	var origin:=Vector3(1.40,.035,12.)
	game.sim.players[-1].position=Vector3(-8.,1.,-11.)
	game.sim.players[-3].position=Vector3(10.,1.,-11.)
	for third in [true,false]:
		game.cfg.third=third
		hits=0
		player.reset_to(origin)
		player.cd.fill(0.)
		victim.reset_to(origin+Vector3.FORWARD*1.95)
		victim.yaw=PI
		game.aim=Vector2(0,-.10)
		for j in 17:
			await process_frame
			var dir:Vector3=game.arena.camera.position.direction_to(victim.center())
			game.aim=Vector2(atan2(-dir.x,-dir.z),asin(dir.y))
		player.spawn_guard=0.
		victim.spawn_guard=0.
		key(KEY_4)
		key(KEY_4,false)
		await wait(32)
		var actor=game.arena.actors[1]
		var side=game.arena.punch_arms.get(1,1)
		check(player.rasengan>0. and actor.rasengan_active(),"main ouverte")
		check(actor.rasengan_contact(null if third else game.arena.hands[side]).is_finite(),"sphère visible")
		check(game.arena.fx.spirals.has(1),"souffle actif")
		await capture("Rasengan-epaule" if third else "Rasengan-main")
		mouse(MOUSE_BUTTON_LEFT,true)
		await wait(2)
		await capture("Rasengan-direct" if third else "Rasengan-contact")
		await wait(4)
		check(hits==1 and player.rasengan==0. and victim.hp==52.,"48 PV dès le clic, touche maintenue")
		check(not game.arena.fx.spirals.has(1),"souffle interrompu")
		mouse(MOUSE_BUTTON_LEFT,false)
		await wait(28)
		check(victim.hp==52. and hits==1 and not actor.rasengan_active(),"aucun dégât à la relâche, état libéré")
	game.leave()
	game.cfg=old
	game.mix_levels()
	game.save()
	game.ui.sound.stop()
	game.set_process(false)
	for i in 10:
		await process_frame
		OS.delay_msec(15)
	print("Rasengan en jeu · ",checks," vérifications · ",failures," échecs")
	quit(int(failures>0))
