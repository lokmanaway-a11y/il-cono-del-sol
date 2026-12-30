extends SceneTree

const Sim = preload("res://sim/sim.gd")
const Spells = preload("res://sim/spells.gd")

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
	await _parkour()
	await _first_three()
	await _wall_pins()
	await _celestial_repulsion()
	await _regular_spells()
	await _gravity_and_rewind()
	await _skillshots()
	await _tusk()
	await _ultimates()
	await _kills_and_training()
	await _training_powers()
	await _empty_pull()
	if failures.is_empty():
		print("Il Cono del Sol · Simulation : %d vérifications réussies." % checks)
	else:
		for failure in failures:
			printerr("ÉCHEC : ", failure)
		printerr("Il Cono del Sol · Simulation : %d échecs sur %d vérifications." % [failures.size(), checks])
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

func _parkour() -> void:
	var roof := _box(Vector3(0.5, 1.225, -2.8), Vector3(5, 2.45, 4))
	var opposite := _box(Vector3(11.9, 1.225, -2.8), Vector3(5, 2.45, 4))
	await _setup([0, 1, 4, 5, 13], Vector3(15, 0.03, -5))
	var player = sim.players[1]
	const FORWARD_RUN := {1: {"move": Vector2(0, -1), "run": true}}
	const CLIMB_RUN := {1: {"move": Vector2(0, -1), "run": true, "climb": true}}
	await _frames(18, FORWARD_RUN)
	var stopped: Vector3 = player.position
	_expect(stopped.y < 0.15 and stopped.z > -0.75, "Courir seul s’arrête devant une façade")
	await _frames(4, CLIMB_RUN)
	_expect(sim.snapshot().players[1].mantle > 0.0 and player.position.y > stopped.y,
		"Maintenir saut et avance engage le franchissement")
	await _frames(30, CLIMB_RUN)
	_expect(absf(player.position.y - 2.45) < 0.12 and player.position.z < -1.1 and player.mantle == 0.0,
		"Le joueur grimpe sur un rebord de 2,45 m")
	sim.place(player, Vector3(0.5, 2.48, -2.8), Vector3.ZERO)
	await _frames(4)
	const SIDE_RUN := {1: {"move": Vector2(1, 0), "run": true}}
	await _frames(20, SIDE_RUN)
	var from: Vector3 = player.position
	await _frames(1, {1: {"move": Vector2(1, 0), "run": true, "jump": true}})
	await _frames(21, SIDE_RUN)
	_expect(player.position.y > from.y + 1.45, "Le saut de toit en sprint s’élève d’environ 1,6 m")
	await _frames(26, SIDE_RUN)
	_expect(player.is_on_floor() and player.position.x >= 9.4 and absf(player.position.y - 2.45) < 0.12,
		"Un saut en sprint franchit les 6,4 m entre les toits")
	var ceiling := _box(Vector3(0.5, 4.1, -2.8), Vector3(5, 0.6, 4))
	sim.place(player, Vector3(0, 0.03, 0), Vector3.ZERO)
	await _frames(60, CLIMB_RUN)
	_expect(player.position.y < 0.15 and player.position.z > -0.7 and player.mantle == 0.0,
		"Le plafond trop bas bloque le franchissement sans traversée")
	ceiling.queue_free()
	roof.queue_free()
	opposite.queue_free()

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
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -15))
	var player = sim.players[1]
	var target = sim.players[2]
	await _cast(0, target.center())
	_expect(absf(player.position.z) < 0.01 and target.position.z < -14.9 and player.cd[0] > 0.0,
		"Effacement tiré contre un mur ne déplace personne et paie la recharge")
	_expect(_has_effect("miss", 0, "Obstacle") and not _has_effect("cast", 0) and not _has_effect("deny", 0),
		"Effacement signale l’obstacle comme un tir manqué")
	await _setup([0, 1, 2, 4, 13], Vector3(9, 0.03, -16))
	player = sim.players[1]
	target = sim.players[2]
	sim.place(player, Vector3(9, 0.03, 0), Vector3.ZERO)
	await _cast(0, target.center())
	_expect(is_equal_approx(target.position.z, -Spells.PULL_STOP) and absf(player.position.z) < 0.01,
		"Effacement déplace instantanément sa cible de 16 m à portée des poings")
	_expect(is_equal_approx(target.stun, Spells.PULL_STUN) and target.shield > 1.0 and target.velocity == Vector3.ZERO,
		"Effacement coupe l’élan et étourdit pendant 0,8 s")
	_expect(_has_effect("cast", 0, "Attraction") and events.back().target == target.id and events.back().b.z < -15.6,
		"Le point d’impact d’Effacement précède l’attraction")
	player.cd[0] = 0.0
	target.stun = 0.0
	sim.place(target, Vector3(9, 0.03, -6), Vector3.ZERO)
	await _cast(0, target.center())
	_expect(target.stun > 0.25 and target.stun < 0.29, "La résistance écourte l’étourdissement d’Effacement")
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -7))
	player = sim.players[1]
	target = sim.players[2]
	var barrier := _box(Vector3(0, 0.25, -3.4), Vector3(2, 0.5, 0.05))
	await _frames(1)
	await _cast(0, target.center())
	_expect(_has_effect("cast", 0) and target.position.z < -3.72 and target.position.z > -4.1,
		"La capsule attirée s’arrête contre le muret franchi par le rayon")
	barrier.queue_free()
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -7))
	player = sim.players[1]
	target = sim.players[2]
	await _cast(9, player.center(), false, 2)
	await _cast(0, target.center())
	_expect(_has_effect("cast", 9, "Ricochet") and target.position.z < -6.9 and player.position.z < -5.3
		and player.stun > 0.77, "Ricochet transforme le lanceur d’Effacement en cible de l’attraction")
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
	await _cast(0, cube.position)
	await _frames(6)
	_expect(cube.position.z > -4.6 and cube.linear_velocity.z > 5.0, "Effacement attire un cube physique")
	var old: Vector3 = cube.position
	await _frames(18)
	_expect(cube.position.distance_to(old) > 0.4, "Le cube conserve de l’inertie après la traction")

