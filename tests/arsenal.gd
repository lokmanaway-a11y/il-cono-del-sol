extends SceneTree
# Partie locale reproductible, entrées injectées au même endroit que la souris.
var game
var failures:=0
var checks:=0
var out:=OS.get_environment("ICS_CAPTURES")
var shots:=0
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
	if e.spell!=21:return
	if e.kind=="shot":shots+=1
	if e.kind=="hit" and e.target==-2:hits+=1

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(2)
	game.opening=false
	game.ui.music.stop()
	var old=game.cfg.duplicate()
	game.cfg.merge({"ptt":int(KEY_V),"bgm":.65,"sfx":.80,"dance_gain":.25,"voice":0,"third":true,"shadow":false,"skin":0,"shake":.68,"music":true},true)
	game.mix_levels()
	game.ui.options()
	await wait(2)
	var music:=AudioServer.get_bus_index("Musique")
	var fx:=AudioServer.get_bus_index("Effets")
	var dance:=AudioServer.get_bus_index("Danses")
	check(absf(AudioServer.get_bus_volume_db(dance)+12.041)<.02,"danses atténuées de 12 dB")
	for k in ["bgm","sfx","dance_gain"]:
		var prior=game.cfg[k]
		for i in 20:game.ui.adjust(k,-1)
		check(AudioServer.is_bus_mute(music)==(k=="bgm") and AudioServer.is_bus_mute(dance)==(k=="dance_gain") and AudioServer.is_bus_mute(fx)==(k=="sfx"),"niveau indépendant "+k)
		game.cfg[k]=prior
		game.mix_levels()
	game.ui.adjust("ptt",0)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE,false)
	check(game.cfg.ptt==KEY_V and game.screen=="settings","annulation de la capture")
	game.ui.adjust("ptt",0)
	mouse(MOUSE_BUTTON_XBUTTON1,true)
	check(game.ptt_held() and game.ptt_name()=="Souris 4","bouton latéral")
	mouse(MOUSE_BUTTON_XBUTTON1,false)
	check(not game.ptt_held(),"relâchement du bouton")
	game.ui.adjust("ptt",0)
	key(KEY_G)
	check(game.ptt_held() and game.cfg.ptt==KEY_G,"touche G enfoncée")
	key(KEY_G,false)
	check(not game.ptt_held(),"touche G relâchée")
	var file=ConfigFile.new()
	check(file.load("user://apercu_parkour.cfg")==OK and file.get_value("profil","ptt")==KEY_G and file.get_value("profil","dance_gain")==.25,"sauvegarde")
	await wait(3)
	await capture("Reglages")
	game.back()
	game.ui.title_click(0)
	game.kit=[0,5,21,16,15]
	game.ui.choose(21)
	game.ui.entrance.elapsed=2.
	game.ui.entrance.age=3.
	game.ui.index=16
	await wait(6)
	await capture("Tusk-selection")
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
		shots=0
		hits=0
		player.reset_to(origin)
		player.cd.fill(0.)
		victim.reset_to(origin+Vector3.FORWARD*9.)
		victim.yaw=PI
		game.aim=Vector2(0,-.04)
		mouse(MOUSE_BUTTON_RIGHT,true)
		for j in 17:
			await process_frame
			var dir:Vector3=game.arena.camera.position.direction_to(victim.center())
			game.aim=Vector2(atan2(-dir.x,-dir.z),asin(dir.y))
		player.spawn_guard=0.
		victim.spawn_guard=0.
		key(KEY_3)
		key(KEY_3,false)
		await wait(26)
		check(player.tusk==5,"cinq tirs")
		await capture("Tusk-epaule" if third else "Tusk-main")
		for n in 5:
			mouse(MOUSE_BUTTON_LEFT,true)
			await wait(3)
			mouse(MOUSE_BUTTON_LEFT,false)
			if n==0:await capture("Tusk-tir" if third else "Tusk-tir-main")
			await wait(12)
		await wait(26)
		check(hits==5 and shots==5,"cinq contacts "+str(third)+" · "+str(hits)+"/"+str(shots))
		check(player.tusk==0 and victim.hp==45.,"55 dégâts et main libérée · "+str(victim.hp))
		check(game.arena.fx.shots.is_empty(),"aucune pointe orpheline")
		mouse(MOUSE_BUTTON_RIGHT,false)
	game.leave()
	game.cfg=old
	game.mix_levels()
	game.save()
	game.ui.sound.stop()
	game.set_process(false)
	for i in 10:
		await process_frame
		OS.delay_msec(15)
	print("Arsenal · ",checks," vérifications · ",failures," échecs")
	quit(int(failures>0))
