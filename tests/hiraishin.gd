extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const Prop := preload("res://sim/prop.gd")
const STEP := 1.0 / 60.0

var sim := Sim.new()
var owner: Fighter
var enemy: Fighter
var events: Array[Dictionary] = []
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(sim)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 120))
	sim.fx.connect(func(event: Dictionary) -> void: events.append(event))
	await _inventory_and_permission()
	await _in_flight()
	await _obstacles()
	await _tight_space()
	await _replacement_and_cleanup()
	print("Hiraishin · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _inventory_and_permission() -> void:
	await _setup()
	var state := sim.private_state(1)
	var public := sim.snapshot()
	_check(state.kunai == 1 and not state.marked and state.cd[Spells.HIRAISHIN] > 5.8
		and state.cd.size() == Spells.THROW_KUNAI and sim.private_state(2).kunai == 0,
		"L’équipement commence avec un kunaï et une recharge de six secondes")
	_check(not public.players[1].has("kunai") and not public.players[1].has("marked") and events.is_empty(),
		"L’équipement et les ancres ne figurent pas dans l’état public")
	await _order(Spells.THROW_KUNAI, enemy)
	await _order(Spells.HIRAISHIN, enemy)
	_check(events.is_empty() and not sim.private_state(2).marked, "L’hôte écarte les actions sans Hiraishin équipé")
	owner.update_timers(5.5)
	_check(sim.private_state(1).kunai == 1, "Le stock attend la fin de la recharge")
	owner.update_timers(0.5)
	_check(sim.private_state(1).kunai == 2, "Six secondes ajoutent un kunaï au stock")
	owner.update_timers(13.0)
	_check(sim.private_state(1).kunai == 3 and sim.private_state(1).cd[Spells.HIRAISHIN] == 0.0,
		"Le stock s’arrête à trois et le compte à rebours se met en pause")

func _in_flight() -> void:
	await _setup()
	await _order(Spells.THROW_KUNAI)
	var launch := _effect("shot", "Kunai")
	_check(sim.private_state(1).marked and sim.private_state(1).kunai == 0
		and launch.target == 0 and launch.value == 30.0 and absf(launch.a.distance_to(launch.b) - 48.0) < 0.01,
		"Le lancer coûte une charge et crée immédiatement un projectile à 30 m/s")
	await _frames(8)
	await _order(Spells.HIRAISHIN)
	var teleport := _effect("cast", "Hiraishin")
	_check(not teleport.is_empty() and teleport.target == 0 and teleport.a.z == 0.0
		and absf(teleport.b.z + 4.5) < 0.01 and is_equal_approx(teleport.b.y, launch.a.y)
		and is_equal_approx(teleport.b.distance_to(owner.center()), 0.0),
		"La téléportation suit le kunaï en vol à vitesse constante et sans gravité")
	_check(not sim.private_state(1).marked and sim.private_state(1).kunai == 0
		and sim.private_state(1).cd[Spells.HIRAISHIN] > 5.0 and owner.hp == 100.0 and enemy.hp == 100.0,
		"L’arrivée consomme l’ancre, indépendamment du stock et de la recharge")
	await _frames(14)
	_check(_effect("impact", "Planté").is_empty() and _effect("impact", "Chute").is_empty(),
		"Le kunaï utilisé ne poursuit pas son vol après la téléportation")

func _obstacles() -> void:
	var wall := _box(Vector3(0, 3.0, -8.0), Vector3(5, 6, 0.4))
	await _setup(Vector3(0, 0.03, -14))
	await _order(Spells.THROW_KUNAI)
	await _frames(22)
	var planted := _effect("impact", "Planté")
	_check(not planted.is_empty() and planted.a.is_equal_approx(Vector3.FORWARD) and absf(planted.b.z + 7.8) < 0.01,
		"La façade arrête le kunaï avant le combattant qui se trouve derrière")
	await _order(Spells.HIRAISHIN)
	_check(_effect("cast", "Hiraishin").has("spell") and owner.position.z > -7.46
		and owner.position.z < -7.30 and sim.can_place(owner, owner.position, [], true),
		"La capsule arrive du côté libre de la façade")
	wall.free()
	await _setup(Vector3(0, 0.03, -6))
	await _order(Spells.THROW_KUNAI)
	await _frames(18)
	planted = _effect("impact", "Planté")
	_check(not planted.is_empty() and absf(planted.b.z + 5.66) < 0.06 and enemy.hp == 100.0
		and enemy.stun == 0.0 and enemy.velocity.is_zero_approx(),
		"Un combattant immobilise le kunaï sans subir de dégâts ni de contrôle")
	sim.place(enemy, Vector3(5, 0.03, -6), Vector3.ZERO)
	await _order(Spells.HIRAISHIN)
	_check(_effect("cast", "Hiraishin").has("spell") and absf(owner.position.x) < 0.05 and owner.position.z < -5.0,
		"L’ancre reste au point de contact après le déplacement du combattant")
	await _setup(Vector3(12, 0.03, 0), [{"kind": Prop.Kind.CAR, "at": Vector3(0, 0.71, -9)}])
	var car := sim.props[0]
	await _order(Spells.THROW_KUNAI, owner, -0.16)
	await _frames(20)
	planted = _effect("impact", "Planté")
	_check(not planted.is_empty() and absf(planted.b.z + 7.0) < 0.05 and car.linear_velocity.length() < 0.2,
		"La voiture arrête le kunaï sans recevoir d’impulsion")

func _tight_space() -> void:
	var left := _box(Vector3(-0.49, 3.0, -12.0), Vector3(0.45, 6, 8))
	var right := _box(Vector3(0.49, 3.0, -12.0), Vector3(0.45, 6, 8))
	var back := _box(Vector3(0, 3.0, -13.6), Vector3(1.0, 6, 0.4))
	await _setup()
	await _order(Spells.THROW_KUNAI)
	await _frames(32)
	await _order(Spells.HIRAISHIN)
	_check(_effect("deny", "Destination trop étroite").has("spell") and sim.private_state(1).marked
		and owner.position.z == 0.0,
		"Une destination trop étroite préserve l’ancre et laisse le lanceur en place")
	left.free()
	await _order(Spells.HIRAISHIN)
	_check(_effect("cast", "Hiraishin").has("spell") and owner.position.z < -12.5
		and sim.can_place(owner, owner.position, [], true),
		"Lorsque le passage s’ouvre, l’ancre permet une arrivée sûre")
	right.free()
	back.free()

func _replacement_and_cleanup() -> void:
	await _setup()
	owner.update_timers(12.0)
	await _order(Spells.THROW_KUNAI)
	await _frames(5)
	await _order(Spells.THROW_KUNAI, owner, 0.0, PI / 2.0)
	var dropped := _effect("impact", "Chute")
	_check(not dropped.is_empty() and dropped.a == dropped.b and absf(dropped.b.z + 3.0) < 0.05
		and sim.private_state(1).kunai == 1 and sim.private_state(1).marked,
		"La relance fait tomber la première ancre, même pendant la recharge")
	await _order(Spells.HIRAISHIN)
	var teleport := _effect("cast", "Hiraishin")
	_check(not teleport.is_empty() and teleport.b.x < -0.45 and absf(teleport.b.z) < 0.02,
		"Seul le dernier kunaï lancé permet la téléportation")
	var wall := _box(Vector3(0, 2.0, -5.0), Vector3(5, 4, 0.4))
	await _setup()
	await _order(Spells.THROW_KUNAI)
	await _frames(14)
	var planted := _effect("impact", "Planté")
	wall.free()
	await _frames(1)
	dropped = _effect("impact", "Chute")
	_check(not planted.is_empty() and not dropped.is_empty() and dropped.b == planted.b and not sim.private_state(1).marked,
		"La destruction du support statique fait tomber le kunaï et efface l’ancre")
	await _setup()
	await _order(Spells.THROW_KUNAI)
	await _frames(98)
	_check(_effect("impact", "Chute").has("spell") and not sim.private_state(1).marked,
		"Un tir sans obstacle tombe à la portée maximale")
	await _setup()
	await _order(Spells.THROW_KUNAI)
	sim.kill(owner, enemy.id, -1, "Essai")
	_check(_effect("impact", "Chute").has("spell") and not sim.private_state(1).marked,
		"La mort fait tomber le kunaï actif")
	await _frames(150)
	_check(owner.hp == 100.0 and not sim.private_state(1).marked and sim.private_state(1).kunai == 0,
		"La réapparition ne restaure ni l’ancre ni les charges dépensées")
	await _setup()
	await _order(Spells.THROW_KUNAI)
	sim.remove_player(1)
	await _frames(4)
	_check(_effect("impact", "Chute").has("spell") and sim.combat.kunai_anchors.is_empty(),
		"La déconnexion retire l’ancre du serveur")

func _setup(target: Vector3 = Vector3(12, 0.03, 0), props: Array = []) -> void:
	sim.start({1: {}, 2: {}}, {1: [0, 2, 4, Spells.HIRAISHIN, 13]}, [Vector3(0, 0.03, 0), target], props, false)
	owner = sim.players[1]
	enemy = sim.players[2]
	events.clear()
	await _frames(4)

func _order(spell: int, caster: Fighter = null, pitch: float = 0.0, yaw: float = 0.0) -> void:
	if caster == null:
		caster = owner
	await physics_frame
	sim.step(STEP, {caster.id: {"cast": spell, "pitch": pitch, "yaw": yaw}})

func _frames(count: int) -> void:
	for tick in count:
		await physics_frame
		sim.step(STEP, {})

func _effect(kind: String, message: String) -> Dictionary:
	for event in events:
		if event.spell == Spells.HIRAISHIN and event.kind == kind and event.msg == message:
			return event
	return {}

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	root.add_child(body)
	return body

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : " + label)