func _wall_pins() -> void:
	var kit := [0, 1, 2, 5, 13]
	var start := Vector3(0, .03, -10.8)
	var caster := Vector3(0, .03, -6.0)
	await _setup(kit, start)
	var victim = sim.players[2]
	sim.place(sim.players[1], caster, Vector3.ZERO)
	await _cast(2, victim.center())
	_expect(victim.pin == 0., "Pas de plaquage au lancement")
	await _frames(10)
	var position: Vector3 = victim.position
	var life: float = victim.hp
	_expect(victim.pin > .89 and victim.pin_normal.is_equal_approx(Vector3.BACK) and position.y>.2,
		"Répulsion plaque à la hauteur du choc contre la paroi")
	await _frames(29,{2:{"move":Vector2.RIGHT,"jump":true,"dash":true,"climb":true,"punch":true,"cast":0}})
	_expect(victim.position.is_equal_approx(position) and victim.velocity.is_zero_approx() and not victim.charging
		and _has_effect("deny",0,"Plaqué au mur") and victim.hp==life,"Au mur, pas de dash, de saut, de sort, de poing ou de deuxième impact")
	_expect(events.filter(func(e):return e.kind=="impact" and e.msg=="Plaqué au mur").size()==1,"Un seul effet mural")
	await _frames(48)
	_expect(victim.pin_normal==Vector3.ZERO and victim.pin==0. and victim.position.y < .10,"Décrochage puis retour au sol")
	await _setup(kit,start)
	victim=sim.players[2]
	sim.place(sim.players[1],caster,Vector3.ZERO)
	victim.shield=1.5
	await _cast(2,victim.center())
	await _frames(14)
	_expect(victim.pin>.22 and victim.pin<=.34,"La résistance antérieure écourte le plaquage mural")
	await _setup(kit,start)
	victim=sim.players[2]
	sim.place(sim.players[1],caster,Vector3.ZERO)
	victim.anchor=1.5
	await _cast(2,victim.center())
	await _frames(18)
	_expect(victim.pin==0. and absf(victim.position.z-start.z)<.01,"Ancrage empêche le plaquage")
	await _setup(kit,start)
	victim=sim.players[2]
	sim.place(sim.players[1],caster,Vector3.ZERO)
	victim.hp=19.
	await _cast(2,victim.center())
	await _frames(15)
	_expect(victim.respawn>0. and victim.pin==0. and victim.pin_normal==Vector3.ZERO and sim.players[1].kills==1,
		"Un impact létal crédite le lanceur sans suspendre le joueur mort")
	await _setup(kit,start)
	victim=sim.players[2]
	sim.push(victim,Vector3.FORWARD*18.,1,-1)
	await _frames(12)
	_expect(victim.hp<100. and victim.pin==0.,"Les coups de poing ne déclenchent pas le plaquage")
	await _setup(kit,Vector3(0,.03,-12.5))
	victim=sim.players[2]
	sim.repel(victim,Vector3(17,0,-1.7),1)
	await _frames(8)
	_expect(victim.pin==0.,"Un contact rasant laisse glisser le long de la façade")
	await _setup(kit,Vector3(0,4,-4))
	victim=sim.players[2]
	sim.repel(victim,Vector3.DOWN*16.,1)
	await _frames(18)
	_expect(victim.hp<100. and victim.pin==0.,"Répulsion ne prend pas le sol pour un mur")
	await _setup(kit,start)
	victim=sim.players[2]
	sim.place(sim.players[1],caster,Vector3.ZERO)
	await _cast(2,victim.center())
	await _frames(10)
	wall.collision_layer=0
	await _frames(3)
	_expect(victim.pin==0. and victim.velocity.y<0.,"Le joueur tombe dès que son support se brise")
	wall.collision_layer=1
	await _setup(kit,start)
	victim=sim.players[2]
	sim.place(sim.players[1],caster,Vector3.ZERO)
	await _cast(2,victim.center())
	await _frames(10)
	victim.start_gravity(1)
	await _frames(6)
	_expect(victim.pin>0. and victim.pin_normal==Vector3.ZERO and _has_effect("impact",5,"Plaqué au sol"),
		"Gravité fait décrocher la cible et reprend le plaquage au sol")

