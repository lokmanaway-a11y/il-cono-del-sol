extends SceneTree
# Cette séquence pilote la scène du jeu en mode clavier et capture le rendu Godot.
var game
var out=OS.get_environment("CONO_RECORD")
var fr=0
var rec=false
var gripped=false
var landed=false
var rewound=false
var peak=0.
func _initialize():go.call_deferred()
func key(code,pressed):
	var k=InputEventKey.new()
	k.physical_keycode=code
	k.keycode=code
	k.pressed=pressed
	Input.parse_input_event(k)
	Input.flush_buffered_events()
func capture():
	if !rec:return
	root.get_texture().get_image().save_jpg(out.path_join("%04d.jpg"%fr),.96)
	fr+=1
func events(e):
	print("Combat ",fr," ",e.kind," ",e.spell," ",e.target," ",e.value," ",e.msg)
	if e.kind=="impact" and e.spell==5 and e.msg=="Plaqué au sol":gripped=true
func go():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.kit=[0,6,4,5,13]
	game.cfg.voice=0
	game.cfg.azerty=true
	game.cfg.shadow=true
	game.begin(true)
	game.toast=""
	game.sim.fx.connect(events)
	if out!="":RenderingServer.frame_post_draw.connect(capture)
	for i in 12:await physics_frame
	var p=game.sim.players[1]
	var dummy=game.sim.players[-1]
	rec=true
	for i in 199:
		await physics_frame
		if i==36:key(KEY_2,true)
		if i==38:key(KEY_2,false)
		game.aim.y=lerpf(-.039,.362,smoothstep(56.,70.,float(i)))-.383*smoothstep(87.,105.,float(i))
		if i==69:key(KEY_4,true)
		if i==71:key(KEY_4,false)
		if i in [68,83,86,89,92,95,98,105]:print(i,"  ",dummy.center()," ",dummy.velocity)
		if i==131:key(KEY_1,true)
		if i==133:key(KEY_1,false)
		if i in [145,146,164,165]:
			var e=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=i in [145,164]
			game._input(e)
	print("Départ G ",fr)
	game.practice_run()
	game.toast=""
	var sprung=false
	var jumped=false
	for i in 300:
		await physics_frame
		if i==36:
			key(KEY_Z,true)
			key(KEY_SHIFT,true)
		if i==44:key(KEY_SPACE,true)
		if p.position.z<1.6 and !sprung:
			sprung=true
			key(KEY_SPACE,false)
		if p.position.z<-.21 and !jumped:
			jumped=true
			key(KEY_SPACE,true)
		if i>116:game.aim.y=.08-.28*smoothstep(116.,178.,float(i))
		if i==205:
			key(KEY_Z,false)
			key(KEY_SPACE,false)
			key(KEY_SHIFT,false)
		if i==215:
			landed=p.position.y>4. and p.position.z< -7.
			key(KEY_3,true)
		if i==217:key(KEY_3,false)
		if i>=257:game.aim.y=-.20+.28*smoothstep(257.,292.,float(i))
		peak=maxf(p.position.y,peak)
		if i%12==0:print("F ",fr," tick ",i," ",p.position," / ",snappedf(p.mantle,.01)," ",snappedf(p.rewind,.01))
	rec=false
	rewound=landed and p.position.y<.3 and p.position.z>6.
	print("SUITE ",gripped," ",landed," ",rewound," hauteur ",peak," frames ",fr)
	game.leave()
	for i in 8:
		await process_frame
		OS.delay_msec(20)
	quit(0 if gripped and landed and rewound else 1)
