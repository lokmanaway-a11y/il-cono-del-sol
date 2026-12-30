extends SceneTree

const Sim := preload("res://sim/sim.gd")
const Fighter := preload("res://sim/fighter.gd")
const Spells := preload("res://sim/spells.gd")
const RASENGAN := Spells.RASENGAN
const DT := 1.0 / 60.0
const KIT := [0, 1, Spells.TUSK, RASENGAN, 13]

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
	sim.fx.connect(func(event: Dictionary) -> void: events.append(event))
	_box(Vector3(0, -0.5, 0), Vector3(100, 1, 100))
	await _wall_projection()
	await _fall_protection()
	await _armaments()
	await _contact_rules()
	print("Rasengan · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _wall_projection() -> void:
	var wall := _box(Vector3(0, 2.5, -5), Vector3(8, 5, 0.2))
	await _setup()
	await _frames(1, {1: {"cast": RASENGAN}})
	var state: Dictionary = sim.snapshot().players[1]
	_check(state.rasengan == 5.0 and source.cd[RASENGAN] == 16.0 and source.ult == 0.0,
		"L’activation équipe le Rasengan pour 5 s et démarre sa recharge de 16 s")
	_check(not _event("cast", RASENGAN).is_empty() and _event("punch", RASENGAN).is_empty(),
		"L’armement ne lance aucun coup")
	var aim := _aim(source.eye(), victim.center())
	await _frames(1, {1: {"punch": true, "yaw": PI / 2.0, "punch_angles": aim}})
	var hit := _event("hit", RASENGAN)
	var punch := _event("punch", RASENGAN)
	_check(hit.get("value") == 72.0 and punch.get("value") == 1.0 and punch.get("target") == 2
		and victim.hp == 28.0 and source.rasengan == 0.0 and source.charge == 0.0,
		"Le clic utilise sa propre visée et inflige aussitôt deux fois le maximum des poings")
	_check(victim.velocity.length() > 22.0, "Le contact projette avec une impulsion comparable à Répulsion")
	await _frames(25, {1: {"punch": true}})
	var impact := _event("impact", RASENGAN)
	_check(victim.pin > 0.6 and impact.get("msg") == "Plaqué au mur" and victim.hp == 28.0,
		"Le choc encastre la cible dans le mur sans dégâts supplémentaires")
	await _frames(70)
	_check(victim.pin == 0.0 and victim.hp == 28.0 and _event("punch", -1).is_empty(),
		"Le plaquage cesse et le maintien du clic ne prépare aucun second coup")
	wall.free()

func _fall_protection() -> void:
	var platform := _box(Vector3(0, 14.5, 0), Vector3(6, 1, 6))
	await _setup(Vector3(0, 15.03, 0), Vector3(0, 15.03, -2.3))
	await _strike(RASENGAN)
	await _frames(130)
	_check(victim.position.y < 0.1 and victim.hp == 28.0 and not victim.rasengan_impact_protected,
		"Une chute prolongée due au Rasengan se termine sans dégâts de collision")
	platform.free()

func _armaments() -> void:
	await _setup()
	await _frames(1, {1: {"cast": Spells.TUSK}})
	await _frames(1, {1: {"cast": RASENGAN}})
	_check(source.rasengan == 5.0 and source.tusk == 0 and source.tusk_time == 0.0,
		"Armer le Rasengan remplace Tusk")
	await _frames(1, {1: {"cast": Spells.TUSK}})
	_check(source.rasengan > 0.0 and source.tusk == 0, "Un changement refusé conserve l’armement actif")
	await _frames(300)
	_check(source.rasengan == 0.0 and source.cd[RASENGAN] > 10.9, "Le Rasengan expire avant la fin de sa recharge")
	await _setup()
	await _frames(1, {1: {"cast": RASENGAN}})
	await _frames(1, {1: {"cast": Spells.TUSK}})
	_check(source.rasengan == 0.0 and source.tusk == 5, "Armer Tusk remplace le Rasengan")
	await _setup()
	await _frames(1, {1: {"cast": RASENGAN}})
	sim.kill(source, victim.id, -1, "Test")
	_check(sim.snapshot().players[1].rasengan == 0.0, "Le KO annule l’armement")

func _contact_rules() -> void:
	await _setup()
	await _frames(1, {1: {"cast": RASENGAN, "punch": true, "yaw": PI}})
	var miss := _event("punch", RASENGAN)
	_check(miss.get("target") == 0 and victim.hp == 100.0 and source.rasengan == 0.0,
		"La frappe dans le vide consomme le Rasengan")
	await _frames(20)
	await _strike(-1)
	await _frames(1)
	_check(victim.hp > 81.0 and victim.hp < 82.0 and _event("punch", -1).get("target") == 2,
		"Le nouveau clic reprend le fonctionnement du coup de poing léger")
	await _setup()
	var cover := _box(Vector3(0, 1.5, -1.15), Vector3(4, 3, 0.1))
	await _frames(1)
	await _strike(RASENGAN)
	_check(victim.hp == 100.0 and source.rasengan == 0.0, "La frappe ne traverse pas le décor")
	cover.free()
	await _setup()
	victim.anchor = 2.0
	await _strike(RASENGAN)
	_check(victim.hp == 28.0 and victim.velocity.is_zero_approx(), "Ancrage bloque l’impulsion et la frappe reste valide")

func _setup(from := Vector3(0, 0.03, 0), to := Vector3(0, 0.03, -2.3)) -> void:
	sim.start({1: {}, 2: {}}, {1: KIT}, [from, to], [], false)
	source = sim.players[1]
	victim = sim.players[2]
	events.clear()
	await _frames(4)

func _strike(spell: int) -> void:
	var look := _aim(source.eye(), victim.center())
	await _frames(1, {1: {"cast": spell, "punch": true, "yaw": look.x, "pitch": look.y}})

func _aim(from: Vector3, to: Vector3) -> Vector2:
	var delta := to - from
	return Vector2(atan2(-delta.x, -delta.z), atan2(delta.y, Vector2(delta.x, delta.z).length()))

func _frames(count: int, inputs := {}) -> void:
	for frame in count:
		await physics_frame
		sim.step(DT, inputs)

func _box(position: Vector3, size: Vector3) -> StaticBody3D:
	var box := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	box.add_child(collision)
	box.position = position
	root.add_child(box)
	return box

func _event(kind: String, spell: int) -> Dictionary:
	for event in events:
		if event.kind == kind and event.spell == spell:
			return event
	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : " + label)