func _celestial_repulsion() -> void:
	const SPELL := Spells.CELESTIAL
	var kit := [0, 2, 4, SPELL, Spells.PALM]
	var obstacle := _box(Vector3(2, 1.5, 2), Vector3(0.4, 3, 1.6))
	var spawns := [Vector3(0, .03, 0), Vector3(0, .03, 3), Vector3(0, .03, -10), Vector3(4, .03, 4),
		Vector3(16.2, .03, 0), Vector3(-3, .03, -4), Vector3(14.9, .03, 0), Vector3(-4, .03, 5)]
	var props := [Vector3(-3, .45, 1.5), Vector3(5, .45, 4.7)]
	sim.start({1: {}, 2: {}, 3: {}, 4: {}, 5: {}, 6: {}, 7: {}, 8: {}}, {1: kit}, spawns, props, false)
	sim.teams = {1: 1, 2: 2, 3: 2, 4: 2, 5: 2, 6: 1, 7: 2, 8: 2}
	sim.players[8].spawn_guard = 1.0
	events.clear()
	await _frames(3)
	var source = sim.players[1]
	await _cast(SPELL, Vector3(0, 1, -6))
	var cast := events.filter(func(e): return e.spell == SPELL and e.kind == "cast")
	_expect(cast.size() == 1 and cast[0].a == source.center() and cast[0].a == cast[0].b \
		and cast[0].value == .5 and source.cd[SPELL] == 13.0 and source.ult == 0.,
		"L’onde céleste part du centre et déclenche la recharge classique de 13 s")
	sim.place(source, Vector3(8, .03, 5), Vector3.ZERO)
	await _frames(5)
	_expect(sim.players[2].hp == 100.0 and sim.players[3].hp == 100.0,
		"Une cible reste intacte avant l’arrivée de l’onde")
	await _frames(2)
	_expect(sim.players[2].hp == 85.0 and sim.players[2].velocity.z > 24.0 and sim.players[3].hp == 100.0,
		"L’onde touche d’abord derrière le lanceur et conserve son centre initial")
	await _frames(14)
	_expect(sim.players[3].hp == 85.0 and sim.players[3].velocity.z < -20.0 and sim.players[7].hp == 100.0,
		"L’onde s’étend progressivement dans la direction opposée")
	await _frames(9)
	_expect(sim.players[7].hp == 85.0 and sim.players[5].hp == 100.0 and sim.combat.zones.is_empty(),
		"Le front atteint 15 m en 0,5 s et s’arrête à sa portée")
	await _frames(10)
	var contacts := events.filter(func(e): return e.spell == SPELL and e.kind == "impact" and e.msg == "Répulsion céleste")
	var objects := events.filter(func(e): return e.spell == SPELL and e.kind == "impact" and e.msg == "Objet")
	_expect(contacts.size() == 3 and objects.size() == 1 and sim.props[0].attack_spell == SPELL \
		and sim.props[0].position.distance_to(props[0]) > 1.0 and sim.props[1].attack_spell == -1,
		"Chaque cible et objet visible reçoit une impulsion unique, derrière le mur les objets restent abrités")
	_expect(source.hp == 100.0 and source.shield == 0.0 and sim.players[4].hp == 100.0 \
		and sim.players[6].hp == 100.0 and sim.players[8].hp == 100.0,
		"L’onde laisse intacts le lanceur, ses alliés, les cibles abritées et les réapparitions protégées")
	sim.teams.clear()
	obstacle.free()
	await _setup(kit, Vector3(0, .03, -10.8))
	source = sim.players[1]
	var victim = sim.players[2]
	sim.place(source, Vector3(0, .03, -6), Vector3.ZERO)
	await _cast(SPELL, victim.center())
	await _frames(22)
	_expect(victim.hp < 85.0 and victim.pin > 0.8 and victim.pin_normal.is_equal_approx(Vector3.BACK) \
		and _has_effect("hit", SPELL, "Impact") and _has_effect("impact", SPELL, "Plaqué au mur"),
		"Le choc céleste ajoute des dégâts et réutilise le plaquage mural avec son propre identifiant")
	await _setup(kit, Vector3(0, .03, -10.8))
	victim = sim.players[2]
	victim.anchor = 1.5
	sim.place(sim.players[1], Vector3(0, .03, -6), Vector3.ZERO)
	await _cast(SPELL, victim.center())
	await _frames(22)
	_expect(victim.hp == 85.0 and victim.pin == 0.0 and is_equal_approx(victim.position.z, -10.8),
		"Ancrage bloque l’impulsion et le plaquage en conservant les dégâts directs")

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
	await _setup([3, 4, 5, 6, 13], Vector3(0, 0.03, -2.0))
	source = sim.players[1]
	target = sim.players[2]
	await _cast(6, target.center())
	_expect(_has_effect("shot", 6) and target.inv == 0.0, "Inversion doit voyager avant de retourner la gravité")
	await _frames(5)
	_expect(target.inv > 2.0 and target.up_direction == Vector3.DOWN, "Le projectile d’Inversion retourne la gravité sur un joueur")
	await _frames(20)
	_expect(target.position.y > 2.6, "La cible inversée s’élève")
	var travel: float = source.eye().distance_to(target.center()) / Spells.SPEED[5]
	await _cast(5, target.center() + target.velocity * travel)
	await _frames(10)
	_expect(target.inv == 0.0 and target.velocity.y < -10.0, "Le projectile de Gravité désinverse et écrase une cible en l’air")
	await _frames(22)
	_expect(_has_effect("hit", 5, "Gravité") and _has_effect("impact", 5, "Plaqué au sol"),
		"La chute forcée signale ses dégâts et le plaquage à l’impact")
	await _setup([3, 4, 5, 6, 13])
	target = sim.players[2]
	await _cast(6, target.center())
	await _frames(225)
	_expect(target.inv == 0.0 and target.hp > 0.0 and target.velocity.y < 0.0, "Inversion complète en extérieur ramène le joueur vers l’arène")
	await _setup([3, 4, 5, 6, 13], Vector3(8, 0.03, -8), [Vector3(0, 0.4, -5)])
	source = sim.players[1]
	var cube = sim.props[0]
	await _cast(6, cube.position)
	await _frames(27)
	_expect(cube.gravity_scale < 0.0 and cube.position.y > 1.1, "Inversion retourne la gravité du cube")
	travel = source.eye().distance_to(cube.position) / Spells.SPEED[5]
	await _cast(5, cube.position + cube.linear_velocity * travel + Vector3.UP * 4.9 * travel * travel)
	await _frames(11)
	_expect(cube.gravity_scale > 0.0 and cube.linear_velocity.y < -8.0, "Gravité écrase le cube")
	await _frames(188)
	var old: Vector3 = source.position
	await _frames(52, {1: {"move": Vector2(1, 0), "run": true}})
	await _cast(4, source.eye() + Vector3.FORWARD)
	await _frames(45)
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
	await _cast(0, target.center())
	_expect(source.anchor > 2.4 and target.position.z > -1.6 and _has_effect("cast", 0),
		"Ancrage personnel laisse le lanceur attirer une cible")
	await _setup([7, 8, 9, 0, 13])
	source = sim.players[1]
	target = sim.players[2]
	await _cast(7, target.center())
	await _cast(0, target.center())
	_expect(target.anchor > 1.4 and target.position.z < -4.9 and _has_effect("miss", 0, "Cible ancrée"),
		"Ancrage bloque l’attraction sur un adversaire et Effacement passe en recharge")
	await _cast(8, target.center())
	await _frames(8)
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
	_expect(target.hp < 100.0 and target.velocity.z > 0.0, "Compression se centre au point précis touché par le rayon")
	source.cd[11] = 0.0
	sim.place(target, Vector3(1.7, 0.03, -5), Vector3.ZERO)
	await _frames(1)
	await _cast(11, Vector3(0, 0.01, -8))
	_expect(target.velocity.z < -4.0 and target.hp < 100.0, "Compression attire les adversaires au point visé")

