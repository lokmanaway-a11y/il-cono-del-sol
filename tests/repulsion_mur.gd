extends SceneTree
# Vrai lancer dans la rue de Kasumi. Une caméra indépendante peut filmer le contact.
const Wire = preload("res://net/wire.gd")
var game
var hits := 0
var contacts := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ",label)

func observe(e: Dictionary) -> void:
	if e.spell != 2 or e.target != -2:
		return
	if e.kind == "hit" and e.msg == "Impact":
		hits += 1
	if e.kind == "impact" and e.msg == "Plaqué au mur":
		contacts += 1
		var fx := Wire.read_effect(Wire.effect(1,e),1)
		check(fx.msg == e.msg and fx.id == 1 and fx.target == -2 and is_equal_approx(fx.value,1.),"effet réseau")
		print("Contact ",e.b," · durée ",e.value," s")

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"pact":0,"shake":.68},true)
	game.kit=[2,3,1,5,15]
	game.begin(true)
	game.sim.bots_active=false
	game.sim.fx.connect(observe)
	var target=game.sim.players[-2]
	var caster=game.sim.players[1]
	var street:=Vector3(1.40,.035,14. if OS.has_environment("ICS_CAR") else 12.)
	caster.reset_to(street)
	target.reset_to(street+Vector3.LEFT*4.)
	target.yaw=-PI/2.
	target.spawn_guard=0.
	game.sim.players[-1].position=Vector3(0,.1,20)
	game.toast=""
	game.aim=Vector2(PI/2.,-.10)
	var film:=OS.has_environment("ICS_FILM")
	var cam:Camera3D
	if film:
		cam=Camera3D.new()
		game.arena.add_child(cam)
		cam.fov=49.
		cam.make_current()
		game.ui.hide()
	var locked:=Vector3.ZERO
	var pinned_steps:=0
	var hp:=0.
	for frame in 186:
		if frame==49:game.cast=2
		if film:
			var t:=smoothstep(42.,93.,float(frame))
			cam.position=street+Vector3(1.1,1.56,6.1).lerp(Vector3(-3.65,1.44,2.38),t)
			cam.look_at(street+Vector3(-3.5,1.09,0.).lerp(Vector3(-7.52,1.66-.72*smoothstep(121.,155.,float(frame)),0.),t))
		await physics_frame
		if target.pin > 0.:
			if not pinned_steps:
				locked=target.position
				hp=target.hp
				var state: Dictionary=game.sim.snapshot()
				state.time=game.remaining
				var packet:=Wire.snapshot(1,1,state)
				packet.append_array(Wire.personal(game.sim.private_state(1)))
				var remote:=Wire.read_snapshot(packet,1,0)
				check(not remote.is_empty() and remote.state.players[-2].pin_normal.is_equal_approx(Vector3.RIGHT),"normale du mur transmise")
				check(locked.y>.4,"cible suspendue")
			pinned_steps+=1
			check(target.pin_normal.is_equal_approx(Vector3.RIGHT) and target.position.distance_to(locked)<.002,"contact stable")
			check(is_equal_approx(target.hp,hp) and target.velocity.is_zero_approx(),"un seul dégât et aucune glissade")
	check(hits==1 and contacts==1 and pinned_steps in [60,61],"choc unique et maintien pendant une seconde")
	check(target.pin==0. and target.pin_normal==Vector3.ZERO and target.position.y<.2,"retombée après libération")
	print("Répulsion · ",pinned_steps," pas au mur · ",hits," impact · hauteur ",locked.y," · PV ",hp," · ",failures," échecs")
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.set_process(false)
	for tick in 8:
		await process_frame
		OS.delay_msec(15)
	quit(int(failures>0))
