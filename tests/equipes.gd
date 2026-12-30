extends SceneTree
# Quatre instances du vrai jeu, durée raccourcie et dégâts provoqués par l'hôte.
# Les classements, /ready, manches, retours salon et instantanés passent par le réseau.
var game
var net
var host=false
var grouped=false
var single=false
var failed=0
var kit=[0,5,16,17,18]

func _initialize():run.call_deferred()

func check(ok,label):
	if not ok:
		failed+=1
		printerr("ÉCHEC ",label)

func wait_for(predicate,label):
	var end=Time.get_ticks_msec()+30000
	while not predicate.call():
		if Time.get_ticks_msec()>end:
			printerr("DÉLAI ",label," ",game.screen," ",game.toast," ",net.round_no," ",net.round_wins)
			quit(2)
			await process_frame
			return
		await process_frame

# Barrière du banc local. Une machine chargée peut mettre plus de 480 ms à
# afficher sa première image. Le test doit la voir avant d'injecter un K.-O.
# Aucun changement dans les règles ni dans la session réseau du jeu.
func observed(stage:String, n:int):
	var folder=OS.get_environment("ICS_OBSERVED")
	if folder.is_empty():return
	var marker=FileAccess.open(folder.path_join(stage+"-"+str(n)),FileAccess.WRITE)
	marker.close()
	if host:
		await wait_for(func():return range(4).all(func(j):return FileAccess.file_exists(folder.path_join(stage+"-"+str(j)))),stage)

func run():
	var n=int(OS.get_cmdline_user_args()[0])
	host=n==0
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.merge({"nick":["Rei","Sora","Kai","Mika"][n],"voice":0,"music":false,"skin":n,"pact":0,"shadow":false},true)
	game.ui.music.stop()
	game.kit=kit.duplicate()
	net=game.net
	game.ui.title_click(1 if host else 2)
	if host:check(net.host(game.cfg.nick,n,false,false),"hébergement")
	else:check(net.join_room("127.0.0.1",game.cfg.nick,n),"adhésion")
	await wait_for(func():return game.screen=="lobby" and net.roster.size()==4,"salon")
	for mode in ["tdm","survie","libre"]:
		grouped=mode!="libre"
		single=mode!="tdm"
		if host:
			net.set_team_mode(grouped)
			net.set_one_life(single)
		await wait_for(func():return net.team_mode==grouped and net.one_life==single,"règles")
		if grouped:check(net.teams.values().count(1)==2 and net.teams.values().count(2)==2,"deux contre deux")
		if not grouped:check(net.teams.is_empty(),"plus de camps")
		game.ui.toggle_ready()
		if host:
			await wait_for(func():return net.kits.size()==4,"prêts")
			check(net.launch(),"lancement")
		await wait_for(func():return game.playing and game.state.has("players") and game.state.players.size()==4,"réception des quatre combattants")
		check(net.round_wins.is_empty() and net.team_scores==[0,0],"nouvelle partie")
		if not host:check(net.kits.is_empty() and net.pacts.is_empty(),"secret")
		var ids=net.roster.keys()
		ids.sort()
		var champion=net.teams[1] if grouped else 1
		var goal=game.survival.goal(grouped) if single else 1
		for i in goal:
			await wait_for(func():return net.round_no==i+1 and not net.round_over and game.state.has("players") and game.state.players.size()==4 and game.state.players.values().all(func(p):return p.hp>0),"réinitialisation")
			await observed(mode+"-debut-"+str(i),n)
			if host:
				await create_timer(.48).timeout
				game.remaining=75. if single else 6.
				for p in game.sim.players.values():p.spawn_guard=0.
				if grouped:
					var friend=ids.filter(func(id):return id!=1 and net.teams[id]==champion)[0]
					check(not game.sim.damage(game.sim.players[friend],120.,1,1),"allié protégé")
				for id in ids:
					if id==1 or (grouped and net.teams[id]==champion):continue
					game.sim.damage(game.sim.players[id],120.,1,1,"Paralysie")
					break
				if single:
					await create_timer(.48).timeout
					for id in ids:
						if id!=1 and (not grouped or net.teams[id]!=champion):game.sim.damage(game.sim.players[id],120.,1,1,"Paralysie")
			if single:
				await wait_for(func():return net.round_over,"verdict de manche")
				check(net.round_winner==champion and net.round_wins.get(champion)==i+1,"manche gagnée")
				print(mode," manche ",net.round_no," · ",net.round_wins)
				await observed(mode+"-verdict-"+str(i),n)
				if host:
					await create_timer(.4).timeout
					game.survival.pause=.1
			else:
				await wait_for(func():return net.team_scores[champion-1]==1,"élimination")
				await wait_for(func():return game.state.players.values().any(func(p):return p.hp==100. and p.deaths==1),"réapparition")
				await observed(mode+"-retour-en-jeu",n)
				if host:game.remaining=.35
		await wait_for(func():return game.screen=="results","classement")
		check(game.scores.size()==4 and game.scores[1].kills==(goal*(2 if grouped else 3) if single else 1),"statistiques cumulées")
		if grouped:check(net.team_scores[champion-1]==game.scores[1].kills,"points d’équipe")
		print("FIN ",mode," · manches ",net.round_wins," · score ",net.team_scores," · éliminations ",game.scores[1].kills)
		await observed(mode+"-classement",n)
		if host:
			await create_timer(.6).timeout
			check(net.rematch(),"remise à zéro")
		await wait_for(func():return game.screen=="lobby","retour")
		check(not net.roster[net.mine].ready and net.round_wins.is_empty(),"salon vierge")
		if host:await create_timer(.38).timeout
	await create_timer(.5 if host else .2).timeout
	game.leave()
	await create_timer(.25).timeout
	print("INSTANCE ",n," · ",failed," échecs")
	quit(int(failed>0))
