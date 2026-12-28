extends SceneTree

const Sim = preload("res://sim/sim.gd")

var sim: Sim
var arena: Node3D
var wall: StaticBody3D
var events: Array[Dictionary] = []
var failures: PackedStringArray = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	arena = Node3D.new()
	root.add_child(arena)
	_box(Vector3(0, -0.5, 0), Vector3(72, 1, 72))
	wall = _box(Vector3(0, 3.0, -13.1), Vector3(15, 6, 0.3))
	sim = Sim.new()
	arena.add_child(sim)
	sim.fx.connect(func(event: Dictionary) -> void: events.append(event))
	await _movement()
	await _first_three()
	await _regular_spells()
	await _ultimates()
	await _kills_and_training()
	await _pacts()
	if failures.is_empty():
		print("DICTUM simulation : %d vérifications réussies." % checks)
	else:
		for failure in failures:
			printerr("ÉCHEC : ", failure)
		printerr("DICTUM simulation : %d échecs sur %d vérifications." % [failures.size(), checks])
	quit(failures.size())

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var static_body := StaticBody3D.new()
	static_body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	static_body.add_child(collider)
	static_body.position = at
	arena.add_child(static_body)
	return static_body

func _setup(kit: Array, target: Vector3 = Vector3(0, 0.03, -5), cubes: Array = []) -> void:
	sim.start({1: {}, 2: {}}, {1: kit, 2: [0, 1, 2, 9, 13]},
		[Vector3(0, 0.03, 0), target, Vector3(12, 0.03, 7), Vector3(-12, 0.03, -7)],
		cubes, false)
	events.clear()
	await _frames(3)

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for frame in range(count):
		await physics_frame
		sim.step(1.0 / 60.0, inputs)

func _aim(from: Vector3, to: Vector3, spell: int, alt: bool = false) -> Dictionary:
	var delta := to - from
	return {
		"yaw": atan2(-delta.x, -delta.z),
		"pitch": atan2(delta.y, Vector2(delta.x, delta.z).length()),
		"cast": spell, "alt": alt,
	}

func _cast(spell: int, to: Vector3, alt: bool = false, caster: int = 1) -> void:
	var player = sim.players[caster]
	await _frames(1, {caster: _aim(player.eye(), to, spell, alt)})

func _has_effect(kind: String, spell: int, msg: String = "") -> bool:
	for event in events:
		if event.kind == kind and event.spell == spell and (msg.is_empty() or event.msg == msg):
			return true
	return false

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)

func _movement() -> void:
	await _setup([0, 1, 2, 4, 13], Vector3(9, 0.03, -5))
	var player = sim.players[1]
	var step_up := _box(Vector3(0, 0.13, -3.2), Vector3(2.0, 0.26, 1.8))
	await _frames(44, {1: {"move": Vector2(0, -1), "run": true}})
	_expect(player.position.z < -4.5, "Course et franchissement automatique d’une marche de 26 cm")
	step_up.queue_free()
	await _frames(1, {1: {"move": Vector2(0, -1), "crouch": true}})
	_expect(player.crouch and player.slide > 0.0, "Glissade initiée en s’accroupissant après la course")
	await _frames(1, {1: {"move": Vector2(0, -1), "jump": true}})
	var base: float = player.position.y
	await _frames(12, {1: {"move": Vector2(1, 0)}})
	_expect(player.position.y > base + 0.70 and player.velocity.x > 0.0, "Saut et contrôle de la direction en l’air")
	await _frames(1, {1: {"move": Vector2(1, 0), "dash": true}})
	_expect(player.velocity.x > 15.0, "Dash avec projection de vitesse")
	var before: Vector3 = player.position
	await _frames(20, {1: {"punch": true}})
	_expect(player.charge > 0.30 and player.position.x > before.x, "Charge des poings et inertie aérienne")
	await _frames(1)
	_expect(player.charge == 0.0 and _has_effect("punch", -1), "Relâcher le bouton déclenche un coup")

