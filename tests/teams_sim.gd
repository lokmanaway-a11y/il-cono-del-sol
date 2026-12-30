extends SceneTree

const Fighter := preload("res://sim/fighter.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const DT := 1.0 / 60.0
const TEAMS := {1: 1, 2: 1, 3: 2}

var sim := Sim.new()
var source: Fighter
var ally: Fighter
var enemy: Fighter
var events: Array[Dictionary] = []
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(sim)
	var floor := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(80, 1, 80)
	collider.shape = shape
	floor.add_child(collider)
	floor.position.y = -0.5
	root.add_child(floor)
	sim.fx.connect(func(event: Dictionary) -> void: events.append(event))
	await _targeted_spells()
	await _melee()
	await _ultimate_targets()
	await _zones()
	await _scores_and_bots()
	await _one_life_rounds()
	print("Équipes et Vie unique · %d vérifications, %d échec(s)." % [checks, failures])
	quit(int(failures != 0))

func _targeted_spells() -> void:
	await _setup([0, 1, 7, 8, 13])
	ally.reflect = 2.0
	await _cast(1)
	_check(enemy.hp == 94.0 and enemy.stun > 0.0 and ally.hp == 100.0 and ally.stun == 0.0
		and ally.reflect > 0.0 and source.hp == 100.0, "Paralysie traverse l’allié sans déclencher son Ricochet")
	await _cast(8)
	await _frames(8)
	_check(enemy.silence > 0.0 and ally.silence == 0.0, "Le projectile de Silence traverse l’allié")
	sim.place(enemy, Vector3(8, 0.03, -3), Vector3.ZERO)
	await _cast(7)
	_check(source.anchor > 0.0 and ally.anchor == 0.0, "Ancrage s’applique au lanceur quand seul un allié est devant lui")

func _melee() -> void:
	await _setup([0, 7, 9, Spells.BARRAGE, 13])
	sim.combat.punch(source, 1.0)
	_check(enemy.hp == 64.0 and ally.hp == 100.0 and ally.impact_time == 0.0, "Le poing vise l’adversaire derrière l’allié")
	await _setup([0, 7, 9, Spells.BARRAGE, 13])
	await _cast(Spells.BARRAGE)
	await _frames(12)
	_check(enemy.hp == 97.0 and enemy.barrage_locked and ally.hp == 100.0 and not ally.barrage_locked,
		"Le premier direct de Barrage saisit uniquement l’adversaire")

func _ultimate_targets() -> void:
	await _setup([0, 1, 2, 5, Spells.RIKA])
	await _cast(Spells.RIKA)
	await _frames(57)
	var focus := events.filter(func(event): return event.kind == "focus").map(func(event): return event.target)
	_check(focus == [3] and enemy.hp == 95.0 and ally.hp == 100.0, "Rika ignore l’allié plus proche et griffe l’adversaire")
	await _setup([0, 1, 2, 5, Spells.PALM])
	await _cast(Spells.PALM)
	var cast: Dictionary = events.back()
	_check(cast.kind == "cast" and cast.spell == Spells.PALM and cast.target == 3, "Paume vise l’adversaire derrière l’allié")
	sim.place(enemy, enemy.position + Vector3.RIGHT * 1.3, Vector3.ZERO)
	sim.place(ally, Vector3(0, 0.03, -2.55), Vector3.ZERO)
	await _frames(20)
	_check(enemy.hp == 54.0 and enemy.stun > 0.0 and ally.hp == 100.0 and ally.stun == 0.0,
		"Paume frappe l’adversaire quand l’allié est au centre de la zone")

func _zones() -> void:
	for spell in [2, 11, 12, 13, 14]:
		var kit := [0, 2, 7, 11, spell if spell >= 12 else 13]
		await _setup(kit)
		sim.place(ally, Vector3(-1.6, 0.03, -1.8), Vector3.ZERO)
		await _cast(spell)
		if spell == 14:
			await _frames(2)
			sim.place(ally, ally.position + Vector3.LEFT * 0.8, Vector3.ZERO)
			sim.place(enemy, enemy.position + Vector3.RIGHT * 1.3, Vector3.ZERO)
		var ally_position := ally.position
		await _frames({2: 2, 11: 2, 12: 2, 13: 75, 14: 67}[spell])
		_check(ally.hp == 100.0 and absf(ally.position.x - ally_position.x) < 0.06 and ally.impact_time == 0.0,
			"Le sort de zone %d ne blesse ni ne déplace l’allié" % spell)
		_check(events.any(func(event): return event.kind == "hit" and event.target == enemy.id and event.spell == spell),
			"Le sort de zone %d touche l’adversaire" % spell)
		if spell == 14:
			_check(absf(enemy.position.x) < 0.06, "Boucle temporelle ramène l’adversaire à son point de départ")

func _scores_and_bots() -> void:
	await _setup([0, 1, 2, 5, 13])
	_check(sim.allies(1, 2) and not sim.allies(1, 3) and not sim.allies(1, 1), "Les équipes reconnaissent les alliés distincts")
	_check(not sim.damage(ally, 100.0, source.id, 1) and not sim.push(ally, Vector3.UP * 8, source.id, 2)
		and ally.hp == 100.0 and ally.last_attacker == 0 and sim.team_scores == [0, 0], "Dégâts et poussées alliés sont rejetés dans la simulation")
	_check(sim.damage(source, 5.0, source.id, -1) and source.hp == 95.0, "Les dégâts sur soi restent possibles")
	_check(sim.damage(enemy, 100.0, source.id, 1) and not sim.damage(enemy, 50.0, source.id, 1)
		and source.kills == 1 and sim.team_scores == [1, 0], "Un seul point revient à l’équipe 1 pour un KO ennemi")
	sim.kill(ally, 0, -1, "Chute")
	sim.kill(source, source.id, -1, "Essai")
	sim.remove_player(source.id)
	_check(sim.team_scores == [1, 0], "Les chutes et les suicides ne comptent pas. Une déconnexion conserve le score")

	sim.teams = {-3: 2, -2: 1, 1: 1}
	sim.start({-3: {}, -2: {}, 1: {}}, {}, [Vector3(3, 0.03, 0), Vector3(0, 0.03, 0), Vector3(0, 0.03, -1.3)], [], false)
	await _frames(3)
	var bot: Fighter = sim.players[-2]
	var rival: Fighter = sim.players[-3]
	var input := sim._bot_inputs(bot, DT)
	_check(sim.team_scores == [0, 0] and input.yaw < -0.5, "Nouvelle manche à zéro. L’IA vise l’ennemi malgré un allié plus proche")
	_check(sim.damage(sim.players[1], 100.0, rival.id, 1) and rival.kills == 1 and sim.team_scores == [0, 1],
		"Un frag d’IA adverse rapporte un point à l’équipe 2")
	sim.remove_player(rival.id)
	bot.bot_think = 0.0
	_check(sim._bot_inputs(bot, DT).is_empty() and sim.team_scores == [0, 1], "L’IA cesse de viser sans adversaire et le score persiste")

	await _setup([0, 1, 2, 5, 13], {})
	await _cast(1)
	_check(ally.hp == 94.0 and ally.stun > 0.0 and enemy.hp == 100.0 and sim.team_scores == [0, 0],
		"En chacun pour soi, le sort touche de nouveau le combattant le plus proche")

func _one_life_rounds() -> void:
	sim.one_life = true
	var kit := [2, 8, 10, Spells.HIRAISHIN, Spells.RIKA]
	var home := Vector3(-5, 0.35, -4)
	var next_points := [Vector3(-8, 0.03, 0), Vector3(3, 0.03, 2), Vector3(0, 0.03, -6)]
	for team_mode in [false, true]:
		sim.teams = {-2: 2, 1: 1, 2: 2} if team_mode else {}
		sim.start({-2: {}, 1: {}, 2: {}}, {1: kit},
			[Vector3(-6, 0.03, 0), Vector3(0, 0.03, 0), Vector3(0, 0.03, -3)],
			[{"at": home, "kind": Sim.Prop.Kind.BALL}], false, {1: 1})
		source = sim.players[1]
		enemy = sim.players[2]
		var bot: Fighter = sim.players[-2]
		sim.damage(enemy, 100.0, source.id, 1)
		sim.damage(bot, 100.0, source.id, 1)
		events.clear()
		await _frames(310)
		_check(enemy.hp == 0.0 and enemy.respawn == 5.0 and bot.hp == 0.0 and bot.respawn == 5.0
			and events.is_empty(), "Vie unique laisse le joueur et l’IA hors jeu après le KO")

		source.ult = 100.0
		await _cast(Spells.RIKA)
		await _cast(8)
		sim.combat.cast(source, Spells.THROW_KUNAI, false)
		sim.add_clone(source)
		source.silence = 2.0
		source.hp = 5.0
		var prop := sim.props[0]
		prop.place_at(home + Vector3.RIGHT, Vector3.ZERO, Vector3.RIGHT, Vector3.UP)
		prop.lock(3.0)
		_check(not sim.clones.is_empty() and not sim.combat.rika.is_empty()
			and not sim.combat.projectiles.is_empty() and sim.private_state(1).marked,
			"L’état de fin de manche contient un clone, une invocation et des projectiles")
		sim.next_round(next_points)
		source = sim.players[1]
		enemy = sim.players[2]
		bot = sim.players[-2]
		_check(sim.players.keys() == [-2, 1, 2] and source.kit == kit and source.pact == 1
			and source.position == next_points[1] and bot.position == next_points[0] and enemy.position == next_points[2],
			"Les mêmes participants, kits et pactes repartent des nouveaux points")
		_check(source.kills == 2 and enemy.deaths == 1 and bot.deaths == 1
			and sim.team_scores == ([2, 0] if team_mode else [0, 0]), "Les scores cumulés survivent au changement de manche")
		_check(source.hp == 80.0 and enemy.hp == 100.0 and bot.hp == 100.0 and source.silence == 0.0
			and source.ult == 0.0 and source.cd[Spells.RIKA] == 0.0 and source.kunai_stock == 1
			and enemy.respawn == 0.0 and bot.respawn == 0.0 and sim.clock == 0.0,
			"La manche réinitialise chaque combattant en tenant compte de son pacte")
		prop = sim.props[0]
		_check(sim.clones.is_empty() and sim.combat.rika.is_empty() and sim.combat.projectiles.is_empty()
			and not sim.private_state(1).marked and prop.kind == Sim.Prop.Kind.BALL and prop.position == home
			and prop.anchor == 0.0 and prop.linear_velocity == Vector3.ZERO, "Les effets disparaissent et les objets retrouvent leur état initial")

	var bot: Fighter = sim.players[-2]
	sim.safe_center = Vector2(-4, 0)
	sim.safe_radius = 4.5
	var input := sim._bot_inputs(bot, DT)
	_check(is_equal_approx(input.yaw, -PI * 0.5) and input.move == Vector2(0, -1) and input.run,
		"Près du bord, l’IA court vers le centre de la zone de Vie unique")
	sim.one_life = false
	await _setup([0, 1, 2, 5, 13], {})
	sim.kill(enemy, source.id, -1, "Essai")
	await _frames(151)
	_check(enemy.hp == 100.0 and enemy.respawn == 0.0, "La réapparition chronométrée demeure active dans une partie classique")

func _setup(kit: Array, teams: Dictionary = TEAMS) -> void:
	sim.teams = teams.duplicate()
	sim.start({1: {}, 2: {}, 3: {}}, {1: kit},
		[Vector3(0, 0.03, 0), Vector3(0, 0.03, -1.2), Vector3(0, 0.03, -2.55)], [], false)
	sim.bots_active = false
	source = sim.players[1]
	ally = sim.players[2]
	enemy = sim.players[3]
	source.ult = 100.0
	events.clear()
	await _frames(4)

func _cast(spell: int) -> void:
	await _frames(1, {1: {"cast": spell, "yaw": 0.0, "pitch": 0.0}})

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(DT, inputs)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC Équipes · " + message)
