extends SceneTree

var game
var impacts=[]
var failures=0

func _initialize():run.call_deferred()

func check(ok,what):
	if not ok:
		printerr("ÉCHEC ",what)
		failures+=1

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.voice=0
	game.cfg.third=true
	game.cfg.shadow=false
	game.kit=[16,0,2,5,13]
	game.begin(true)
	game.sim.fx.connect(func(event):
		if event.spell==13:impacts.append(event))
	var dummy=game.sim.players[-1]
	dummy.position.z=-2.
	for i in 12:await physics_frame
	for i in 9:
		var delta=dummy.center()-game.arena.camera.position
		game.aim=Vector2(atan2(-delta.x,-delta.z),atan2(delta.y,delta.slide(Vector3.UP).length()))
		await process_frame
	var key=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_F
	key.keycode=KEY_F
	game._input(key)
	for i in 6:await physics_frame
	var cast=impacts.filter(func(e):return e.kind=="cast")
	check(cast.size()==1,"Un seul départ")
	var fx=game.arena.fx
	var heard=fx.get_children().filter(func(node):return node is AudioStreamPlayer3D and node.stream==preload("res://art/audio/sphere_infini.ogg"))
	check(heard.size()==1,"Un seul son du champ")
	if heard.size()==1 and cast.size()==1:
		var sound=heard[0]
		check(sound.position.is_equal_approx(cast[0].b),"Source au centre de la sphère")
		check(sound.pitch_scale==1. and not sound.stream.loop and absf(sound.stream.get_length()-1.728)<.01,"Durée, hauteur et boucle")
		print("Sphère · origine ",sound.position," / son ",sound.stream.get_length()," s")
	for i in 136:await physics_frame
	check(impacts.any(func(event):return event.kind=="hit" and event.target==-1 and is_equal_approx(event.value,36.)),"Expulsion du mannequin")
	check(heard.is_empty() or not is_instance_valid(heard[0]),"Retrait de la source sonore")
	print("Sphère · vie ",dummy.hp," / erreurs ",failures)
	game.leave()
	await create_timer(.25).timeout
	quit(1 if failures>0 else 0)
