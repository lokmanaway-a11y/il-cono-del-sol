extends SceneTree
# Capture vidéo de la version de travail. Les entrées sont pilotées pour le
# tournage. Les essais de reconnaissance sont dans repulsion et windows_audio.
var game
var out=OS.get_environment("CONO_RECORD")
var fr=0
var rec=false
var modes={}
func _initialize():go.call_deferred()
func key(code,pressed):
	var k=InputEventKey.new()
	k.physical_keycode=code
	k.keycode=code
	k.pressed=pressed
	Input.parse_input_event(k)
	Input.flush_buffered_events()
func capture():
	if !rec or out=="":return
	root.get_texture().get_image().save_jpg(out.path_join("%04d.jpg"%fr),.97)
	fr+=1
func go():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.kit=[0,2,4,5,13]
	game.cfg.voice=2
	game.cfg.third=true
	game.cfg.azerty=true
	game.cfg.shadow=true
	game.begin(true)
	game.voice.configure([],"Default",.65,false,false,false,.75)
	if out!="":RenderingServer.frame_post_draw.connect(capture)
	for i in 25:await physics_frame
	var me=game.sim.players[1]
	var store=game.arena.city.shutters
	rec=true
	for i in 713:
		await physics_frame
		if i==36:game.cast=13
		if i==211:
			game.aim=Vector2(0,-.045)
			me.reset_to(Vector3(13,.08,-3.96))
			me.spawn_guard=0.
			game.arena.boom=4.
		if i==243:game.fist_held=true
		if i==310:game.fist_held=false
		if i==348:key(KEY_Z,true)
		if i==406:key(KEY_Z,false)
		if i==418:
			me.reset_to(Vector3(6.08,.04,-14.5))
			me.spawn_guard=0.
			game.aim=Vector2(-PI/2,-.08)
			game.arena.boom=4.
		if i==444:
			key(KEY_D,true)
			key(KEY_SPACE,true)
		if i==493:key(KEY_SPACE,false)
		if i==496:key(KEY_SPACE,true)
		if i==503:
			key(KEY_SPACE,false)
			key(KEY_D,false)
		if i==548:
			me.reset_to(Vector3(-19.42,.04,5))
			me.spawn_guard=0.
			game.aim=Vector2(-PI/2,.145)
			game.arena.boom=4.
		if i==567:
			key(KEY_Z,true)
			key(KEY_SPACE,true)
		if i==642:
			key(KEY_Z,false)
			key(KEY_SPACE,false)
		if i>642:
			var u=smoothstep(642.,710.,float(i))
			game.aim=Vector2(lerpf(-PI/2,0.,u),lerpf(.145,.26,u))
		if i in [209,312,406,447,473,496,516,550,581,617,641,695]:print(i," ",me.position," ",store.masks," ",me.wall_mode)
		modes[me.wall_mode]=true
	rec=false
	print("CAPTURE ",fr," poses ",modes," murs ",store.masks," hauteur ",me.position.y)
	var valid=modes.has(1) and modes.has(2) and store.masks[0]!=0 and me.position.y>=3.
	game.leave()
	await process_frame
	quit(0 if valid else 1)
