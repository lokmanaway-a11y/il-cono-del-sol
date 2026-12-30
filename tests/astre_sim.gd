extends SceneTree

const Sim := preload("res://sim/sim.gd")
const Fighter := preload("res://sim/fighter.gd")
const Spells := preload("res://sim/spells.gd")
const SPELL := Spells.ASTRE
const DT := 1.0 / 60.0
const ORIGIN := Vector3(0, 0.03, 0)
const TARGET := Vector3(0, 0.03, -7)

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
	_box(Vector3(0, -0.5, 0), Vector3(90, 1, 120))
	sim.fx.connect(func(event: Dictionary) -> void:
		event.time = sim.clock
		events.append(event))
	await _raise_and_explode()
	await _targeting_and_counters()
	await _ceilings_and_interruptions()
	await _lifecycle()
	print("Astre · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _raise_and_explode() -> void:
	var shelter := _box(Vector3(-2, 4, -7), Vector3(0.25, 8, 3))
	await _setup(TARGET, [Vector3(4, 0.03, -8), Vector3(2, 0.03, -6),
		Vector3(-4, 0.03, -7), Vector3(11, 0.03, -7)])
	sim.teams = {1: 1, 2: 2, 3: 2, 4: 1, 5: 2, 6: 2}
	source.ult = 99.0
	await _cast_at(victim.center())
	_check(_event("deny").get("msg") == "Ultime en charge" and _events("cast").is_empty(),
		"L’astre exige une jauge pleine")
	source.ult = 100.0
	await _cast_at(victim.center())
	var cast := _event("cast")
	_check(cast.get("id") == 1 and cast.get("target") == 2 and cast.get("value") == 2.4
		and cast.get("a") == victim.center() and cast.get("b") == victim.center() + Vector3.UP * 8.0
		and source.cd[SPELL] == 30.0 and source.ult == 0.0,
		"Le cast annonce les deux centres, la cible et la durée, puis débite la jauge")
	_check(victim.astre_locked and sim.snapshot().players[2].astre_locked,
		"Le même pas publie la saisie de la cible")
	var input := {2: {"cast": Spells.THROW_KUNAI, "move": Vector2(1, 0), "dash": true,
		"jump": true, "punch": true, "crouch": true, "yaw": 0.42, "pitch": -0.23}}
	await _frames(42, input)
	_check(victim.center().is_equal_approx(cast.get("a", Vector3.INF).lerp(cast.get("b", Vector3.INF), 0.5))
		and victim.velocity.is_zero_approx() and not victim.charging and not victim.crouch
		and is_equal_approx(victim.yaw, 0.42) and is_equal_approx(victim.pitch, -0.23)
		and victim.kunai_stock == 1 and _events("impact").is_empty(),
		"À 0,70 s la cible a parcouru la moitié de la montée et seuls ses changements de visée passent")
	await _frames(42)
	_check(victim.center().is_equal_approx(cast.get("b", Vector3.INF)) and victim.hp == 100.0,
		"À 1,40 s le centre final est atteint sans dégâts anticipés")
	await _frames(59)
	_check(victim.astre_locked and victim.center().is_equal_approx(cast.get("b", Vector3.INF))
		and _events("impact").is_empty(), "L’astre maintient la cible au sommet jusqu’à l’explosion")
	await _frames(1)
	var impact := _event("impact")
	_check(impact.get("target") == 2 and impact.get("id") == 1 and impact.get("a") == cast.get("b")
		and impact.get("a") == impact.get("b") and impact.get("value") == Spells.ASTRE_RADIUS
		and is_equal_approx(impact.get("time", 0.0) - cast.get("time", 0.0), 2.4),
		"L’impact unique annonce le centre final et le rayon à 2,40 s")
	_check(is_equal_approx(victim.hp, 30.0) and not victim.astre_locked and not sim.snapshot().players[2].astre_locked
		and sim.players[3].hp < 95.0 and sim.players[4].hp == 100.0 and sim.players[5].hp == 100.0
		and sim.players[6].hp == 100.0 and source.hp == 100.0 and sim.combat.astres.is_empty(),
		"L’explosion enlève 70 PV au centre, repousse les adversaires proches et respecte équipes, rayon et couvert")
	await _frames(95)
	_check(victim.position.y < 0.1 and is_equal_approx(victim.hp, 30.0) and _events("impact").size() == 1
		and _events("hit").size() == 2, "La cible redescend et l’explosion ne se répète pas")
	shelter.free()

func _targeting_and_counters() -> void:
	await _setup()
	source.kit = [SPELL, 1, 2, 7, 13]
	await _cast_at(victim.center())
	_check(_events("cast").is_empty() and _events("miss").is_empty() and source.ult == 100.0,
		"L’astre occupe le dernier emplacement du kit")
	await _setup(Vector3(0.56, 0.03, -17))
	await _cast_at(Vector3(0, victim.center().y, -17))
	_check(_event("cast").get("target") == 2, "La marge de visée compense un frôlement de capsule")
	await _setup(Vector3(0, 0.03, -25))
	await _cast_at(victim.center())
	_check(_events("cast").is_empty() and _events("miss").size() == 1 and not victim.astre_locked
		and source.ult == 0.0 and source.cd[SPELL] == 30.0, "Un tir hors de portée consomme l’ultime sans saisir")
	var screen := _box(Vector3(0, 1.6, -4), Vector3(4, 3.2, 0.2))
	await _setup()
	await _cast_at(victim.center())
	_check(_events("cast").is_empty() and _event("miss").get("msg") == "Obstacle", "Un mur intercepte la visée")
	screen.free()
	await _setup()
	sim.teams = {1: 1, 2: 1}
	await _cast_at(victim.center())
	_check(_events("cast").is_empty() and not victim.astre_locked, "La visée n’acquiert pas un allié")
	await _setup()
	await _frames(18)
	var decoy := victim.center()
	sim.add_clone(victim)
	sim.place(victim, TARGET + Vector3.RIGHT * 3.0, Vector3.ZERO)
	await _cast_at(decoy)
	_check(_events("cast").is_empty() and _event("miss").get("msg") == "Double dissipé" and sim.clones.is_empty(),
		"Le double intercepte la saisie et se dissipe")
	for counter in ["anchor", "spawn_guard", "reflect"]:
		await _setup()
		victim.set(counter, 1.0)
		await _cast_at(victim.center())
		_check(_events("cast").is_empty() and _events("miss").size() == 1 and not victim.astre_locked
			and victim.hp == 100.0, "%s bloque la saisie" % counter)
	await _setup()
	victim.shield = 1.0
	await _cast_at(victim.center())
	var cast := _event("cast")
	_check(is_equal_approx(cast.get("b", Vector3.INF).y - cast.get("a", Vector3.INF).y, 2.72),
		"La résistance limite la hauteur à 34 % sans changer les 2,40 s du sort")

func _ceilings_and_interruptions() -> void:
	var ceiling := _box(Vector3(0, 4.1, -7), Vector3(3, 0.2, 3))
	await _setup()
	await _cast_at(victim.center())
	var cast := _event("cast")
	_check(cast.get("b", Vector3.INF).y > 2.8 and cast.get("b", Vector3.INF).y + Fighter.STAND * 0.5 < 4.0,
		"Le balayage réduit la hauteur dès le lancement sous un plafond bas")
	await _frames(144)
	_check(_events("impact").size() == 1 and _events("miss").is_empty() and is_equal_approx(victim.hp, 30.0),
		"L’astre suit la montée raccourcie et explose sous le plafond")
	ceiling.free()
	await _setup()
	await _cast_at(victim.center())
	await _frames(20)
	var obstacle := _box(Vector3(0, 4.1, -7), Vector3(3, 0.2, 3))
	await _frames(25)
	_check(not victim.astre_locked and _events("miss").size() == 1 and victim.position.y < 4.0 - Fighter.STAND,
		"Un nouveau plafond arrête la montée et annule l’explosion annoncée")
	obstacle.free()
	await _frames(130)
	_check(_events("impact").is_empty() and victim.hp == 100.0, "Une collision dynamique ne laisse aucun impact différé")
	for interruption in ["silence", "stun"]:
		await _setup()
		await _cast_at(victim.center())
		await _frames(30)
		source.set(interruption, 0.5)
		await _frames(1)
		_check(not victim.astre_locked and _events("miss").size() == 1 and sim.combat.astres.is_empty(),
			"%s sur le lanceur libère la cible" % interruption)
	await _setup()
	await _cast_at(victim.center())
	await _frames(40)
	victim.anchor = 1.0
	await _frames(1)
	_check(not victim.astre_locked and _events("miss").size() == 1, "Ancrer une victime en vol la libère")

func _lifecycle() -> void:
	await _setup()
	await _cast_at(victim.center())
	await _frames(30)
	sim.kill(source, victim.id, -1, "Test")
	_check(not victim.astre_locked and _events("miss").size() == 1, "Le KO du lanceur libère immédiatement la cible")
	await _setup()
	await _cast_at(victim.center())
	sim.kill(victim, source.id, -1, "Test")
	_check(not victim.astre_locked and _events("miss").size() == 1, "Le KO de la cible annule immédiatement l’astre")
	await _setup()
	victim.hp = 65.0
	await _cast_at(victim.center())
	await _frames(144)
	_check(_events("miss").is_empty() and _events("impact").size() == 1 and source.kills == 1
		and victim.respawn > 0.0 and not victim.astre_locked, "Une explosion létale crédite le lanceur une fois")
	for disconnected in [1, 2]:
		await _setup()
		await _cast_at(victim.center())
		sim.remove_player(disconnected)
		_check((disconnected == 2 or not victim.astre_locked) and _events("miss").size() == 1
			and sim.combat.astres.is_empty(), "La déconnexion retire l’astre, joueur %d" % disconnected)
	await _setup()
	await _cast_at(victim.center())
	sim.next_round([])
	await _frames(146)
	_check(_events("miss").size() == 1 and _events("impact").is_empty() and not sim.players[2].astre_locked
		and sim.players[2].hp == 100.0, "La manche suivante nettoie l’astre sans bloquer la nouvelle cible")

func _setup(at: Vector3 = TARGET, extra: Array = []) -> void:
	var points := [ORIGIN, at] + extra
	var roster := {}
	for slot in points.size():
		roster[slot + 1] = {}
	sim.teams.clear()
	sim.start(roster, {1: [0, 1, 2, 7, SPELL], 2: [0, 3, 4, Spells.HIRAISHIN, 13]}, points, [], false)
	source = sim.players[1]
	victim = sim.players[2]
	source.ult = 100.0
	events.clear()
	await _frames(5)

func _cast_at(point: Vector3) -> void:
	var offset := point - source.eye()
	await _frames(1, {1: {"cast": SPELL, "yaw": atan2(-offset.x, -offset.z),
		"pitch": atan2(offset.y, Vector2(offset.x, offset.z).length())}})

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(DT, inputs)

func _events(kind: String) -> Array[Dictionary]:
	return events.filter(func(event): return event.kind == kind and event.spell == SPELL)

func _event(kind: String) -> Dictionary:
	var matching := _events(kind)
	return matching[0] if not matching.is_empty() else {}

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