func _first_three() -> void:
	await _setup([0, 1, 2, 4, 13], Vector3(8, 0.03, -8))
	var player = sim.players[1]
	sim.place(player, Vector3(0, 0.025, -8), Vector3.ZERO)
	await _cast(0, Vector3(0, 1.9, -15.0))
	_expect(player.position.z < -11.9 and player.position.z > -13.0 and _has_effect("cast", 0), "Effacement se termine devant le mur")
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -6))
	player = sim.players[1]
	var target = sim.players[2]
	await _cast(0, target.center(), true)
	_expect(target.velocity.z > 8.0 and player.position.z > -0.1, "Effacement alternatif attire un joueur")
	_expect(target.shield > 0.4, "Une forte projection active une résistance temporaire")
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -6))
	player = sim.players[1]
	target = sim.players[2]
	await _cast(1, target.center())
	_expect(target.stun >= 0.60 and target.shield > 1.0 and target.hp < 100.0, "Paralysie applique immobilisation et résistance temporaires")
	var paralyzed: Vector3 = target.position
	await _frames(10, {2: {"move": Vector2(0, -1), "dash": true, "jump": true, "cast": 0}})
	_expect(absf(target.position.z - paralyzed.z) < 0.03 and _has_effect("deny", 0, "Paralysé"), "Paralysie bloque déplacement, saut, dash et incantation")
	player.cd[1] = 0.0
	target.stun = 0.0
	await _cast(1, target.center())
	_expect(target.stun > 0.0 and target.stun < 0.27, "La résistance écourte la Paralysie suivante")
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -10.8))
	player = sim.players[1]
	target = sim.players[2]
	sim.place(player, Vector3(0, 0.025, -6.0), Vector3.ZERO)
	await _cast(2, target.center())
	_expect(target.velocity.z < -12.0 and target.hp < 95.0, "Répulsion déplace et touche sur une onde frontale")
	await _frames(25)
	_expect(_has_effect("hit", 2, "Impact") and target.hp < 75.0, "Projection de Répulsion inflige des dégâts contre le mur")
	await _setup([0, 1, 2, 4, 13], Vector3(9, 0.03, 0), [Vector3(0, 0.45, -5)])
	var cube = sim.props[0]
	await _cast(0, cube.position, true)
	await _frames(6)
	_expect(cube.position.z > -4.6 and cube.linear_velocity.z > 5.0, "Effacement alternatif attire un cube physique")
	var old: Vector3 = cube.position
	await _frames(18)
	_expect(cube.position.distance_to(old) > 0.4, "Le cube conserve de l’inertie après la traction")