func _gravity_and_rewind() -> void:
	await _setup([4, 5, 7, 13], Vector3(0, 0.03, -2.0))
	var source = sim.players[1]
	var target = sim.players[2]
	sim.place(target, Vector3(0, 4.5, -2.0), Vector3(0, 6, 0))
	var travel: float = source.eye().distance_to(target.center()) / Spells.SPEED[5]
	await _cast(5, target.center() + target.velocity * travel)
	await _frames(9)
	_expect(target.gravity_pending and target.velocity.y <= -20.0 and target.hp == 100.0,
		"Gravité annule la montée dès le contact et attend le sol pour infliger des dégâts")
	await _frames(17)
	var pinned: Vector3 = target.position
	var hp_after_drop: float = target.hp
	_expect(hp_after_drop < 76.0 and hp_after_drop >= 50.0 and sim.snapshot().players[2].pin > 0.8,
		"La hauteur ajoute des dégâts à l’impact et le joueur est plaqué au sol")
	await _frames(25, {2: {"move": Vector2(1, 0), "jump": true, "dash": true, "cast": 0}})
	_expect(target.hp == hp_after_drop and target.position.distance_to(pinned) < 0.05
		and _has_effect("deny", 0, "Plaqué au sol"), "Un impact unique et aucune action pendant le plaquage")
	source.cd[5] = 0.0
	await _frames(35)
	await _cast(5, target.center())
	await _frames(5)
	_expect(is_equal_approx(target.hp, hp_after_drop - 24.0) and target.pin > 0.2 and target.pin <= 0.34,
		"Gravité au sol inflige 24 dégâts et la résistance raccourcit le deuxième plaquage")
	await _frames(30)
	await _cast(7, target.center())
	source.cd[5] = 0.0
	await _cast(5, target.center())
	await _frames(6)
	_expect(target.pin == 0.0 and is_equal_approx(target.hp, hp_after_drop - 24.0)
		and _has_effect("miss", 5, "Cible ancrée"), "Ancrage bloque Gravité")

	await _setup([0, 4, 5, 13], Vector3(0, 0.03, -5))
	source = sim.players[1]
	await _frames(18, {1: {"move": Vector2(1, 0), "run": true}})
	var older_position: Vector3 = source.position
	var older_velocity: Vector3 = source.velocity
	await _frames(160)
	await _frames(20, {1: {"move": Vector2(1, 0), "run": true}})
	source.hp = 63.0
	var cast_position: Vector3 = source.position
	await _cast(4, source.eye() + Vector3.FORWARD)
	_expect(source.position.distance_to(cast_position) < 0.2 and source.rewind == 0.75
		and _has_effect("cast", 4), "Retour commence par un trajet de 0,75 s")
	await _frames(4, {1: {"cast": 0}})
	_expect(source.position.x < cast_position.x - 0.25 and source.position.x > older_position.x + 0.25
		and _has_effect("deny", 0, "Retour en cours"), "Retour traverse des positions intermédiaires et bloque les actions")
	await _frames(41)
	_expect(source.position.distance_to(older_position) < 0.25 and source.velocity.distance_to(older_velocity) < 0.8
		and source.hp == 63.0 and source.rewind == 0.0, "Retour rétablit position et élan sans rendre de PV")

	await _setup([4, 5, 13])
	source = sim.players[1]
	await _frames(185)
	await _frames(40, {1: {"move": Vector2(1, 0), "run": true}})
	var obstacle := _box(Vector3(2.5, 1.5, 0), Vector3(0.3, 3.0, 3.0))
	await _cast(4, source.eye() + Vector3.FORWARD)
	await _frames(46)
	_expect(source.position.x > 2.98 and source.position.x < 3.2 and source.rewind == 0.0,
		"Retour s’arrête devant un obstacle apparu sur sa trajectoire")
	obstacle.queue_free()

