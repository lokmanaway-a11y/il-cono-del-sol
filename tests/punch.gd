extends SceneTree

const Actor = preload("res://art/actor.gd")
const STEP = 1. / 60.
var failures := 0

func _initialize():
	go.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("ÉCHEC ", label)

func settle(actor, state: Dictionary):
	for i in 20:
		actor.pose(state, STEP)

func glove(actor, side: int) -> Vector3:
	return actor.limbs[side + 2].transform * actor.elbows[side].transform * Vector3(0., -.284, -.029)

func check_actor(skin: int, state: Dictionary):
	var actor := Actor.new()
	root.add_child(actor)
	actor.build(skin)
	state.charge = 0.
	settle(actor, state)
	check(actor.punch_glow == null, "Poings au repos : %d" % skin)
	var idle_body: Basis = actor.body.basis
	state.charge = .26
	settle(actor, state)
	check(actor.punch_glow.visible and not actor.punch_glow.corona.visible, "Arc de début de charge : %d" % skin)
	var partial_scale: float = actor.punch_glow.arcs.scale.x
	state.charge = 1.
	settle(actor, state)
	var charged := glove(actor, 1)
	var head: Vector3 = actor.limbs[1].position
	check(charged.distance_to(head)>.255 and charged.distance_to(head)<.46 and absf(charged.x-head.x)>.153,
		"Poing chargé dégagé du visage : %d" % skin)
	check(glove(actor, 0).distance_to(head)>.255 and not actor.body.basis.is_equal_approx(idle_body), "Main libre dégagée et prise d’appui : %d" % skin)
	check(actor.punch_glow.position.is_equal_approx(charged) and actor.punch_glow.corona.visible, "Couronne attachée au poing : %d" % skin)
	check(actor.punch_glow.arcs.scale.x > partial_scale, "Intensification à pleine charge : %d" % skin)
	actor.release_punch(1, 1.)
	for i in 6:
		actor.pose(state, STEP)
	var contact_hand := glove(actor,1)
	check(contact_hand.z < charged.z-.53 and contact_hand.distance_to(actor.limbs[3].position)>.53 \
		and actor.punch_glow.position.is_equal_approx(contact_hand),"Allonge du direct au relâchement : %d" % skin)
	settle(actor, state)
	check(actor.windup == 0. and not actor.punch_glow.visible, "Ancienne charge ignorée après relâchement : %d" % skin)
	state.charge = 0.
	actor.pose(state, STEP)
	state.charge = 1.
	settle(actor, state)
	check(actor.punch_glow.position.is_equal_approx(glove(actor, 0)), "Charge du poing opposé : %d" % skin)
	var latest: Array = actor.history.back()
	state.rewind = .75
	actor.pose(state, STEP)
	check(actor.body.transform.is_equal_approx(latest[1]) and not actor.punch_glow.visible, "Retour conserve les articulations et éteint les arcs : %d" % skin)
	state.rewind = 0.
	actor.queue_free()

func go():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.cfg.voice = 0
	game.cfg.third = false
	game.begin(true)
	game.set_process(false)
	game.set_physics_process(false)
	var snapshot: Dictionary = game.sim.snapshot()
	var p: Dictionary = snapshot.players[1]
	p.grounded = true
	for skin in Actor.JACKETS.size():
		check_actor(skin, p.duplicate())
	snapshot.players[2] = p.duplicate()
	snapshot.players[2].pos += Vector3.RIGHT * 3.
	p.charge = 1.
	snapshot.players[2].charge = 1.
	for i in 20:
		game.arena.render(snapshot, STEP)
	var arena = game.arena
	var remote = arena.actors[2]
	check(arena.hand_glows[1].visible and not arena.hand_glows[0].visible, "Charge du poing droit en vue subjective")
	check(remote.punch_glow.position.is_equal_approx(glove(remote, 1)), "Charge du poing droit à distance")
	var event := {"kind":"punch", "id":2, "target":0, "spell":-1, "value":1., "a":Vector3.ZERO, "b":Vector3.FORWARD, "msg":""}
	arena.effect(event)
	event.kind = "cast"
	event.spell = 3
	arena.effect(event)
	snapshot.players[2].charge = 0.
	for i in 20:
		arena.render(snapshot, STEP)
	snapshot.players[2].charge = 1.
	for i in 20:
		arena.render(snapshot, STEP)
	check(remote.punch_glow.position.is_equal_approx(glove(remote, 0)), "Le sort ne décale pas l’alternance du joueur distant")
	event.kind = "punch"
	event.spell = -1
	event.id = 1
	arena.effect(event)
	p.charge = 0.
	for i in 20:
		arena.render(snapshot, STEP)
	p.charge = 1.
	for i in 20:
		arena.render(snapshot, STEP)
	check(arena.hand_glows[0].visible and not arena.hand_glows[1].visible, "Charge du poing gauche en vue subjective")
	game.cfg.third = true
	arena.render(snapshot, STEP)
	check(not arena.hand_glows[0].visible and arena.actors[1].punch_glow.visible, "La caméra à l’épaule reprend la charge de l’avatar")
	p.pin = .5
	arena.render(snapshot, STEP)
	check(not arena.actors[1].punch_glow.visible, "Gravité interrompt la charge")
	p.pin=0.
	event.id=1
	event.kind="punch"
	arena.anticipate_punch(.76)
	var active=arena.actors[1].punch_fist
	for i in 6:arena.render(snapshot, STEP)
	var progress=arena.actors[1].punch_time
	check(progress>0. and progress<.2,"Le bras part dès le relâchement local")
	arena.effect(event)
	check(arena.actors[1].punch_fist==active and arena.actors[1].punch_time==progress,"La confirmation ne rejoue pas l'animation")
	check(arena.punches_in_flight.is_empty(),"Confirmation consommée")
	print("4 tenues et mannequin, charge en vue subjective et à distance / ", failures, " échec(s)")
	quit(1 if failures else 0)
