extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	if scene == null:
		printerr("Impossible de charger la scène principale.")
		quit(1)
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	game.kit = [0, 1, 2, 4, 13]
	game.cfg.pact = 0
	game.cfg.voice = 0
	game.begin(true)
	for tick in range(8):
		await physics_frame
	if game.state.is_empty() or game.state.players.size() != 4 or game.state.props.size() != 12:
		printerr("L’entraînement ne présente pas ses quatre acteurs et douze cubes.")
		quit(2)
		return
	var source = game.sim.players[1]
	var mannequin = game.sim.players[-1]
	var delta: Vector3 = mannequin.center() - source.eye()
	game.aim = Vector2(atan2(-delta.x, -delta.z), atan2(delta.y, Vector2(delta.x, delta.z).length()))
	game.cast = 0
	for tick in range(5):
		await physics_frame
	if absf(source.position.distance_to(mannequin.position) - 1.55) > 0.08 or mannequin.stun <= 0.65:
		printerr("Effacement n’attire pas le mannequin à portée depuis son point de départ.")
		quit(3)
		return
	game.fist_tap = true
	for tick in range(12):
		await physics_frame
	var after_first: float = mannequin.hp
	game.fist_tap = true
	for tick in range(4):
		await physics_frame
	if after_first > 82.0 or after_first - mannequin.hp < 18.0 or mannequin.stun <= 0.0:
		printerr("Le mannequin ne reçoit pas deux coups de poing pendant l’étourdissement.")
		quit(4)
		return
	var hp: float = mannequin.hp
	game.cast = 1
	for tick in range(5):
		await physics_frame
	if not is_equal_approx(mannequin.hp, hp - 6.0) or game.personal.cd[1] <= 0.0:
		printerr("Paralysie n’atteint pas le mannequin.")
		quit(5)
		return
	var bot_start: Vector3 = game.state.players[-2].pos
	game.sim.bots_active = true
	for tick in range(335):
		await physics_frame
	if game.sim.clock < 4.5 or game.state.players[-2].pos.distance_to(bot_start) < 0.3:
		printerr("La manche d’entraînement ne progresse pas.")
		quit(6)
		return
	game.leave()
	for frame in range(8):
		await process_frame
		OS.delay_msec(20)
	print("Il Cono del Sol : enchaînement Effacement–poings, Paralysie et bots vérifiés sur la carte.")
	quit()