func _regular_spells() -> void:
	await _setup([3, 4, 5, 6, 13])
	var source = sim.players[1]
	var target = sim.players[2]
	source.velocity.x = 2.0
	target.velocity.x = -3.0
	var old_target: Vector3 = target.position
	await _cast(3, target.center())
	_expect(source.position.distance_to(old_target) < 0.13 and absf(target.position.z) < 0.10, "Permutation échange les positions")
	_expect(source.velocity.x > 0.0 and target.velocity.x < 0.0, "Permutation conserve les vitesses de chaque joueur")
	await _cast(6, target.center())
	_expect(target.inv > 2.0 and target.up_direction == Vector3.DOWN, "Inversion retourne la gravité sur un joueur")
	await _frames(14)
	_expect(target.position.y > 2.6, "La cible inversée s’élève")
	await _cast(5, target.center())
	_expect(target.inv == 0.0 and target.velocity.y < -10.0, "Gravité désinverse et écrase une cible en l’air")
	await _frames(22)
	_expect(_has_effect("hit", 5, "Impact"), "Chute forcée inflige un impact au sol")
	await _setup([3, 4, 5, 6, 13])
	target = sim.players[2]
	await _cast(6, target.center())
	await _frames(225)
	_expect(target.inv == 0.0 and target.hp > 0.0 and target.velocity.y < 0.0, "Inversion complète en extérieur ramène le joueur vers l’arène")
	await _setup([3, 4, 5, 6, 13], Vector3(8, 0.03, -8), [Vector3(0, 0.4, -5)])
	source = sim.players[1]
	var cube = sim.props[0]
	await _cast(6, cube.position)
	await _frames(14)
	_expect(cube.gravity_scale < 0.0 and cube.position.y > 1.1, "Inversion retourne la gravité du cube")
	await _cast(5, cube.position)
	await _frames(2)
	_expect(cube.gravity_scale > 0.0 and cube.linear_velocity.y < -8.0, "Gravité écrase le cube")
	await _frames(188)
	var old: Vector3 = source.position
	await _frames(52, {1: {"move": Vector2(1, 0), "run": true}})
	await _cast(4, source.eye() + Vector3.FORWARD)
	_expect(old.distance_to(source.position) < 0.25 and source.velocity.length() < 1.0, "Retour retrouve position et vitesse de trois secondes auparavant")
	await _setup([7, 8, 9, 0, 13])
	source = sim.players[1]
	target = sim.players[2]
	await _cast(9, target.eye())
	var target_hp: float = target.hp
	await _cast(1, source.center(), false, 2)
	_expect(target.cd[1] > 0.0 and _has_effect("cast", 9, "Ricochet") and target.hp < target_hp, "Ricochet renvoie une Paralysie vers le lanceur")
	await _setup([7, 8, 9, 0, 13])
	source = sim.players[1]
	target = sim.players[2]
	await _cast(7, target.eye(), true)
	await _cast(0, target.eye())
	_expect(source.anchor > 2.4 and _has_effect("deny", 0, "Déplacement bloqué par Ancrage"), "Ancrage personnel empêche Effacement")
	source.cd[7] = 0.0
	await _cast(7, target.center())
	await _cast(0, target.center(), true)
	_expect(target.anchor > 1.4 and target.velocity.length() < 0.08, "Ancrage peut bloquer la traction d’un adversaire")
	await _cast(8, target.center())
	await _cast(2, source.eye(), false, 2)
	_expect(target.silence > 0.55 and _has_effect("deny", 2, "Sous Silence"), "Silence empêche l’incantation")
	await _setup([0, 4, 10, 11, 13], Vector3(0, 0.03, -5))
	source = sim.players[1]
	target = sim.players[2]
	await _frames(100, {1: {"move": Vector2(1, 0)}})
	await _cast(10, source.eye() + Vector3.FORWARD)
	_expect(sim.snapshot().clones.size() == 1, "Duplication crée un double dans le snapshot")
	var clone_start: Vector3 = sim.snapshot().clones[0].pos
	await _frames(21)
	_expect(sim.snapshot().clones[0].pos.distance_to(clone_start) > 0.75, "Le double rejoue sa trajectoire enregistrée")
	sim.place(source, Vector3(0, 0.03, 1), Vector3.ZERO)
	await _cast(11, target.center())
	_expect(target.hp < 100.0 and absf(target.velocity.z) < 0.3, "Compression peut se centrer sur la cible directement visée")
	source.cd[11] = 0.0
	sim.place(target, Vector3(1.7, 0.03, -5), Vector3.ZERO)
	await _frames(1)
	await _cast(11, Vector3(0, 0.01, -8))
	_expect(target.velocity.z < -4.0 and target.hp < 100.0, "Compression attire les adversaires au point visé")

