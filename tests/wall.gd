extends SceneTree

const Sim := preload("res://sim/sim.gd")
const Fighter := preload("res://sim/fighter.gd")
const Actor := preload("res://art/actor.gd")
const FORWARD := {"move": Vector2(0, -1), "climb": true}
const RIGHT := {"move": Vector2(1, 0), "climb": true}
const LEFT := {"move": Vector2(-1, 0), "climb": true}
const BOUNCE := {"move": Vector2(1, 0), "climb": true, "jump": true}
const STEP := 1.0 / 60.0

var arena := Node3D.new()
var sim := Sim.new()
var player: Fighter
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(arena)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_box(Vector3(0, 5, -2), Vector3(30, 10, 2))
	arena.add_child(sim)
	await _setup()
	await _run_along_wall()
	await _bounce_and_interrupt()
	await _climb_wall()
	await _climb_ledge()
	await _climb_under_ceiling()
	await _setup()
	var diagonal={"move":Vector2(1,-1).normalized(),"climb":true,"jump":true}
	await _frames(1,diagonal)
	diagonal.jump=false
	await _frames(3,diagonal)
	_expect(player.wall_mode==Fighter.WallMode.RUN and player.velocity.x>5., "Le saut diagonal part le long du mur")
	_box(Vector3(0,4,5),Vector3(.16,8,.2))
	await _setup(Vector3(0,.03,5.51))
	await _frames(10,FORWARD)
	_expect(player.wall_mode==Fighter.WallMode.NONE and player.position.y<.1, "Un poteau étroit ne donne pas de prise")
	print("Il Cono del Sol · Murs : %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _setup(at: Vector3 = Vector3(0, 0.03, -0.58)) -> void:
	sim.start({1: {}, 2: {}}, {1: [0, 1, 4, 5, 13], 2: [0, 1, 4, 5, 13]},
		[at, Vector3(18, 0.03, 3)], [], false)
	player = sim.players[1]
	await _frames(3)

func _run_along_wall() -> void:
	await _frames(1, BOUNCE)
	await _frames(1, RIGHT)
	var state: Dictionary = sim.snapshot().players[1]
	_expect(state.wall_mode == Fighter.WallMode.RUN and state.wall_normal.is_equal_approx(Vector3.BACK),
		"Le saut parallèle engage une course sur la façade")
	var avatar := Actor.new()
	arena.add_child(avatar)
	avatar.build(1)
	avatar.pose(state, STEP)
	_expect(avatar.motion.current == "WallRun_L_Loop", "La course engage le pied gauche contre la façade")
	avatar.queue_free()
	var start := player.position
	for tick in 56:
		await _frames(1, RIGHT)
		_expect(player.wall_mode == Fighter.WallMode.RUN, "La course persiste jusqu’au pas %d sur 56" % tick)
	_expect(player.position.x - start.x > 5.9 and absf(player.position.y - start.y) < 0.55
		and player.position.z >= -0.7 and player.position.z < -0.58,
		"La course suit le mur à hauteur presque constante, sans pénétrer la façade")
	await _frames(4, RIGHT)
	_expect(player.wall_mode == Fighter.WallMode.NONE, "La course latérale s’arrête après environ une seconde")
	await _frames(45, RIGHT)
	_expect(player.wall_mode == Fighter.WallMode.NONE and player.is_on_floor(),
		"Maintenir Espace après la course n’amorce pas un nouveau départ")

func _bounce_and_interrupt() -> void:
	await _setup()
	await _frames(1, {"move": Vector2(-1, 0), "climb": true, "jump": true})
	await _frames(14, LEFT)
	_expect(player.wall_mode == Fighter.WallMode.RUN and player.velocity.x < -6.0,
		"La course latérale fonctionne dans les deux sens")
	await _frames(3, {"move": Vector2(-1, 0)})
	_expect(player.wall_mode == Fighter.WallMode.NONE, "Relâcher Espace détache du mur")
	await _frames(1, {"move": Vector2(-1, 0), "climb": true, "jump": true})
	_expect(player.velocity.z > 6.0 and player.velocity.y > 7.0 and player.velocity.x < -6.0,
		"Rappuyer sur Espace rebondit vers l’extérieur en conservant la vitesse latérale")
	await _frames(42, FORWARD)
	_expect(player.wall_mode == Fighter.WallMode.NONE, "Le rebond ne recharge pas l’escalade en vol")
	await _setup()
	await _frames(1, BOUNCE)
	await _frames(12, RIGHT)
	player.spawn_guard = 0.0
	_expect(sim.push(player, Vector3.BACK * 15, 2, 2) and player.wall_mode == Fighter.WallMode.NONE,
		"Répulsion interrompt la course murale")
	await _frames(1, RIGHT)
	_expect(player.velocity.z > 10.0, "La course murale cède la place à l’élan de Répulsion")

func _climb_wall() -> void:
	await _setup()
	await _frames(12, {"move": Vector2(0, -1)})
	_expect(player.position.y < 0.1 and player.wall_mode == Fighter.WallMode.NONE,
		"Avancer contre la façade sans Espace ne fait pas monter")
	var start := player.position.y
	await _frames(12, FORWARD)
	var state: Dictionary = sim.snapshot().players[1]
	_expect(state.wall_mode == Fighter.WallMode.CLIMB and player.position.y > start + 0.8,
		"Espace et une direction vers le mur engagent l’escalade verticale")
	var avatar := Actor.new()
	arena.add_child(avatar)
	avatar.build(1)
	avatar.pose(state, STEP)
	_expect(avatar.motion.current == "Climb_Up_Loop", "L’escalade utilise la boucle verticale")
	avatar.queue_free()
	var peak := player.position.y
	for tick in 85:
		await _frames(1, FORWARD)
		peak = maxf(peak, player.position.y)
	_expect(peak >= start + 2.96 and peak <= start + 3.04, "La montée verticale est plafonnée à trois mètres")
	_expect(player.is_on_floor() and player.wall_mode == Fighter.WallMode.NONE,
		"Sur une grande façade, maintenir Espace ne permet pas de repartir sans nouvel appui")

func _climb_ledge() -> void:
	var ledge := _box(Vector3(0, 2.35, 7), Vector3(8, 4.7, 4))
	await _setup(Vector3(0, 0.03, 10))
	var saw_climb := false
	var saw_mantle := false
	for tick in 85:
		await _frames(1, FORWARD)
		saw_climb = saw_climb or player.wall_mode == Fighter.WallMode.CLIMB
		saw_mantle = saw_mantle or player.mantle > 0.0
	_expect(saw_climb and saw_mantle and player.is_on_floor() and absf(player.position.y - 4.7) < 0.08,
		"L’escalade rejoint un rebord de 4,7 m et débouche sur le toit")
	ledge.queue_free()

func _climb_under_ceiling() -> void:
	var ceiling := _box(Vector3(0, 3.1, 0), Vector3(4, 0.2, 2))
	await _setup()
	var peak := player.position.y
	for tick in 85:
		await _frames(1, FORWARD)
		peak = maxf(peak, player.position.y)
	_expect(peak > 0.9 and peak + Fighter.STAND <= 3.01 and player.is_on_floor(),
		"La capsule s’arrête sous le plafond puis retombe")
	ceiling.queue_free()

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	arena.add_child(body)
	return body

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(STEP, {1: inputs})

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : ", label)