func _skillshots() -> void:
	var perch := _box(Vector3(5, 0.75, -7), Vector3(2, 1.5, 2))
	await _setup([0, 1, 2, 3, 13], Vector3(5, 1.53, -7))
	var crouched = sim.players[1]
	var elevated = sim.players[2]
	await _frames(1, {1: {"crouch": true}})
	var raised_aim := _aim(crouched.eye(), elevated.center(), 0)
	raised_aim.crouch = true
	await _frames(1, {1: raised_aim})
	_expect(_has_effect("cast", 0, "Attraction") and elevated.stun == Spells.PULL_STUN,
		"Effacement suit les deux angles de visée d’un joueur accroupi vers une cible en hauteur")
	perch.queue_free()
	await _setup([0, 1, 2, 3, 13], Vector3(0, 0.03, -6))
	var source = sim.players[1]
	var target = sim.players[2]
	for spell in [0, 1, 2, 3]:
		await _cast(spell, source.eye() + Vector3.RIGHT * 10.0)
		_expect(_has_effect("miss", spell) and source.cd[spell] > 0.0 and not _has_effect("cast", spell)
			and not _has_effect("deny", spell), "Le pouvoir %d peut partir dans le vide" % spell)
	_expect(target.hp == 100.0 and target.stun == 0.0, "Les tirs dans le vide n’affectent aucun adversaire")
	source.cd[0] = 0.0
	await _cast(0, target.center() + Vector3.RIGHT * 0.55)
	_expect(target.position.z < -5.9 and _has_effect("miss", 0, "Tir manqué"),
		"Effacement manque en dehors de la capsule et n’attire pas la cible")
	source.cd[1] = 0.0
	await _cast(1, target.center() + Vector3.RIGHT * 0.55)
	_expect(target.hp == 100.0 and _has_effect("miss", 1, "Tir manqué"),
		"Paralysie peut frôler le joueur sans correction de la visée")
	await _setup([5, 6, 7, 8, 13], Vector3(0, 0.03, -10))
	source = sim.players[1]
	target = sim.players[2]
	for spell in [5, 6, 8]:
		await _cast(spell, source.eye() + Vector3.RIGHT * 10.0)
		var launch: Dictionary = events.back()
		_expect(launch.kind == "shot" and launch.spell == spell and launch.value == Spells.SPEED[spell]
			and is_equal_approx(launch.a.distance_to(launch.b), float(Spells.RANGE[spell]))
			and source.cd[spell] > 0.0, "Le projectile %d indique sa vitesse et sa portée au départ" % spell)
	await _frames(55)
	for spell in [5, 6, 8]:
		_expect(_has_effect("miss", spell, "Tir manqué") and not _has_effect("impact", spell)
			and not _has_effect("cast", spell), "Le projectile %d s’éteint à sa portée sans impact" % spell)
	await _cast(7, source.eye() + Vector3.RIGHT * 10.0)
	_expect(_has_effect("cast", 7) and source.anchor > 2.5, "Ancrage s’applique au lanceur en l’absence de cible")
	await _setup([5, 6, 7, 8, 13], Vector3(0, 0.03, -10))
	source = sim.players[1]
	target = sim.players[2]
	await _cast(5, target.center())
	await _frames(44, {2: {"move": Vector2(1, 0), "run": true}})
	_expect(target.hp == 100.0 and _has_effect("miss", 5), "Un adversaire peut esquiver un projectile en vol")
	await _setup([5, 6, 7, 8, 13], Vector3(2, 0.03, -9))
	source = sim.players[1]
	target = sim.players[2]
	await _cast(5, Vector3(0, 0.89, -9))
	await _frames(4)
	sim.place(target, Vector3(0, 0.03, -9), Vector3.ZERO)
	await _frames(14)
	_expect(is_equal_approx(target.hp, 76.0) and _has_effect("impact", 5) and events.back().target == target.id,
		"Un adversaire qui entre dans la trajectoire après le tir est touché")
	await _setup([5, 6, 7, 8, 13], Vector3(0, 0.03, -8))
	source = sim.players[1]
	target = sim.players[2]
	var panel := _box(Vector3(0, 1.0, -3.08), Vector3(2, 2, 0.025))
	await _frames(1)
	await _cast(8, target.center())
	await _frames(9)
	_expect(target.silence == 0.0 and _has_effect("miss", 8, "Obstacle") and not _has_effect("impact", 8)
		and absf(events.back().b.z + 3.0675) < 0.02, "Le projectile rapide ne traverse pas un obstacle mince")
	panel.queue_free()
	await _setup([5, 6, 7, 8, 13], Vector3(6, 0.03, -5), [Vector3(-0.62, 1.65, -2.72)])
	source = sim.players[1]
	var cube = sim.props[0]
	await _cast(5, source.eye() + Vector3.FORWARD)
	await _frames(4)
	cube.linear_velocity = Vector3(74, 0, 0)
	await _frames(1)
	_expect(cube.position.x > 0.5 and _has_effect("impact", 5),
		"Un cube qui traverse entièrement le rayon entre deux pas intercepte le projectile")
	await _setup([5, 6, 7, 8, 13], Vector3(0, 0.03, -5))
	source = sim.players[1]
	target = sim.players[2]
	await _frames(30)
	var dummy_at: Vector3 = target.center()
	_expect(sim.add_clone(target), "Duplication prépare un double que le projectile peut atteindre")
	sim.place(target, Vector3(4, 0.03, -5), Vector3.ZERO)
	await _cast(6, dummy_at)
	await _frames(13)
	_expect(sim.clones.is_empty() and target.inv == 0.0 and _has_effect("impact", 6)
		and _has_effect("hit", 6, "Le double se dissipe"), "Un projectile peut toucher et dissiper un double")
	await _setup([5, 6, 7, 8, 13], Vector3(0, 0.03, -5))
	source = sim.players[1]
	target = sim.players[2]
	await _cast(9, source.center(), false, 2)
	await _cast(8, target.center())
	await _frames(8)
	_expect(source.silence > 2.0 and target.silence == 0.0 and _has_effect("impact", 8)
		and _has_effect("cast", 9, "Ricochet"), "Ricochet s’applique au moment où le projectile touche")

