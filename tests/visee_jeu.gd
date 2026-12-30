extends SceneTree
# Positionne le viseur sur la silhouette rendue et passe par les contrôles
# de la partie, y compris les déplacements de la capsule pendant le tir.
var game
var hit:bool
var why:String
var checks:=0
var failures:=0
func _initialize():run.call_deferred()

func observed(e):
	if e.spell!=0 or e.id!=1:return
	if e.target==-2 and e.kind=="cast":hit=true
	why=e.kind+" / "+e.msg
func button(pressed:bool):
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_RIGHT
	ev.pressed=pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.opening=false
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"shake":.68},true)
	game.kit=[0,21,5,16,20]
	game.begin(true)
	game.sim.bots_active=false
	game.sim.fx.connect(observed)
	var origin:=Vector3(1.40,.035,12.)
	var player=game.sim.players[1]
	var victim=game.sim.players[-2]
	game.sim.players[-1].position=Vector3(-8.,1.,-11.)
	game.sim.players[-3].position=Vector3(10.,1.,-11.)
	for i in 12:await process_frame
	for third in [true,false]:
		game.cfg.third=third
		for ads in [true,false]:
			button(ads)
			for offset in [Vector3(0,1.1,3.8),Vector3(0,1.2,9.5),Vector3(0,1.,15.4),Vector3(.32,1.1,6.),Vector3(.4,1.1,10.),Vector3(-.31,1.1,9.),Vector3(.0,1.7,11.),Vector3(.20,.80,9.),Vector3(-.41,1.2,8.),Vector3(-.45,1.14,4.7),Vector3(-.42,1.2,14.4)]:
				player.reset_to(origin)
				player.cd.fill(0.)
				victim.reset_to(origin+Vector3.FORWARD*offset.z)
				game.arena.kick=0.
				game.aim=Vector2.ZERO
				game.arena.boom=6.
				for n in 14:
					await process_frame
					var cam=game.arena.camera
					var point:Vector3=victim.position+Vector3(offset.x,offset.y,0)
					var dir:Vector3=cam.position.direction_to(point)
					game.aim=Vector2(atan2(-dir.x,-dir.z),asin(dir.y))
				await process_frame
				victim.spawn_guard=0.
				player.spawn_guard=0.
				hit=false
				why=""
				if offset.x==.2:
					Input.action_press("ui_down")
					var ev:=InputEventKey.new()
					ev.keycode=KEY_C
					ev.pressed=true
					Input.parse_input_event(ev)
					Input.flush_buffered_events()
				game.cast=0
				for n in 3:await process_frame
				Input.action_release("ui_down")
				var release:=InputEventKey.new()
				release.keycode=KEY_C
				Input.parse_input_event(release)
				Input.flush_buffered_events()
				checks+=1
				if not hit:
					failures+=1
					print("RATÉ épaule=",third," visée=",ads," ",offset," ",why)
	button(false)
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.set_process(false)
	for i in 12:
		await process_frame
		OS.delay_msec(15)
	print("Visée · ",checks-failures,"/",checks)
	quit(int(failures>0))