func _ultimates() -> void:
	for spell in [12, 13, 14]:
		await _setup([0, 1, 2, 4, spell])
		var source = sim.players[1]
		var target = sim.players[2]
		await _cast(spell, Vector3(0, 0.01, -5.0))
		_expect(_has_effect("deny", spell, "Ultime en charge"), "Ultime %d exige une charge pleine" % spell)
		source.ult = 100.0
		await _cast(spell, Vector3(0, 0.01, -5.0))
		_expect(_has_effect("warn", spell) and not _has_effect("cast", spell), "Ultime %d annonce la canalisation" % spell)
		await _frames(68)
		_expect(_has_effect("cast", spell) and source.cd[spell] > 0.0, "Ultime %d libère une zone" % spell)
		if spell == 14:
			var start: Vector3 = target.position
			await _frames(28, {2: {"move": Vector2(1, 0)}})
			_expect(target.position.distance_to(start) > 1.0, "La cible se déplace dans la boucle avant son retour")
			await _frames(50)
			_expect(target.position.distance_to(start) < 0.4 and _has_effect("hit", 14), "Boucle temporelle ramène à la position mémorisée")
		else:
			await _frames(95)
			_expect(_has_effect("hit", spell) and target.hp < 75.0, "Ultime %d affecte les cibles de la zone" % spell)
	await _setup([0, 1, 2, 4, 13])
	var source = sim.players[1]
	var target = sim.players[2]
	source.ult = 100.0
	await _cast(13, Vector3(0, 0.01, -5.0))
	await _cast(1, source.center(), false, 2)
	await _frames(75)
	_expect(not _has_effect("cast", 13) and _has_effect("deny", 13) and source.windup.is_empty()
		and source.ult > 50.0, "Une Paralysie interrompt la préparation d’un ultime")
	_expect(target.ult > 0.0, "Les dégâts infligés chargent l’ultime")

func _kills_and_training() -> void:
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -1.8))
	var target = sim.players[2]
	var more_hp: float = target.hp
	var source = sim.players[1]
	var aim := _aim(source.eye(), target.center(), -1)
	aim.punch = true
	await _frames(55, {1: aim})
	aim.punch = false
	await _frames(1, {1: aim})
	_expect(target.hp < more_hp - 24.0, "La charge maximale applique les dégâts du coup de poing")
	sim.place(target, Vector3(2, -10.2, 0), Vector3.DOWN)
	await _frames(1)
	_expect(target.deaths == 1 and source.kills == 1 and target.respawn > 2.0 and _has_effect("kill", -1), "Une chute crédite le dernier agresseur")
	await _frames(156)
	_expect(target.hp == 100.0 and target.respawn == 0.0 and target.spawn_guard > 0.0, "Réapparition avec PV et protection")
	_expect(sim.private_state(1).cd.size() == 15 and sim.private_state(1).ult > 20.0, "État privé des recharges et de la jauge")
	sim.remove_player(2)
	_expect(not sim.snapshot().players.has(2), "Suppression d’un joueur déconnecté")
	sim.start({1: {}}, {1: [0, 1, 2, 4, 13]}, [Vector3(0, 0.03, 0), Vector3(0, 0.03, -5),
		Vector3(6, 0.03, -5), Vector3(-6, 0.03, -5)], [], true)
	await _frames(62)
	_expect(sim.players[-2].position.distance_to(Vector3(6,0.03,-5)) < 0.2,"Les bots laissent un temps de préparation")
	await _frames(240)
	_expect(sim.snapshot().players.size() == 4 and sim.players.has(-1), "Entraînement ajoute les deux IA et le mannequin")
	_expect(absf(sim.players[-1].position.z + 5.0) < 0.1 and sim.players[-2].position.distance_to(Vector3(6, 0.03, -5)) > 1.0,
		"Le mannequin reste fixe et l’IA se déplace")

func _pacts():
	sim.start({1:{},2:{}},{1:[0,1,2,9,13],2:[1,2,3,7,12]},[Vector3(0,.1,4),Vector3(0,.1,-4)],[],false,{1:2,2:1})
	await _frames(10)
	var x=sim.players[1]
	var y=sim.players[2]
	_expect(y.hp==80.0,"Sacrifice au départ")
	sim.damage(x,20,2,1)
	_expect(x.hp==76.0,"Sacrifice amplifie les dégâts")
	sim.damage(y,10,1,1)
	_expect(y.hp==71.0,"Dernier souffle à pleine santé")
	x.hp=30.0
	sim.damage(y,10,1,1)
	_expect(y.hp==58.0,"Dernier souffle à faible santé")
	x.pact=3
	await _frames(1,{1:{"cast":9}})
	_expect(x.cd[9]<6.0 and x.cd[9]>5.5,"Immobile réduit la recharge")
	await _frames(1,{1:{"pitch":-0.18,"cast":0}})
	_expect(x.position.z<0.,"Effacement rasant le sol")