func _tusk() -> void:
	const SPELL := Spells.TUSK
	const KIT := [0, 1, 2, SPELL, 13]
	await _setup(KIT, Vector3(0, 0.03, -7))
	var source = sim.players[1]
	var target = sim.players[2]
	var click := _aim(source.eye(), target.center(), SPELL)
	click.punch = true
	await _frames(1, {1: click})
	var equipped: Dictionary = sim.snapshot().players[1]
	_expect(equipped.tusk == 4 and equipped.tusk_time == 8.0 and source.cd[SPELL] == 12.0
		and _has_effect("cast", SPELL) and _has_effect("shot", SPELL),
		"Tusk s’équipe et accepte le premier clic à la même image, avec 12 s de recharge")
	var shot: Dictionary = events.back()
	_expect(shot.value == 38.0 and is_equal_approx(shot.a.distance_to(shot.b), 30.0) and target.hp == 100.0,
		"L’ongle parcourt jusqu’à 30 m à 38 m/s et ne touche pas instantanément")
	click.cast = -1
	await _frames(1)
	await _frames(18, {1: click})
	_expect(source.tusk == 4 and source.charge == 0.0 and target.hp == 89.0 and _has_effect("impact", SPELL, shot.msg),
		"Cliquer trop tôt ne tire rien, même en maintenant le bouton après la cadence")
	for index in range(4):
		await _frames(11)
		await _frames(1, {1: click})
	var empty: Dictionary = sim.snapshot().players[1]
	_expect(empty.tusk == 0 and empty.tusk_time == 0.0,
		"Le cinquième clic autorisé retire immédiatement Tusk et son compteur public")
	await _frames(24, {1: click})
	await _frames(1)
	_expect(target.hp == 45.0 and not _has_effect("punch", -1),
		"Les cinq ongles infligent 55 dégâts et le dernier maintien ne devient pas un coup de poing")
	await _frames(10, {1: click})
	await _frames(1)
	_expect(_has_effect("punch", -1), "Un nouveau clic permet à nouveau de charger et relâcher les poings")
	await _cast(SPELL, target.center())
	_expect(_has_effect("deny", SPELL, "Pouvoir en recharge"), "Tusk ne se recharge pas en épuisant les ongles")

	await _setup(KIT, Vector3(0, 0.03, -15))
	source = sim.players[1]
	target = sim.players[2]
	await _cast(SPELL, target.center())
	_expect(source.tusk == 5 and not _has_effect("shot", SPELL), "Activer Tusk ne tire aucun ongle sans clic")
	click = _aim(source.eye(), target.center(), -1)
	click.punch = true
	await _frames(22, {1: click})
	var blocked: Dictionary = events.back()
	_expect(source.tusk == 4 and target.hp == 100.0 and blocked.kind == "miss" and blocked.spell == SPELL
		and blocked.msg.get_slice("|", 1) == "Obstacle",
		"Un mur intercepte l’ongle et le bouton maintenu n’entraîne aucun tir supplémentaire")
	click = _aim(source.eye(), source.eye() + Vector3.RIGHT, -1)
	click.punch = true
	await _frames(1)
	await _frames(1, {1: click})
	var range_shot: Dictionary = events.back()
	await _frames(48)
	var miss: Dictionary = events.back()
	_expect(miss.kind == "miss" and miss.spell == SPELL and miss.msg == range_shot.msg + "Tir manqué"
		and range_shot.msg.get_slice("|", 0).to_int() > blocked.msg.get_slice("|", 0).to_int()
		and is_equal_approx(miss.a.distance_to(miss.b), 30.0), "L’ongle disparaît à sa portée maximale dans le vide")
	await _frames(408)
	_expect(source.tusk == 0 and source.tusk_time == 0.0 and source.cd[SPELL] > 3.9,
		"Les ongles non tirés expirent après 8 s, tandis que la recharge continue")

	await _setup(KIT)
	source = sim.players[1]
	target = sim.players[2]
	await _cast(SPELL, target.center())
	source.silence = 1.0
	await _frames(1, {1: {"punch": true}})
	_expect(source.tusk == 5 and not _has_effect("shot", SPELL), "Silence bloque les tirs de Tusk")
	sim.kill(source, target.id, -1, "Test")
	var defeated: Dictionary = sim.snapshot().players[1]
	_expect(defeated.tusk == 0 and defeated.tusk_time == 0.0, "Le KO déséquipe Tusk sans attendre son expiration")

	await _setup(KIT)
	source = sim.players[1]
	target = sim.players[2]
	await _cast(9, source.center(), false, 2)
	click = _aim(source.eye(), target.center(), SPELL)
	click.punch = true
	await _frames(1, {1: click})
	await _frames(12)
	_expect(source.hp == 89.0 and target.hp == 100.0 and _has_effect("impact", SPELL),
		"Ricochet renvoie l’ongle sur le lanceur comme les autres projectiles")

