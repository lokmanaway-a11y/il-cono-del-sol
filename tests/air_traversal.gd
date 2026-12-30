extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const DT := 1.0 / 60.0

var sim := Sim.new()
var player: Fighter
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(sim)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	await _setup(Vector3(0, 0.03, 0))
	await _double_jump()
	await _setup(Vector3(0, 0.03, 0))
	await _bunny_hops()
	_box(Vector3(-2.2, 6, 0), Vector3(0.4, 12, 8))
	_box(Vector3(2.2, 6, 0), Vector3(0.4, 12, 8))
	await _setup(Vector3(-1.6, 2, 0))
	await _alternate_walls()
	await _setup(Vector3(-1.6, 2, 0))
	await _same_wall()
	print("Parkour aérien · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _setup(at: Vector3) -> void:
	sim.start({1: {}}, {}, [at], [], false)
	player = sim.players[1]
	await _frames(4)

func _double_jump() -> void:
	await _frames(1, {"jump": true})
	await _frames(14)
	_check(player.velocity.y > 0.0 and player.velocity.y < 4.0, "Le premier saut suit la gravité")
	await _frames(1, {"jump": true})
	_check(player.air_jump_used and player.velocity.y > 7.0, "Un second appui relève le personnage en vol")
	await _frames(1, {"jump": true})
	_check(player.velocity.y < Fighter.AIR_JUMP_SPEED, "Un troisième appui ne relance pas le saut")
	await _land()
	await _frames(1, {"jump": true})
	_check(not player.air_jump_used and player.velocity.y > 8.0, "Retoucher le sol réarme le double saut")

func _bunny_hops() -> void:
	var running := {"run": true, "move": Vector2(0, -1)}
	var jumping := running.merged({"jump": true})
	await _frames(25, running)
	await _frames(1, jumping)
	await _land(running)
	await _frames(1, jumping)
	_check(-player.velocity.z > Fighter.RUN_SPEED + 0.4, "Un saut à la réception garde l’élan et ajoute une légère accélération")
	for index in 2:
		await _land(running)
		await _frames(1, jumping)
	_check(-player.velocity.z <= Fighter.RUN_SPEED * Fighter.HOP_SPEED_LIMIT + 0.01,
		"Les sauts consécutifs respectent une vitesse maximale")
	await _land(running)
	await _frames(10, running)
	await _frames(1, jumping)
	_check(-player.velocity.z <= Fighter.RUN_SPEED + 0.05, "Après la fenêtre de réception, le saut reprend la vitesse de course")
	sim.place(player, Vector3(0, 0.62, 0), Vector3(0, -6.0, -Fighter.RUN_SPEED))
	await _frames(1, jumping)
	_check(player.velocity.y < 0.0 and not player.air_jump_used, "Un appui juste avant le sol attend la réception")
	await _frames(7, running)
	_check(player.velocity.y > 7.0 and not player.air_jump_used, "L’appui anticipé déclenche le saut à la réception")

func _alternate_walls() -> void:
	var initial_height := player.position.y
	await _frames(1, {"jump": true, "move": Vector2(-1, 0)})
	_check(player.velocity.x > 8.0 and player.velocity.y > 8.0 and not player.air_jump_used,
		"Le mur gauche donne un rebond distinct du double saut")
	await _frames(23)
	await _frames(1, {"jump": true, "move": Vector2(1, 0)})
	_check(player.velocity.x < -8.0 and player.velocity.y > 8.0 and not player.air_jump_used,
		"Le mur droit donne un nouvel appui")
	await _frames(23)
	await _frames(1, {"jump": true, "move": Vector2(-1, 0)})
	_check(player.velocity.x > 8.0 and player.velocity.y > 8.0 and player.position.y > initial_height + 3.0,
		"Le retour au mur gauche permet de prendre plus de trois mètres")

func _same_wall() -> void:
	await _frames(1, {"jump": true, "move": Vector2(-1, 0)})
	sim.place(player, Vector3(-1.59, 3.0, 0), Vector3.ZERO)
	await _frames(12)
	await _frames(1, {"jump": true, "move": Vector2(-1, 0)})
	_check(player.air_jump_used and absf(player.velocity.x) < 1.5,
		"La même façade autorise seulement l’appui dans l’air restant")
	await _frames(1, {"jump": true, "move": Vector2(-1, 0)})
	_check(player.velocity.y < Fighter.AIR_JUMP_SPEED and absf(player.velocity.x) < 2.0,
		"La même façade ne recharge ni le rebond ni le double saut")

func _land(input: Dictionary = {}) -> void:
	for tick in 100:
		if player.is_on_floor():
			return
		await _frames(1, input)

func _frames(count: int, input: Dictionary = {}) -> void:
	for index in count:
		await physics_frame
		sim.step(DT, {1: input})

func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	root.add_child(body)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : " + label)
