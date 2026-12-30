extends SceneTree
# Un seul processus par mesure. --fixed-fps 60 pilote le jeu. Les durées
# ci-dessous suivent l’horloge murale, sans capture ni lecture des pixels.
func _initialize():run.call_deferred()

func run():
	var solo=not OS.has_environment("ICS_HOST")
	var graphics=DisplayServer.get_name()!="headless"
	seed(924)
	var t=Time.get_ticks_usec()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.merge({"voice":0,"music":false,"shadow":false,"third":true,"skin":0,"pact":0,"shake":.68},true)
	game.kit=[0,1,2,5,13]
	game.ui.music.stop()
	if solo:game.ui.title_click(0)
	else:
		game.net.hosting=true
		game.net.mine=1
		game.net.match_seed=120
		game.net.phase="lobby"
		for i in 4:
			game.net.roster[i+1]={"nick":"Test"+str(i),"skin":i,"ready":true}
			game.net.kits[i+1]=game.kit.duplicate()
		game.go("lobby")
	var setup=Time.get_ticks_usec()-t
	var prev=Time.get_ticks_usec()
	var menu=[]
	for f in 46:
		await process_frame
		var now=Time.get_ticks_usec()
		menu.append(now-prev)
		prev=now
	var menu_end=Time.get_ticks_usec()
	if solo:game.ui.validate()
	else:
		game.net.phase="game"
		game.begin(false)
	var sync=Time.get_ticks_usec()-menu_end
	var frames=[]
	var first=0
	var draws=[]
	for f in (18 if graphics else 215):
		await process_frame
		var now=Time.get_ticks_usec()
		frames.append(now-prev)
		prev=now
		if not first and game.playing and game.arena and game.arena.actors.size()==4:
			first=now-menu_end
		if graphics:draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	print("DEPART ",JSON.stringify({"host":not solo,"res":str(root.size),"gpu":RenderingServer.get_video_adapter_name() if graphics else "headless","setup":setup,"menu":menu,"sync":sync,"ready":first,"frames":frames,"calls":draws}))
	game.leave()
	game.set_process(false)
	game.ui.music.stop()
	game.ui.sound.stop()
	for i in 12:
		await process_frame
		OS.delay_msec(15)
	quit(0 if first and game.screen=="title" else 1)