func _ultimates() -> void:
	for spell in [12, 13, 14]:
		await _setup([0, 1, 2, 4, spell])
		var source = sim.players[1]
		var target = sim.players[2]
		await _cast(spell, Vector3(0, 0.01, -5.0))
		_expect(_has_effect("deny", spell, "Ultime en charge"), "Ultime %d exige une charge pleine" % spell)
		source.ult = 100.0
		await _cast(spell, Vector3(0, 0.01, -5.0))
		_expect(_has_effect("cast", spell) and not _has_effect("warn", spell) \
			and source.cd[spell] > 0.0, "Ultime %d libère sa zone sur le pas de l’incantation" % spell)
		if spell == 14:
			var start: Vector3 = target.position
			await _frames(28, {2: {"move": Vector2(1, 0)}})
			_expect(target.position.distance_to(start) > 1.0, "La cible se déplace dans la boucle avant son retour")
			await _frames(40)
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
	_expect(_has_effect("cast", 13) and _has_effect("hit", 13) and source.cd[13] > 0.0,
		"Une Paralysie laisse agir l’ultime déjà lancé")
	_expect(target.ult > 0.0, "Les dégâts infligés chargent l’ultime")

func _kills_and_training() -> void:
	await _setup([0, 1, 2, 4, 13], Vector3(0, 0.03, -1.8))
	var target = sim.players[2]
	var more_hp: float = target.hp
	var source = sim.players[1]
	var aim := _aim(source.eye(), target.center(), -1)
	aim.punch = true
	await _frames(39, {1: aim})
	_expect(is_equal_approx(source.charge, 1.0), "Le coup de poing atteint sa charge maximale à 0,65 s")
	aim.punch = false
	await _frames(1, {1: aim})
	_expect(is_equal_approx(target.hp, more_hp - Spells.PUNCH_MAX_DAMAGE), "La charge maximale applique les dégâts du coup de poing")
	sim.place(target, Vector3(2, -10.2, 0), Vector3.DOWN)
	await _frames(1)
	_expect(target.deaths == 1 and source.kills == 1 and target.respawn > 2.0 and _has_effect("kill", -1), "Une chute crédite le dernier agresseur")
	await _frames(156)
	_expect(target.hp == 100.0 and target.respawn == 0.0 and target.spawn_guard > 0.0, "Réapparition avec PV et protection")
	_expect(sim.private_state(1).cd.size() == Spells.CD.size() and sim.private_state(1).ult > 20.0,
		"État privé des recharges et de la jauge")
	sim.remove_player(2)
	_expect(not sim.snapshot().players.has(2), "Suppression d’un joueur déconnecté")
	sim.start({1: {}}, {1: [0, 1, 2, 4, 13]}, [Vector3(0, 0.03, 0), Vector3(0, 0.03, -5),
		Vector3(6, 0.03, -5), Vector3(-6, 0.03, -5)], [], true)
	await _frames(62)
	_expect(sim.players[-2].position.distance_to(Vector3(6,0.03,-5)) < 0.2,"Les bots laissent un temps de préparation")
	await _frames(240)
	_expect(sim.snapshot().players.size() == 4 and sim.players.has(-1), "Entraînement ajoute les deux IA et le mannequin")
	_expect(absf(sim.players[-1].position.z + 5.0) < 0.1 and sim.players[-2].position.distance_to(Vector3(6, 0.03, -5)) > 1.0,
		"Le mannequin reste fixe de lui-même et l’IA se déplace")
	sim.bots_active = false
	var dummy = sim.players[-1]
	source = sim.players[1]
	await _cast(0, dummy.center())
	_expect(source.position.distance_to(dummy.position) < 1.57 and dummy.stun > 0.79,
		"Le mannequin d’entraînement peut être attiré à portée et étourdi")
	await _frames(1, {1: {"punch": true}})
	await _frames(1)
	var first_hit: float = 100.0 - dummy.hp
	await _frames(10)
	await _frames(1, {1: {"punch": true}})
	await _frames(1)
	_expect(first_hit >= Spells.PUNCH_MIN_DAMAGE and first_hit < 19.0
		and is_equal_approx(100.0 - dummy.hp, first_hit * 2.0) and dummy.stun > 0.50,
		"Deux directs légers consécutifs touchent pendant l’étourdissement d’Effacement")

