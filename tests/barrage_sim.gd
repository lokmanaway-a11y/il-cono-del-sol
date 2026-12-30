extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const SPELL := Spells.BARRAGE
const DT := 1.0 / 60.0

var sim := Sim.new()
var source: Fighter
var victim: Fighter
var events: Array[Dictionary] = []
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(sim)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 120))
	sim.fx.connect(func(event: Dictionary) -> void:
		var sample := event.duplicate()
		sample.time = sim.clock
		events.append(sample))
	await _full_barrage()
	await _empty_and_wall()
	await _follow_and_release()
	await _aim_tolerance()
	await _interruptions()
	print("Barrage · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _full_barrage() -> void:
	await _setup()
	await _frames(1, {2: {"cast": Spells.THROW_KUNAI, "yaw": 1.4, "pitch": 0.3}})
	_check(sim.private_state(2).marked, "La cible possède une fuite par Hiraishin avant la rafale")
	await _cast()
	var started := _effect("cast")
	_check(not started.is_empty() and started.id == source.id and started.target == 0 and started.value == 0.0
		and absf(started.a.distance_to(started.b) - 3.8) < 0.001 and source.cd[SPELL] == 9.0,
		"Le lancement annonce la rafale de 3,8 m et démarre la recharge de neuf secondes")
	await _frames(11)
	_check(_effects("impact").is_empty() and victim.hp == 100.0 and not victim.barrage_locked,
		"Aucun direct ni contrôle avant le délai initial de 0,20 s")
	await _frames(1)
	var stop := victim.position
	_check(victim.hp == 97.0 and victim.barrage_locked and sim.snapshot().players[2].barrage_locked,
		"La première touche enlève trois PV et immobilise dès sa publication")
	for spell in [0, 3, 4, Spells.HIRAISHIN, Spells.THROW_KUNAI]:
		await _frames(1, {2: {"yaw": 0.72, "pitch": -0.21, "move": Vector2(1, 0), "dash": true,
			"jump": true, "crouch": true, "punch": true, "cast": spell}})
	_check(victim.position.is_equal_approx(stop) and victim.velocity.is_zero_approx() and not victim.crouch
		and not victim.charging and victim.dash_timer == 0.0 and victim.jump_buffer == 0.0
		and is_equal_approx(victim.yaw, 0.72) and is_equal_approx(victim.pitch, -0.21),
		"Pendant la prise, seuls les changements de visée passent")
	_check(sim.private_state(2).marked and sim.private_state(2).kunai == 0 and victim.cd[0] == 0.0
		and victim.cd[3] == 0.0 and victim.cd[4] == 0.0 and _denied_escapes() == 5,
		"Les sorts de fuite sont refusés sans dépenser leur recharge ni l’ancre")
	await _frames(60)
	_check(_effects("impact").size() == 12 and victim.hp == 64.0 and victim.barrage_locked,
		"Douze directs de trois PV précèdent la projection")
	await _frames(1)
	var impacts := _effects("impact")
	var strikes := _effects("hit")
	var on_schedule := impacts.size() == 13 and strikes.size() == 13
	for index in impacts.size():
		var impact := impacts[index]
		var scheduled := Spells.BARRAGE_LAST if index == 12 else Spells.BARRAGE_DELAY + index * Spells.BARRAGE_INTERVAL
		var actual: float = impact.time - started.time
		on_schedule = on_schedule and impact.value == float(index + 1) and impact.target == victim.id \
			and impact.id == source.id and impact.a.distance_to(impact.b) <= 3.8 \
			and actual + 0.00001 >= scheduled and actual < scheduled + DT + 0.00001
		if index < strikes.size():
			on_schedule = on_schedule and strikes[index].value == (12.0 if index == 12 else 3.0)
	_check(on_schedule, "Les impacts numérotés suivent le calendrier à un pas physique près")
	_check(victim.hp == 52.0 and not victim.barrage_locked and victim.stun == 0.0 and victim.velocity.z < -13.0
		and victim.velocity.y > 3.0 and _effects("miss").is_empty(),
		"Le treizième direct enlève douze PV, libère la cible et la projette")
	await _frames(1, {2: {"move": Vector2(1, 0), "dash": true, "yaw": 0.0}})
	_check(victim.dash_timer > 1.0 and victim.velocity.x > 16.0 and source.cd[SPELL] < 8.0,
		"La cible peut dasher à la réception de la dernière frappe, et la recharge décroît")
	await _cast()
	_check(_effects("cast").size() == 1 and _effect("deny").get("msg") == "Pouvoir en recharge",
		"Un nouveau barrage reste interdit pendant la recharge")

func _empty_and_wall() -> void:
	await _setup(Vector3(0, 0.03, -4.25))
	await _cast()
	await _frames(90)
	_check(_effects("cast").size() == 1 and _effects("impact").is_empty() and _effects("miss").is_empty()
		and victim.hp == 100.0 and not victim.barrage_locked and sim.combat.barrages.is_empty(),
		"La rafale part hors de portée, puis se termine sans faux impacts")
	var wall := _box(Vector3(0, 1.5, -1.35), Vector3(4, 3, 0.2))
	await _setup()
	await _cast()
	await _frames(84)
	_check(_effects("cast").size() == 1 and _effects("impact").is_empty() and victim.hp == 100.0,
		"Un mur intercepte tout le barrage malgré la courte distance")
	wall.free()
	await _setup()
	victim.spawn_guard = 2.0
	await _cast()
	await _frames(84)
	_check(_effects("impact").is_empty() and victim.hp == 100.0 and not victim.barrage_locked,
		"La protection d’apparition empêche simultanément les dégâts et l’immobilisation")

func _follow_and_release() -> void:
	await _setup(Vector3(2.6, 0.03, -2.45))
	await _cast()
	await _frames(20, {1: {"move": Vector2(1, 0), "run": true}})
	_check(_effects("impact").is_empty(), "La cible de côté ne reçoit pas les premiers directs")
	for tick in 7:
		_aim_at_victim()
		await _frames(1)
	var contact := _effect("impact")
	_check(not contact.is_empty() and contact.a.x > 1.4 and contact.value > 1.0 and victim.barrage_locked,
		"Les frappes suivantes suivent la position et la visée mises à jour du lanceur")
	await _frames(1, {1: {"yaw": PI}})
	_check(not victim.barrage_locked and not sim.snapshot().players[2].barrage_locked and _effects("miss").is_empty(),
		"Désaxer la rafale libère au prochain pas sans interrompre le sort")
	await _frames(1, {2: {"move": Vector2(1, 0), "jump": true, "run": true}})
	_check(victim.velocity.y > 7.0, "Le saut redevient possible dès la libération")
	await _setup()
	await _cast()
	await _frames(12)
	var screen := _box(Vector3(0, 1.5, -1.65), Vector3(3.0, 3.0, 0.15))
	await _frames(2)
	_check(not victim.barrage_locked and _effects("impact").size() == 1,
		"Un obstacle ajouté entre les combattants libère la cible avant le direct suivant")
	screen.free()

func _aim_tolerance() -> void:
	await _setup(Vector3(0.55, 0.03, -2.8))
	await _cast()
	await _frames(35)
	_check(victim.hp == 100.0 and not victim.barrage_locked, "La tolérance ne prend pas une cible hors du rayon du premier direct")
	await _setup()
	await _cast()
	await _frames(12)
	await _frames(6, {1: {"yaw": 0.17}, 2: {"jump": true, "dash": true, "move": Vector2(1, 0)}})
	_check(victim.hp == 94.0 and victim.barrage_locked and absf(victim.position.x) < 0.01,
		"Une légère dérive du regard après la prise laisse passer le direct suivant")
	var impacts := _effects("impact").size()
	await _frames(5, {1: {"yaw": 0.43}})
	_check(victim.barrage_locked and _effects("impact").size() == impacts,
		"Un bref décrochage conserve la prise sans infliger les directs qui ratent")
	await _frames(6, {1: {"yaw": 0.05, "move": Vector2(1, 0), "run": true}})
	_check(source.position.x > 0.1 and victim.barrage_locked and _effects("impact").size() > impacts,
		"Le lanceur reprend les directs en corrigeant sa visée pendant son déplacement")
	await _frames(8, {1: {"yaw": 0.55}})
	_check(not victim.barrage_locked, "Une mauvaise visée prolongée libère la cible sans attendre la fin de la rafale")
	await _setup()
	await _cast()
	await _frames(12)
	await _frames(20, {1: {"move": Vector2(0, 1), "run": true}})
	_check(not victim.barrage_locked and source.position.z > 1.4,
		"Reculer hors des 3,8 m libère la cible même avec la visée bien alignée")
	await _setup()
	await _cast()
	await _frames(12)
	var screen := _box(Vector3(0, 1.5, -1.65), Vector3(0.45, 3.0, 0.15))
	await _frames(2, {1: {"yaw": 0.18}})
	_check(not victim.barrage_locked and _effects("impact").size() == 1,
		"Le mur entre les joueurs rompt la prise bien que le rayon décalé passe à côté")
	screen.free()

func _interruptions() -> void:
	await _setup()
	await _cast()
	await _frames(12)
	source.silence = 0.5
	await _frames(1)
	var cancelled := _effect("miss")
	_check(cancelled.get("msg") == "Barrage interrompu" and cancelled.get("target") == 0
		and cancelled.a == cancelled.b and not victim.barrage_locked,
		"Silence interrompt la rafale et libère la cible")
	await _frames(84)
	_check(_effects("impact").size() == 1 and _effects("miss").size() == 1 and victim.hp == 97.0,
		"Les frappes annulées ne reprennent pas quand le Silence expire")
	await _setup()
	await _cast()
	await _frames(12)
	sim.kill(source, victim.id, -1, "Test")
	_check(not victim.barrage_locked and sim.combat.barrages.is_empty() and _effects("miss").size() == 1,
		"La mort du lanceur libère la cible et annule définitivement ses coups")
	await _setup(Vector3(0, 0.03, -2.8), true)
	await _frames(1, {1: {"cast": SPELL}, 3: {"cast": SPELL, "yaw": PI * 0.5}})
	await _frames(12)
	_check(victim.hp == 94.0 and victim.barrage_locked, "Deux rafales peuvent tenir la même cible")
	sim.kill(source, victim.id, -1, "Test")
	_check(victim.barrage_locked, "La mort d’un lanceur ne libère pas la cible de l’autre rafale")
	sim.remove_player(3)
	_check(not victim.barrage_locked and sim.combat.barrages.is_empty() and _effects("miss").size() == 2,
		"La déconnexion du deuxième lanceur libère la cible et supprime la dernière rafale")

func _setup(at: Vector3 = Vector3(0, 0.03, -2.8), with_third: bool = false) -> void:
	var roster := {1: {}, 2: {}}
	var kits := {1: [0, 2, 4, SPELL, 13], 2: [0, 3, 4, Spells.HIRAISHIN, 13]}
	var positions := [Vector3(0, 0.03, 0), at]
	if with_third:
		roster[3] = {}
		kits[3] = kits[1]
		positions.append(Vector3(2.8, 0.03, -2.8))
	sim.start(roster, kits, positions, [], false)
	source = sim.players[1]
	victim = sim.players[2]
	events.clear()
	await _frames(5)

func _cast() -> void:
	await _frames(1, {1: {"cast": SPELL, "yaw": 0.0, "pitch": 0.0}})

func _aim_at_victim() -> void:
	var offset := victim.eye() - source.eye()
	source.yaw = atan2(-offset.x, -offset.z)
	source.pitch = atan2(offset.y, Vector2(offset.x, offset.z).length())

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(DT, inputs)

func _effects(kind: String) -> Array[Dictionary]:
	return events.filter(func(event): return event.kind == kind and event.spell == SPELL)

func _effect(kind: String) -> Dictionary:
	var found := _effects(kind)
	return found[0] if not found.is_empty() else {}

func _denied_escapes() -> int:
	return events.filter(func(event): return event.kind == "deny" and event.id == 2 and event.msg == "Pris dans le barrage").size()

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
