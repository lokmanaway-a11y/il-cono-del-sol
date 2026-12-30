extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const SPELL := Spells.RIKA
const DT := 1.0 / 60.0

var sim := Sim.new()
var owner: Fighter
var events: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(sim)
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	sim.fx.connect(func(event: Dictionary) -> void:
		if event.spell == SPELL:
			var sample := event.duplicate()
			sample.time = sim.clock
			events.append(sample))
	await _timing()
	await _kit_slot()
	await _targets()
	await _crossing()
	await _interruptions()
	print("Rika · %d échec(s)." % failures)
	quit(int(failures != 0))

func _timing() -> void:
	await _setup([Vector3(0, 0.03, -2.0)])
	var target: Fighter = sim.players[2]
	owner.ult = 99.0
	await _cast()
	_check(_first("deny").get("msg") == "Ultime en charge" and _events("cast").is_empty()
		and owner.cd[SPELL] == 0.0 and owner.ult == 99.0, "Rika exige une jauge pleine.")
	owner.ult = 100.0
	await _cast()
	_check(_events("cast").size() == 1 and owner.cd[SPELL] == 29.0 and owner.ult == 0.0
		and sim.private_state(1).cd.size() == Spells.THROW_KUNAI,
		"L’ultime consomme la jauge et lance la recharge de 29 s.")
	owner.ult = 100.0
	await _cast()
	await _frames(37)
	_check(_events("deny").size() == 2 and _events("deny")[1].msg == "Pouvoir en recharge"
		and _events("shot").is_empty() and target.hp == 100.0 and owner.ult == 100.0,
		"L’invocation attend 0,65 s et refuse les relances pendant sa recharge.")
	await _frames(1)
	var shot := _first("shot")
	_check(not shot.is_empty() and _on_time(shot.time - _first("cast").time, Spells.RIKA_DELAY)
		and shot.a.z > owner.position.z + 1.0 and shot.value == 6.0 and target.hp == 100.0,
		"Rika apparaît derrière le lanceur et annonce ses six secondes de présence.")
	await _frames(360)
	var impacts := _events("impact")
	var hits := _events("hit")
	var timing := impacts.size() == 18 and hits.size() == 18
	var cadence := [0.28, 0.48, 0.68]
	for index in impacts.size():
		var impact := impacts[index]
		var expected: float = floorf(index / 3.0) + cadence[index % 3]
		timing = timing and impact.id == owner.id and impact.target == target.id and impact.value == float(index + 1) \
			and _on_time(impact.time - shot.time, expected)
		if index < hits.size():
			timing = timing and hits[index].value == 4.0 and events.find(impact) < events.find(hits[index])
	_check(timing and target.hp == 28.0, "Six rafales de trois frappes respectent leur cadence et enlèvent jusqu’à 72 PV.")
	var ended := _first("miss")
	_check(not ended.is_empty() and _on_time(ended.time - shot.time, Spells.RIKA_DURATION) and sim.combat.rika.is_empty()
		and not target.barrage_locked and target.stun == 0.0 and owner.stun == 0.0,
		"Rika disparaît après six secondes sans appliquer de contrôle aux combattants.")

func _kit_slot() -> void:
	await _setup([Vector3(0, 0.03, -2.0)], [0, 2, 4, SPELL, Spells.PALM])
	await _cast()
	_check(events.is_empty() and owner.ult == 100.0 and owner.cd[SPELL] == 0.0,
		"Rika est réservée à l’emplacement ultime du kit.")
	await _setup([Vector3(0, 0.03, -2.0), Vector3(7, 0.03, -2), Vector3(-7, 0.03, -2)],
		[0, 2, 4, 5, Spells.PALM], true)
	await _cast()
	_check(_events("cast").size() == 1 and owner.ult == 0.0 and owner.cd[SPELL] == 29.0,
		"En solo, une incantation reconnue peut appeler Rika hors du kit avec une jauge pleine.")

