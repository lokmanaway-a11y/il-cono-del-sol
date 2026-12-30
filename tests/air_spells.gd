extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const Prop := preload("res://sim/prop.gd")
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
	await _blink()
	await _repel_floor()
	await _swap_props()
	await _palm()
	print("Sorts aériens · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _blink() -> void:
	await _setup(Vector3(0, 3.5, 0))
	source.velocity = Vector3(2, 1, 0)
	await _cast(0, source.eye() + Vector3.FORWARD * 20.0)
	var event := _effect("cast", 0)
	_check(event.get("msg") == "Effacement aérien" and event.get("target") == source.id
		and source.position.z < -15.5 and source.position.y > 3.4 and source.velocity.x > 1.9,
		"Effacement dans le vide déplace le lanceur dans l’air et conserve sa vitesse")
	await _setup(Vector3(0, 3.5, 0))
	var ledge := _box(Vector3(0, 3.2, -4.5), Vector3(6, 1.2, 0.6))
	await _cast(0, source.eye() + Vector3.FORWARD * 20.0)
	_check(source.position.z < -2.0 and source.position.z > -3.88
		and sim.can_place(source, source.position, [], true),
		"La capsule d’Effacement s’arrête devant un rebord que le rayon du regard franchit")
	ledge.free()
	await _setup(Vector3(0, 0.03, 0))
	await _cast(0, source.eye() + Vector3.FORWARD * 20.0)
	_check(absf(source.position.z) < 0.02 and _effect("miss", 0).has("spell"),
		"Dans le vide au sol, Effacement reste un tir manqué")
	await _setup(Vector3(0, 3, 0), Vector3(0, 3, -7))
	await _cast(0, victim.center())
	_check(_effect("cast", 0).get("msg") == "Attraction" and absf(source.position.z) < 0.02
		and absf(victim.position.z + Spells.PULL_STOP) < 0.10,
		"En vol, Effacement attire toujours l’adversaire visé")

func _repel_floor() -> void:
	await _setup(Vector3(0, 0.03, 0))
	await _cast(2, Vector3(0, 0, -1))
	_check(_effect("cast", 2).get("msg") == "Propulsion" and source.velocity.y >= 10.0 and source.velocity.z > 3.0,
		"Répulsion vers le sol donne une impulsion vers le haut et en arrière")
	await _frames(18)
	_check(source.position.y > 1.8 and source.position.z > 0.8, "L’impulsion de Répulsion produit un déplacement mesurable")
	await _setup(Vector3(0, 4, 0))
	source.velocity.y = -7.0
	await _cast(2, Vector3(0, 0, -0.5))
	_check(_effect("cast", 2).get("msg") == "Propulsion" and source.velocity.y >= 10.0,
		"Répulsion vers un sol à portée inverse une chute")
	await _setup(Vector3(0, 0.03, 0))
	source.anchor = 1.0
	await _cast(2, Vector3(0, 0, -1))
	_check(source.velocity.y <= 0.0 and _effect("cast", 2).is_empty(), "Ancrage bloque l’auto-propulsion")

func _swap_props() -> void:
	for model in [Prop.Kind.CRATE, Prop.Kind.CAR]:
		await _setup(Vector3(0, 4, 0), Vector3(8, 0.03, 8), [{"kind": model, "at": Vector3(0, 5, -7)}])
		var object := sim.props[0]
		object.linear_velocity = Vector3(1, 1, 0)
		source.velocity = Vector3(-2, 0, 0)
		await _cast(3, object.position)
		_check(_effect("cast", 3).has("spell") and source.position.z < -6.9 and absf(object.position.z) < 0.08
			and source.position.y > 3.2 and object.position.y > 4.5 and source.velocity.x < -1.9
			and object.linear_velocity.x > 0.9, "Permutation en vol conserve les élans (objet %d)" % model)
		var swapped_x := object.position.x
		await _frames(5)
		_check(source.position.z < -6.9 and absf(object.position.z) < 0.08 and object.position.x > swapped_x + 0.045,
			"Le corps rigide poursuit sa course depuis la destination (objet %d)" % model)
	await _setup(Vector3(0, 0.03, 0), Vector3(8, 0.03, 8), [{"kind": Prop.Kind.CAR, "at": Vector3(0, 0.69, -7)}])
	await _cast(3, sim.props[0].position)
	_check(_effect("cast", 3).has("spell") and source.position.z < -6.9 and source.position.y >= 0.0,
		"Permutation avec une voiture au sol place les pieds au-dessus du sol")
	await _setup(Vector3(0, 4, 0), Vector3(8, 0.03, 8), [{"kind": Prop.Kind.CAR, "at": Vector3(0, 5, -7)}])
	var pillar := _box(Vector3(0.9, 4.8, 0.8), Vector3(0.4, 5, 1.0))
	await _cast(3, sim.props[0].position)
	_check(_effect("miss", 3).get("msg") == "Destination trop étroite" and absf(source.position.z) < 0.05
		and sim.props[0].position.z < -6.9, "Une place trop étroite pour la voiture bloque l’échange des deux corps")
	pillar.free()

func _palm() -> void:
	await _setup(Vector3(0, 0.03, 0), Vector3(0, 0.03, -8))
	source.ult = 100.0
	await _cast(Spells.PALM, victim.center())
	var cast_event := _effect("cast", Spells.PALM)
	_check(cast_event.get("target") == victim.id and cast_event.get("value") == Spells.PALM_CLAP_TIME
		and _effect("warn", Spells.PALM).is_empty() and victim.hp == 100.0 and source.cd[Spells.PALM] > 28.0,
		"La Paume apparaît au moment de lancer l’ultime et réserve les dégâts au claquement")
	await _frames(21)
	_check(victim.hp == 54.0 and victim.stun > 0.55 and _effect("hit", Spells.PALM).get("target") == victim.id,
		"Le claquement des mains touche la cible visée une seule fois")
	await _setup(Vector3(0, 0.03, 0), Vector3(0, 0.03, -8))
	source.ult = 100.0
	await _cast(Spells.PALM, victim.center())
	sim.place(victim, Vector3(3.0, 0.03, -8.0), Vector3.ZERO)
	await _frames(21)
	_check(victim.hp == 100.0 and _effect("hit", Spells.PALM).is_empty(), "Quitter la zone avant le claquement permet de l’esquiver")

func _setup(at: Vector3, target: Vector3 = Vector3(8, 0.03, 8), props: Array = []) -> void:
	sim.start({1: {}, 2: {}}, {1: [0, 1, 2, 3, Spells.PALM]}, [at, target], props, false)
	source = sim.players[1]
	victim = sim.players[2]
	events.clear()
	await _frames(4)

func _cast(spell: int, point: Vector3) -> void:
	var delta := point - source.eye()
	await _frames(1, {"cast": spell, "yaw": atan2(-delta.x, -delta.z),
		"pitch": atan2(delta.y, Vector2(delta.x, delta.z).length())})

func _frames(count: int, input: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(STEP, {1: input})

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
