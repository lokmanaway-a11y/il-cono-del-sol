extends SceneTree
# Mise en scène locale de la zone. La réplication à quatre se teste avec equipes.sh.
var game
var net
var failures:=0
var out=OS.get_environment("ICS_CAPTURES")
func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:
		failures+=1
		printerr("ÉCHEC ",label)

func snap(label):
	if DisplayServer.get_name()=="headless" or not out:return
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(out.path_join(label+".jpg"),.97)

func run():
	RenderingServer.render_loop_enabled=false
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"music":false,"skin":0,"nick":"Corbeau","third":true,"shadow":false,"shake":.68},true)
	game.kit=[16,0,2,5,18]
	game.solo=false
	game.go("loadout")
	game.ui.entrance.close()
	game.selection=18
	game.ui.index=19
	for i in 23:await process_frame
	snap("carte")
	net=game.net
	net.phase="lobby"
	net.mine=1
	net.hosting=true
	net.team_mode=true
	net.one_life=true
	for i in 8:
		net.roster[i+1]={"nick":["Corbeau","Akira","Kumo","Souffle","Sacha","Yuri","Hana","Raiden"][i],"skin":i%4,"ready":i!=4}
		net.kits[i+1]=game.kit.duplicate()
		net.teams[i+1]=1+(i%2)
	game.go("lobby")
	game.ui.index=-1
	game.ui.entrance.close()
	for i in 9:await process_frame
	snap("salon")
	net.phase="game"
	net.match_seed=2
	game.begin(false)
	game.ui.entrance.close()
	await physics_frame
	var sim=game.sim
	var zone=game.survival
	check(zone.radius(105.)>=36.8 and zone.radius(50.)<20. and zone.radius(5.)<1.,"fermeture du cercle")
	check(zone.center==Vector2.ZERO,"centre reproductible")
	for i in 8:
		var actor=sim.players[i+1]
		sim.place(actor,Vector3((i%3-1)*2.,.04,-6.+i),Vector3.ZERO)
		actor.spawn_guard=0.
	sim.place(sim.players[1],Vector3(0,.1,4.2),Vector3.ZERO)
	sim.place(sim.players[4],Vector3(-19.,8.,1.),Vector3.ZERO)
	game.remaining=35.
	for i in 5:await process_frame
	check(sim.players[4].hp<100. and sim.players[1].hp==100.,"dégâts extérieurs jusque sur les toits")
	check(game.arena.eclipse.visible,"frontière visible")
	snap("zone")
	game.remaining=14.
	for i in 7:await process_frame
	snap("dehors")
	game.remaining=35.
	sim.kill(sim.players[1],2,5,"Gravité")
	for i in 7:await process_frame
	check(zone.watching in [3,5,7],"spectateur du bon camp")
	var old=zone.watching
	zone.follow(game,game.state.players,true)
	check(zone.watching!=old and zone.watching in [3,5,7],"changement de point de vue")
	snap("spectateur")
	for id in [2,4,6,8]:sim.kill(sim.players[id],3,1,"Paralysie")
	for i in 4:await process_frame
	check(net.round_over and net.round_wins=={1:1},"victoire des survivants")
	snap("manche")
	zone.pause=0.
	for i in 7:await process_frame
	check(net.round_no==2 and sim.players[1].hp==100. and not net.round_over and zone.center!=Vector2.ZERO,"nouvelle manche")
	check(not zone.outcome(net),"une victoire insuffisante")
	net.round_wins={1:2,2:1}
	check(zone.outcome(net),"deux victoires")
	game.finish()
	game.ui.entrance.close()
	for i in 5:await process_frame
	snap("scores")
	net.team_mode=false
	net.teams.clear()
	net.round_no=4
	net.round_wins={1:2,2:1,3:1}
	check(not zone.outcome(net),"trois victoires requises en mêlée")
	net.round_no=5
	check(zone.outcome(net),"cinq manches maximum")
	net.round_wins[1]=3
	for i in 3:await process_frame
	snap("libre")
	game.leave()
	game.set_process(false)
	game.ui.music.stop()
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	print("Éclipse · ",failures," échecs")
	quit(int(failures>0))