func _targets() -> void:
	var wall := _box(Vector3(1.0, 1.5, 0.0), Vector3(0.25, 3.0, 1.6))
	await _setup([Vector3(2.0, 0.03, 0.0), Vector3(0.0, 0.03, -3.2), Vector3(-5.1, 0.03, 0.0)])
	await _cast()
	await _frames(56)
	var first := _first("impact")
	_check(first.get("target") == 3 and sim.players[2].hp == 100.0,
		"Une cible proche derrière un mur est écartée au profit de la plus proche visible.")
	wall.free()
	sim.place(sim.players[3], Vector3(0, 0.03, -5.15), Vector3.ZERO)
	await _frames(12)
	_check(_events("impact").size() == 2 and _events("impact")[1].target == 2,
		"La cible visible la plus proche est choisie à nouveau à chaque frappe.")
	sim.players[2].spawn_guard = 2.0
	await _frames(12)
	_check(_events("impact").size() == 2 and sim.players[4].hp == 100.0,
		"Rika épargne les cibles hors de portée ou protégées à la réapparition.")
	sim.place(sim.players[3], Vector3(1.7, 0.03, -3.5), Vector3.ZERO)
	await _frames(36, {1: {"yaw": PI / 2.0, "move": Vector2(1, 0), "run": true}})
	var impacts := _events("impact")
	_check(impacts.size() == 3 and impacts[2].target == 3 and impacts[2].value == 4.0
		and impacts[2].a.distance_to(first.get("a", Vector3.INF)) > 2.0 and owner.position.length() > 2.0,
		"Rika suit le lanceur qui se déplace et chaque camp peut bouger pendant l'invocation.")
	var behind := _box(Vector3(0.0, 1.5, 0.65), Vector3(2.0, 3.0, 0.2))
	await _setup([Vector3(0.0, 0.03, -2.0)])
	await _cast()
	await _frames(62)
	_check(not _first("shot").is_empty() and _first("shot").a.z < 0.55 and _first("impact").get("target") == 2,
		"Une paroi derrière le maître limite le recul de l’apparition.")
	behind.free()

func _crossing() -> void:
	# Les deux adversaires restent visibles, vulnérables et à portée.
	# Le plus proche de Rika (derrière) n'est pas le plus proche du maître.
	await _setup([Vector3(0, .03, -2.), Vector3(0, .03, 3.)])
	await _cast()
	await _frames(56)
	_check(_first("impact").get("target")==2,"Priorité à la distance au lanceur.")
	sim.place(sim.players[3], Vector3(0,.03,1.9), Vector3.ZERO)
	await _frames(1)
	_check(sim.combat.rika[1].focus==3 and _events("focus").back().target==3 and _events("impact").size()==1,
		"Le changement est transmis dès le pas suivant sans déclencher de coup supplémentaire.")
	await _frames(11)
	sim.place(sim.players[2], Vector3(0,.03,-1.7), Vector3.ZERO)
	await _frames(1)
	_check(sim.combat.rika[1].focus==2 and _events("focus").size()==3,"Nouvelle priorité en pleine rafale.")
	await _frames(11)
	var sequence := _events("impact").map(func(event): return event.target)
	_check(sequence==[2,3,2] and sim.players[2].hp==92. and sim.players[3].hp==96.,"Trois coups, deux changements, dégâts séparés.")
	print("Rika · cibles ",sequence," · PV ",sim.players[2].hp," / ",sim.players[3].hp)

func _interruptions() -> void:
	await _setup([Vector3(0, 0.03, -2.0)])
	await _cast()
	await _frames(15)
	sim.kill(owner, 2, -1, "Test")
	await _frames(65)
	_check(_events("shot").is_empty() and _events("impact").is_empty() and _first("miss").get("msg") == "Rika interrompue",
		"Un KO pendant le geste d’invocation annule l’apparition.")
	await _setup([Vector3(0, 0.03, -2.0)])
	await _cast()
	await _frames(62)
	sim.remove_player(1)
	await _frames(90)
	_check(_events("impact").size() == 1 and _events("miss").size() == 1 and sim.combat.rika.is_empty(),
		"Le départ du maître annule les prochaines frappes et fait disparaître Rika.")
	await _setup([Vector3(0, 0.03, -2.0)])
	await _cast()
	await _frames(62)
	await _setup([Vector3(0, 0.03, -2.0)])
	await _frames(90)
	_check(events.is_empty() and sim.combat.rika.is_empty(), "Une nouvelle manche efface toute invocation précédente.")

func _setup(positions: Array, kit := [0, 2, 4, 5, SPELL], training := false) -> void:
	var roster := {1: {}}
	if not training:
		for index in positions.size():
			roster[index + 2] = {}
	sim.start(roster, {1: kit}, [Vector3(0, 0.03, 0)] + positions, [], training)
	owner = sim.players[1]
	owner.ult = 100.0
	events.clear()
	await _frames(5)

func _cast() -> void:
	await _frames(1, {1: {"cast": SPELL, "yaw": 0.0}})

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(DT, inputs)

func _events(kind: String) -> Array[Dictionary]:
	return events.filter(func(event): return event.kind == kind)

func _first(kind: String) -> Dictionary:
	var found := _events(kind)
	return found[0] if not found.is_empty() else {}

func _on_time(actual: float, expected: float) -> bool:
	return actual >= expected - 0.00001 and actual < expected + DT + 0.00001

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

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("ÉCHEC Rika · " + message)
