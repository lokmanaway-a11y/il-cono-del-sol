extends Node
# Point d'entrée de contrôle pour une copie exportée du projet.
# La source virtuelle externe passe par l'entrée audio de Windows.
var spells=[]
var game
var failures:=0
func _ready():
	run.call_deferred()

func verify(test:bool,what:String):
	print("OK " if test else "ÉCHEC ",what)
	if not test:failures+=1

func run():
	print("Pilote ",AudioServer.get_driver_name())
	game=load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.cfg.voice=2
	game.cfg.chat=false
	game.kit=[0,1,4,5,13]
	game.ui.title_click(0)
	await get_tree().create_timer(1.).timeout
	game.begin(true)
	game.sim.fx.connect(func(event):
		if event.kind=="cast":spells.append(event.spell))
	var end=Time.get_ticks_msec()+12000
	while game.voice._worker_port==0 and Time.get_ticks_msec()<end:await get_tree().process_frame
	verify(game.voice._worker_port>0 and (game.voice._direct!=null or game.voice._microphone!=null),"Micro et moteur prêts")
	await get_tree().create_timer(.8).timeout
	for id in [2,13]:
		print("AUDIO-",id," direct=",game.voice._direct!=null)
		end=Time.get_ticks_msec()+10000
		while id not in spells and Time.get_ticks_msec()<end:await get_tree().process_frame
		await get_tree().create_timer(.52).timeout
		print("Texte test ",game.voice.detail," · décodage ",game.voice.last_decode_ms," ms · ",game.voice.status)
		verify(spells.count(id)==1 and game.personal.cd[id]>.0,"Incantation "+str(id))
		if id==2:
			var dummy=game.sim.players[-1]
			verify(dummy.hp<100. and dummy.position.z<2., "Dégâts et recul z=%.2f pv=%.1f"%[dummy.position.z,dummy.hp])
	game.leave()
	await get_tree().create_timer(.45).timeout
	print("Fin WASAPI ",failures)
	get_tree().quit(int(failures!=0))
