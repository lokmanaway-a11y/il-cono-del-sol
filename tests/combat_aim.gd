extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const STEP := 1.0 / 60.0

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
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	sim.fx.connect(func(event: Dictionary) -> void: events.append(event))
	await _projectiles()
	await _palm()
	print("Visée de combat · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _projectiles() -> void:
	for spell: int in Spells.PROJECTILE_RADIUS:
		var radius: float = Spells.PROJECTILE_RADIUS[spell]
		await _setup(Vector3(Fighter.RADIUS + radius - 0.045, 0.03, -8))
		await _cast(spell, Vector3(0, victim.center().y, -8))
		await _frames(26)
		_check(_effect("impact", spell).get("target") == victim.id,
			"Le projectile %d touche malgré le léger décalage entre le viseur et la cible" % spell)
		await _setup(Vector3(Fighter.RADIUS + radius + 0.06, 0.03, -8))
		await _cast(spell, Vector3(0, victim.center().y, -8))
		await _frames(60)
		_check(_effect("impact", spell).is_empty() and not _effect("miss", spell).is_empty(),
			"Le projectile %d rate au-delà de son rayon de collision" % spell)
	await _setup(Vector3(0, 0.03, -12))
	await _cast(5, victim.center())
	await _frames(28, {2: {"move": Vector2(1, 0), "run": true}})
	_check(victim.position.x > 2.5 and _effect("impact", 5).is_empty(),
		"Un adversaire en course peut esquiver Gravité après le départ du tir")
	await _setup(Vector3(0, 0.03, -8))
	var wall := _box(Vector3(0.64, 1.5, -4.0), Vector3(0.9, 3.0, 0.035))
	await _frames(1)
	_check(sim.visible_to(source.eye(), victim.center()), "Le viseur passe à côté du panneau")
	await _cast(5, victim.center())
	await _frames(25)
	_check(victim.hp == 100.0 and _effect("miss", 5).get("msg") == "Obstacle",
		"Le bord de Gravité heurte le panneau sans traverser sa tranche")
	wall.free()

func _palm() -> void:
	await _setup(Vector3(0.72, 0.03, -8))
	await _cast(Spells.PALM, Vector3(0, victim.center().y, -8))
	var announced := _effect("cast", Spells.PALM)
	_check(announced.get("target") == victim.id and absf(announced.b.x) < 0.01 and absf(announced.b.z + 8.0) < 0.15,
		"Paume trouve la profondeur d’une cible légèrement décalée et conserve le point visé")
	await _frames(21, {2: {"move": Vector2(0, -1), "run": true}})
	_check(victim.position.z < -9.0 and victim.hp == 54.0 and victim.stun > 0.55,
		"Une cible mobile mais encore dans la zone reçoit les dégâts et l’étourdissement au claquement")
	await _setup(Vector3(1.45, 0.03, -22.8), true)
	await _cast(Spells.PALM, source.eye() + Vector3.FORWARD)
	_check(_effect("cast", Spells.PALM).get("target") == 0, "Paume peut être posée dans le vide sans cible directe")
	await _frames(21)
	_check(victim.hp == 54.0 and sim.players[3].hp == 100.0 and _effect("hit", Spells.PALM).target == victim.id,
		"Au claquement, seul le combattant visible le plus proche du point visé reçoit les 46 dégâts")
	await _setup(Vector3(0, 0.03, -8))
	await _cast(Spells.PALM, victim.center())
	await _frames(21, {2: {"move": Vector2(1, 0), "run": true, "dash": true}})
	_check(victim.position.x > Spells.PALM_CLAP_RADIUS and victim.hp == 100.0,
		"Un dash hors de la zone permet d’éviter Paume")
	await _setup(Vector3(0, 0.03, -8))
	var wall := _box(Vector3(0, 1.5, -6.9), Vector3(3.0, 3.0, 0.15))
	await _frames(1)
	await _cast(Spells.PALM, victim.center())
	await _frames(21)
	_check(victim.hp == 100.0 and _effect("hit", Spells.PALM).is_empty(),
		"La zone de Paume ne traverse pas un mur même à courte distance du point de contact")
	wall.free()

func _setup(at: Vector3, third: bool = false) -> void:
	var roster := {1: {}, 2: {}}
	var spawns := [Vector3(0, 0.03, 0), at]
	if third:
		roster[3] = {}
		spawns.append(Vector3(-2, 0.03, -22.8))
	sim.start(roster, {1: [0, 5, 6, 8, Spells.PALM]}, spawns, [], false)
	source = sim.players[1]
	source.ult = 100.0
	victim = sim.players[2]
	events.clear()
	await _frames(4)

func _cast(spell: int, point: Vector3) -> void:
	var delta := point - source.eye()
	await _frames(1, {1: {"cast": spell, "yaw": atan2(-delta.x, -delta.z),
		"pitch": atan2(delta.y, Vector2(delta.x, delta.z).length())}})

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(STEP, inputs)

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

func _effect(kind: String, spell: int) -> Dictionary:
	for event in events:
		if event.kind == kind and event.spell == spell:
			return event
	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : " + label)
