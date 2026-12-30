extends SceneTree
# Lance les contrôles du jeu, de la caméra et de la roue sur la vraie scène.
var game
var failures:=0
var checks:=0
var out:=OS.get_environment("ICS_CAPTURES")
func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		printerr("ÉCHEC ",label)
		failures+=1

func key(k,down=true):
	var e=InputEventKey.new()
	e.pressed=down
	e.keycode=k
	e.physical_keycode=k
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func mouse(delta:Vector2):
	var e=InputEventMouseMotion.new()
	e.relative=delta
	game._input(e)

func touch(pos:Vector2,down:bool):
	var e=InputEventScreenTouch.new()
	e.index=0
	e.position=pos
	e.pressed=down
	game._input(e)

func wait_frames(n:int):
	for i in n:await process_frame

func shot(name:String):
	if out.is_empty():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(name+".jpg"),.96)

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait_frames(3)
	game.opening=false
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"third":true,"music":true,"shadow":false,"skin":0},true)
	game.solo=true
	game.go("loadout")
	game.kit=[16,19,17,5,13]
	game.ui.choose(20)
	game.ui.entrance.elapsed=2.
	game.ui.entrance.age=3.
	game.ui.index=21
	await wait_frames(4)
	await shot("selection")
	check(game.kit.back()==20,"sélection de l’astre")
	key(KEY_H)
	key(KEY_H,false)
	check(not game.dances.wheel.opened,"pas d’emote dans les menus")
	game.begin(true)
	game.sim.bots_active=false
	await wait_frames(36)
	var d=game.dances
	var w=d.wheel
	check(d.can_start(),"joueur disponible")
	var aim=game.aim
	var pos=game.sim.players[1].position
	key(KEY_H)
	key(KEY_H,false)
	await wait_frames(3)
	check(d.local_active() and d.local.get(1,{}).get("id")==0,"appui bref Groove")
	key(KEY_H)
	mouse(Vector2(-127,-20))
	check(w.chosen==7 and d.local.get(1,{}).get("id")==0,"survol sans lancer")
	await wait_frames(2)
	await shot("roue")
	mouse(Vector2(127,20))
	key(KEY_H,false)
	check(d.local.get(1,{}).get("id")==0,"centre annule")
	key(KEY_H)
	mouse(Vector2(0,-110))
	key(KEY_ESCAPE)
	key(KEY_ESCAPE,false)
	key(KEY_H,false)
	check(game.screen=="game" and d.local.get(1,{}).get("id")==0,"Échap conserve la danse")
	for i in 9:
		key(KEY_H)
		mouse(Vector2.UP.rotated(i*TAU/9.)*120.)
		check(w.chosen==i,"secteur "+str(i))
		key(KEY_H,false)
		await wait_frames(3)
		check(d.local.get(1,{}).get("id")==i and game.arena.actors[1].dance.current==i,"danse "+str(i))
	check(game.sim.players[1].position.distance_to(pos)<.02 and game.aim==aim,"capsule et caméra conservées")
	key(KEY_H)
	key(KEY_H,false)
	check(not d.local_active(),"arrêt")
	key(KEY_H)
	key(KEY_H,false)
	check(d.local.get(1,{}).get("id")==8,"dernière danse")
	key(KEY_TAB)
	for i in 9:
		game.cfg.azerty=i%2==0
		key(KEY_1+i)
		check(game.cast==-1 and d.local.get(1,{}).get("id")==i,"raccourci "+str(i+1))
		key(KEY_1+i,false)
	key(KEY_TAB,false)
	if d.local_active():
		d.local[1].start-=16.*60./146.*3.
		await wait_frames(3)
		check(d.local_active(),"neuvième boucle")
	touch(w.button().get_center(),true)
	touch(w.button().get_center(),false)
	check(not d.local_active(),"stop tactile")
	touch(w.button().get_center(),true)
	touch(w.button().get_center(),false)
	var hit=w.size*.5+Vector2.UP.rotated(3*TAU/9.)*w.radius()*.66
	touch(hit,true)
	touch(hit,false)
	check(d.local.get(1,{}).get("id")==3,"roue tactile")
	if d.local_active():d.local[1].start-=22.
	await wait_frames(3)
	check(not d.local_active(),"fin automatique")
	# Tester le glissement puis la perte du contact dans les deux orientations.
	var original_size:Vector2=w.size
	for area in [Vector2(720,1280),Vector2(1280,720)]:
		w.size=area
		var button:Vector2=w.button().get_center()
		var edge:Vector2=area*.5+Vector2.RIGHT*w.radius()*.66
		check(Rect2(Vector2.ZERO,area).encloses(w.button()) and w.radius()*2.<minf(area.x,area.y),"cadrage "+str(area))
		var drag=InputEventScreenDrag.new()
		drag.index=0
		drag.position=edge
		touch(button,true)
		game._input(drag)
		check(w.opened and w.chosen==2,"survol au doigt")
		touch(edge,false)
		check(not w.opened and d.local.get(1,{}).get("id")==2,"validation par glissement")
		d.request(-1)
		for point in [area*.5,Vector2(3,3),edge]:
			touch(button,true)
			game._input(drag)
			var release=InputEventScreenTouch.new()
			release.index=0
			release.position=point
			release.canceled=point==edge
			game._input(release)
			check(not d.local_active() and not w.opened,"annulation tactile "+str(point))
	w.size=original_size
	d.request(3)
	d.check_commands({1:{"run":true,"move":Vector2.ZERO}})
	check(d.local_active(),"majuscule seule")
	d.check_commands({1:{"run":true,"move":Vector2.UP}})
	check(not d.local_active(),"interruption par sprint")
	d.request(1)
	key(KEY_1)
	check(game.cast==16,"touche de sort conservée")
	key(KEY_1,false)
	await wait_frames(4)
	check(not d.local_active(),"interruption par attaque")
	game.leave()
	game.ui.sound.stop()
	game.set_process(false)
	for i in 9:
		await process_frame
		OS.delay_msec(15)
	print("Roue · ",checks," vérifications · ",failures," échecs")
	quit(int(failures>0))
