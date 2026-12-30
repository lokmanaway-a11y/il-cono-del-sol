extends SceneTree
# Cette séquence déclenche le vrai sort au clavier. La caméra latérale
# est réservée au tournage, elle ne remplace jamais la visée du joueur.
var game
var impacts=[]
var folder=OS.get_environment("ICS_CAPTURES")
var graphics=DisplayServer.get_name()!="headless"
var side=not OS.has_environment("ICS_EPAULE")
var errors=0
func _initialize():run.call_deferred()
func check(pass_test,label):
	if !pass_test:
		errors+=1
		printerr("ÉCHEC ",label)

func snap(label):
	if !graphics or folder=="":return
	if OS.has_environment("ICS_PHOTOS"):RenderingServer.force_draw()
	else:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)

func run():
	if OS.has_environment("ICS_PHOTOS"):RenderingServer.render_loop_enabled=false
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":int(OS.get_environment("ICS_SKIN")),"shake":.68},true)
	game.kit=[0,3,2,5,15]
	game.ui.title_click(0)
	game.ui.choose(17)
	game.ui.index=14
	check(game.kit==[17,3,2,5,15],"sélection")
	for j in (41 if OS.has_environment("ICS_CARTE") else 3):await process_frame
	if OS.has_environment("ICS_CARTE"):await snap("carte")
	game.ui.validate()
	game.sim.fx.connect(func(e):
		if e.spell==17 and e.kind=="impact":impacts.append(e.value))
	var enemy=game.sim.players[-2]
	var caster=game.sim.players[1]
	var start=Vector3(0,.035,6.1)
	caster.reset_to(start)
	enemy.reset_to(start+Vector3.FORWARD*3.13)
	enemy.yaw=PI
	enemy.spawn_guard=0.
	game.sim.players[-1].position=Vector3(0,.1,18)
	game.toast=""
	for i in 12:
		await process_frame
		var d=start+Vector3(0,1.27,-3.13)-game.arena.camera.position
		game.aim=Vector2(atan2(-d.x,-d.z),atan2(d.y,d.slide(Vector3.UP).length()))
	var cam
	if side:
		cam=Camera3D.new()
		game.arena.add_child(cam)
		cam.fov=42.
		cam.position=start+Vector3(3.84,1.28,-.38)
		cam.look_at(start+Vector3(0,1.13,-1.62))
		cam.make_current()
		game.ui.hide()
	for i in 141:
		if i==17:
			var key=InputEventKey.new()
			key.pressed=true
			key.physical_keycode=KEY_1
			key.keycode=KEY_1
			game._input(key)
		if side:
			var turn=.34-float(i)*.0046
			var dolly=smoothstep(86.,120.,float(i))
			cam.position=start+Vector3(cos(turn)*(3.92+dolly*1.4),1.21+.18*sin(i*.04),-1.6+sin(turn)*3.78-dolly*1.64)
			cam.look_at(start+Vector3(0,1.11,-1.58-2.*dolly))
		await process_frame
		if i in [13,26,34,41,52,66,79,91,96,103,114,139]:await snap("b%03d"%i)
		if i==59:
			check(enemy.barrage_locked,"prise")
			check(game.arena.barrages.has(1),"présence du double")
			if game.arena.barrages.has(1):
				var echo=game.arena.barrages[1]
				check(echo.cri_lance and echo.cri.playing and !echo.cri.stream.loop,"cri unique pendant la rafale")
				check(echo.cri.position.distance_to(echo.actor.position)<2.1 and absf(echo.cri.stream.get_length()-1.34)<.03,"position et durée du cri")
				check(echo.actor.scale.is_equal_approx(Vector3.ONE*1.4) and game.arena.actors[1].scale.is_equal_approx(Vector3.ONE),"double +40 %, lanceur inchangé")
				check(echo.actor.skin==game.cfg.skin and echo.actor.visible,"identité du double")
				check(echo.actor.rig.surface.mesh==game.arena.actors[1].rig.surface.mesh,"même maillage")
				check(echo.materials[0].get_shader_parameter("opacity")<1.,"transparence")
	check(impacts.size()==13 and enemy.hp==52.,"frappes et PV")
	check(!enemy.barrage_locked and enemy.position.z<start.z-4.,"libération et projection")
	check(game.arena.barrages.is_empty(),"fin")
	check(game.damage_numbers.size()==1 and game.damage_numbers[0][0]=="48","total dans le HUD")
	print("CAPTURE Barrage · ",game.cfg.skin," · ",impacts.size()," impacts, ",enemy.hp," PV, ",errors," échecs")
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.set_process(false)
	for i in 9:
		await process_frame
		OS.delay_msec(15)
	quit(errors)
