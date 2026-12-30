extends SceneTree
# Partie solo contrôlée. Les 6 lancers passent par le simulateur du jeu.
const S=preload("res://sim/spells.gd")
var game
var impacts:=[]
var failures:=0
var out:=OS.get_environment("ICS_CAPTURES")
var aim_at:Vector3
var elevated:Vector3
var ink_seen:=false
var stars:=0

func _initialize():run.call_deferred()

func verify(ok:bool,msg:String):
	if not ok:
		printerr("ÉCHEC ",msg)
		failures+=1

func signal_choc(id:int,_point:Vector3):
	impacts.append(id)
	print("Choc ",id," · ",snapped(game.sim.clock,.01)," s")

func observed(e:Dictionary):
	if e.spell==20 and e.kind=="cast":
		aim_at=e.a
		elevated=e.b
		stars+=1
	if e.kind=="miss":print("Raté ",e.spell," ",e.msg)

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.opening=false
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"shake":.68,"ink":true},true)
	game.kit=[16,19,17,5,20]
	game.begin(true)
	game.sim.bots_active=false
	game.sim.fx.connect(observed)
	game.arena.ink.struck.connect(signal_choc)
	game.toast=""
	var origin:=Vector3(1.40,.035,12.)
	var player=game.sim.players[1]
	var victim=game.sim.players[-2]
	var ids=[20,15,12,13,14,18]
	if OS.get_environment("ICS_ASTRE_ONLY")=="1":ids=[20]
	for spell in ids:
		var dist:=3.6 if spell==18 else 9.5
		player.reset_to(origin)
		game.sim.players[-1].position=Vector3(-8.,1.,-11.)
		game.sim.players[-3].position=Vector3(10.,1.,-11.)
		victim.reset_to(origin+Vector3.FORWARD*dist)
		victim.yaw=PI
		game.aim=Vector2(0,-.045)
		for n in 12:await process_frame
		victim.spawn_guard=0.
		player.spawn_guard=0.
		player.ult=100.
		player.pitch=atan2(victim.center().y-player.eye().y,dist)
		player.yaw=0.
		ink_seen=false
		game.sim.combat.cast(player,spell,false)
		var frames:=0
		var clock:float=game.sim.clock
		while game.sim.clock-clock<({20:3.58,15:1.04,12:1.3,13:1.91,14:3.95,18:2.16}[spell]):
			var elapsed:float=game.sim.clock-clock
			if spell==20:
				var p=aim_at.lerp(elevated,smoothstep(0.,1.4,elapsed))
				game.aim.y=atan2(p.y-1.42,dist)-.095
			if game.arena.ink.visible:ink_seen=true
			if not out.is_empty():
				if game.arena.ink.visible and frames==0:
					frames+=1
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg(out.path_join("choc-%d.jpg"%spell),.97)
			await process_frame
		if spell==18:
			verify(not ink_seen and not impacts.has(spell),"Rika sans flash ni bruitage de choc initial")
		else:
			verify(impacts.count(spell)==1,"un seul accent pour "+str(spell))
			verify(ink_seen,"image d’impact pour "+str(spell))
		if spell==20:verify(stars==1 and elevated.y-aim_at.y>7.5 and victim.hp<31.,"saisie et dégâts en ville")
	game.cfg.ink=false
	game.arena.ink.elapsed=5.
	game.arena.ink.strike(20,game.arena.camera.position+Vector3.FORWARD*5.)
	verify(not game.arena.ink.visible,"images désactivables")
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.set_process(false)
	for tick in 9:
		await process_frame
		OS.delay_msec(15)
	await process_frame
	print("Ultimes · ",ids.size()," techniques · ",failures," échecs")
	quit(int(failures>0))