func _training_powers() -> void:
	for spell in range(12):
		sim.start({1: {}}, {1: [spell, 13]}, [Vector3(0, 0.03, 0), Vector3(0, 0.03, -5),
			Vector3(6, 0.03, -5), Vector3(-6, 0.03, -5)], [], true)
		sim.bots_active = false
		events.clear()
		await _frames(195 if spell == 4 else 32 if spell == 10 else 5)
		var source = sim.players[1]
		var dummy = sim.players[-1]
		if spell == 4:
			sim.place(source, Vector3(2, 0.03, 0), Vector3.ZERO)
		await _cast(spell, dummy.center())
		if Spells.SPEED[spell] > 0.0:
			await _frames(14)
		if spell == 4:
			await _frames(45)
		var success := false
		match spell:
			0:
				success = dummy.stun > 0.7 and dummy.position.z > -1.6
			1:
				success = dummy.stun > 0.6 and dummy.hp == 94.0
			2:
				success = dummy.velocity.z < -10.0 and dummy.hp < 90.0
			3:
				success = absf(dummy.position.z) < 0.1 and source.position.z < -4.9
			4:
				success = absf(source.position.x) < 0.1
			5:
				success = dummy.hp == 76.0
			6:
				success = dummy.inverted and dummy.inv > 2.0
			7:
				success = dummy.anchor > 1.5
			8:
				success = dummy.silence > 2.0
			9:
				success = source.reflect > 2.0
			10:
				success = sim.clones.size() == 1
			11:
				success = dummy.hp == 92.0
		var effect := "impact" if Spells.SPEED[spell] > 0.0 else "cast"
		_expect(success and _has_effect(effect, spell), "Le pouvoir %d fonctionne en entraînement" % spell)

func _empty_pull() -> void:
	await _setup([0, 1, 2, 9, 13])
	var source = sim.players[1]
	await _frames(1, {1: {"yaw": PI, "cast": 0}})
	_expect(absf(source.position.z) < 0.1 and source.cd[0] > 0.0 and _has_effect("miss", 0),
		"Effacement vers un espace vide laisse le lanceur en place")
