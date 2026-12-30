extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const STEP := 1.0 / 60.0

var sim := Sim.new()
var player: Fighter
var enemy: Fighter
var events: Array[Dictionary] = []
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(sim)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	sim.fx.connect(func(event: Dictionary) -> void: events.append(event))
	await _backward_steering()
	await _repulsion()
	await _blink()
	await _hostile_impacts()
	await _void_and_reset()
	print("Déplacements et réceptions 0.3.9 · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _backward_steering() -> void:
	for running in [false, true]:
		var forward := await _drive(Vector2(0, -1), running, false)
		var backward := await _drive(Vector2(0, 1), running, false)
		var strafe := await _drive(Vector2(1, 0), running, false)
		_check(absf(backward.z + forward.z * 0.8) < 0.02 and absf(strafe.x + forward.z) < 0.02,
			"Au sol, seul le recul perd 20 %% en %s" % ("course" if running else "marche"))
	var diagonal_forward := await _drive(Vector2(1, -1), true, false)
	var diagonal_backward := await _drive(Vector2(1, 1), true, false)
	_check(absf(diagonal_backward.z + diagonal_forward.z * 0.8) < 0.02
		and absf(diagonal_backward.x - diagonal_forward.x) < 0.02,
		"En diagonale, la composante latérale garde sa vitesse")
	var aerial_forward := await _drive(Vector2(1, -1), true, true)
	var aerial_backward := await _drive(Vector2(1, 1), true, true)
	_check(absf(aerial_backward.z + aerial_forward.z * 0.8) < 0.02
		and absf(aerial_backward.x - aerial_forward.x) < 0.02,
		"En l’air, le recul perd 20 % et la composante latérale garde sa vitesse")
	await _setup(Vector3(0, 20, 0))
	sim.place(player, Vector3(0, 20, 0), Vector3.BACK * 15.0)
	await _frames(1)
	_check(is_equal_approx(player.velocity.z, 15.0), "Le recul sur inertie conserve la vitesse acquise")
	await _frames(1, {"move": Vector2(1, 1), "dash": true})
	_check(absf(player.velocity.x - player.velocity.z) < 0.02 and player.velocity.slide(Vector3.UP).length() > 16.4,
		"Une impulsion de dash en diagonale conserve sa vitesse et sa direction")

func _drive(input: Vector2, running: bool, airborne: bool) -> Vector3:
	const YAW := 0.72
	await _setup(Vector3(0, 24.0 if airborne else 0.03, 0))
	await _frames(50 if airborne else 24, {"move": input, "yaw": YAW, "run": running})
	return player.velocity.rotated(Vector3.UP, -YAW)

func _repulsion() -> void:
	await _setup(Vector3(0, .03, 0))
	await _frames(8)
	var ground := player.position.y
	await _cast(player, 2, Vector3(0,0,-.3))
	var high := ground
	for i in 65:
		await _frames(1)
		high = maxf(high,player.position.y)
	print("Propulsion depuis le sol, gain vertical ",snappedf(high-ground,.01)," m")
	_check(high-ground>6.7 and high-ground<7.3,"Décollage jusqu’au niveau d’un toit")
	await _land()
	_check(player.hp == 100.0 and not player.landing_protected, "Retour de propulsion au sol sans blessure")
	var platform := _box(Vector3(0, 10.0, 10.0), Vector3(3.0, 0.6, 1.7))
	await _setup(Vector3(0, 10.33, 10.4))
	await _cast(player, 2, Vector3(0, 10.3, 9.5))
	_check(player.landing_protected and player.velocity.y > 9.5 and _effect("cast", "Propulsion"),
		"La Répulsion personnelle protège son lanceur au décollage")
	await _land()
	_check(player.position.y < 0.2 and player.hp == 100.0 and not player.landing_protected,
		"Une Répulsion depuis un toit protège de la chute jusqu’au sol")
	platform.free()
	await _setup(Vector3(0, 0.03, 0))
	await _cast(player, 2, player.eye() + Vector3.FORWARD * 20.0)
	_check(not player.landing_protected, "Une Répulsion dans le vide ne donne aucune protection")

func _blink() -> void:
	await _setup(Vector3(0, 11, 0))
	await _cast(player, 0, player.eye() + Vector3.FORWARD * 20.0)
	_check(player.landing_protected and player.position.z < -15.5 and _effect("cast", "Effacement aérien"),
		"Un Effacement réussi dans le vide donne la protection")
	await _land()
	_check(player.hp == 100.0 and not player.landing_protected, "Le premier atterrissage après Effacement ne fait aucun dégât")
	sim.place(player, Vector3(0, 11.0, 0), Vector3.ZERO)
	await _land()
	_check(player.hp < 90.0 and _effect("hit", "Chute"), "La protection ne s’étend pas à une deuxième chute")
	await _setup(Vector3(0, 0.48, 0))
	await _cast(player, 0, player.eye() + Vector3.FORWARD * 20.0)
	await _land()
	_check(player.hp == 100.0 and not player.landing_protected, "Une réception douce consomme aussi la protection")
	await _setup(Vector3(0, 5, 0), Vector3(0, 5, -7))
	await _cast(player, 0, enemy.center())
	_check(not player.landing_protected and not enemy.landing_protected and _effect("cast", "Attraction"),
		"L’attraction d’un combattant ne donne pas de protection")

func _hostile_impacts() -> void:
	await _setup(Vector3(0, 11, 0), Vector3(2, 11, -16))
	await _cast(player, 0, player.eye() + Vector3.FORWARD * 20.0)
	await _cast(enemy, 5, player.center())
	await _land()
	_check(player.hp < 75.0 and player.pin > 0.0 and _effect("hit", "Gravité") and not player.landing_protected,
		"Une Gravité adverse plaque et blesse malgré la protection de chute")
	await _setup(Vector3(0, 11, 0))
	await _cast(player, 0, player.eye() + Vector3.FORWARD * 20.0)
	sim.push(player, Vector3.DOWN * 22.0, enemy.id, 2)
	await _land()
	_check(player.hp < 85.0 and _effect("hit", "Impact") and not player.landing_protected,
		"Les dégâts d’un impact dû à une impulsion adverse restent actifs")

func _void_and_reset() -> void:
	await _setup(Vector3(50, 7, 0))
	await _cast(player, 0, player.eye() + Vector3.FORWARD * 20.0)
	for tick in 160:
		if player.hp <= 0.0:
			break
		await _frames(1)
	_check(player.hp == 0.0 and not player.landing_protected and _effect("kill", "Chute hors de l’arène"),
		"La protection ne sauve pas d’une chute hors de l’arène")
	await _setup(Vector3(0, 10, 0))
	await _cast(player, 0, player.eye() + Vector3.FORWARD * 20.0)
	player.reset_to(Vector3(0, 0.03, 0))
	_check(not player.landing_protected, "Réinitialiser le combattant efface la protection")

func _setup(at: Vector3, other: Vector3 = Vector3(28, 0.03, 28)) -> void:
	sim.start({1: {}, 2: {}}, {1: [0, 2, 5, 7, 13], 2: [0, 2, 5, 7, 13]}, [at, other], [], false)
	player = sim.players[1]
	enemy = sim.players[2]
	events.clear()
	await _frames(4)

func _cast(caster: Fighter, spell: int, point: Vector3) -> void:
	var delta := point - caster.eye()
	await physics_frame
	sim.step(STEP, {caster.id: {"cast": spell, "yaw": atan2(-delta.x, -delta.z),
		"pitch": atan2(delta.y, Vector2(delta.x, delta.z).length())}})

func _frames(count: int, input: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(STEP, {1: input})

func _land() -> void:
	for tick in 160:
		if player.is_on_floor() and not player.suppress_floor:
			return
		await _frames(1)

func _effect(kind: String, message: String) -> bool:
	for event in events:
		if event.kind == kind and event.msg == message:
			return true
	return false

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
