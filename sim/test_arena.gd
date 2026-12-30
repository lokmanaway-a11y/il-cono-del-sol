extends SceneTree

const City := preload("res://world/kasumi.gd")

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
	game.kit = [0, 1, 4, 5, 13]
	game.cfg.pact = 0
	game.cfg.voice = 0
	game.cfg.third = false
	game.begin(true)
	for tick in range(8):
		await physics_frame
	if game.state.is_empty() or game.state.players.size() != 4 or game.state.props.size() != City.PROPS.size():
		printerr("L’entraînement ne présente pas ses quatre acteurs et tous les objets de Kasumi.")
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
	hp = mannequin.hp
	delta = mannequin.center() - source.eye()
	game.aim = Vector2(atan2(-delta.x, -delta.z), atan2(delta.y, Vector2(delta.x, delta.z).length()))
	game.cast = 5
	for tick in range(10):
		await physics_frame
	if not is_equal_approx(mannequin.hp, hp - 24.0) or game.state.players[-1].pin <= 0.0:
		printerr("Gravité ne plaque pas le mannequin avec 24 dégâts.")
		quit(6)
		return
	for tick in range(160):
		await physics_frame
	var origin: Vector3 = source.position
	game.sim.place(source, origin + Vector3.BACK * 2.0, Vector3.ZERO)
	game.cast = 4
	for tick in range(6):
		await physics_frame
	if game.state.players[1].rewind <= 0.0 or game.personal.cd[4] <= 0.0:
		printerr("Retour ne signale pas le début du trajet.")
		quit(7)
		return
	for tick in range(45):
		await physics_frame
	if source.position.distance_to(origin) > 0.15 or game.state.players[1].rewind > 0.0:
		printerr("Retour ne rejoint pas la position précédente.")
		quit(8)
		return
	var bot_start: Vector3 = game.state.players[-2].pos
	game.sim.bots_active = true
	for tick in range(125):
		await physics_frame
	if game.sim.clock < 4.5 or game.state.players[-2].pos.distance_to(bot_start) < 0.3:
		printerr("La manche d’entraînement ne progresse pas.")
		quit(9)
		return
	game.go("pause")
	game.sim.bots_active = false
	source.reset_to(Vector3(8.4, 0.10, 7.64))
	for tick in range(90):
		await physics_frame
		game.sim.step(1.0 / 60.0, {1: {"move": Vector2(0, -1), "jump": tick == 6, "climb": true, "run": true}})
	if source.position.y < 3.75 or source.position.z > 2.4:
		printerr("L’enchaînement des deux rebords de la supérette n’atteint pas le toit.")
		quit(10)
		return
	game.leave()
	for frame in range(8):
		await process_frame
		OS.delay_msec(20)
	print("Il Cono del Sol · Combat, bots et parkour de la supérette vérifiés sur la carte.")
	quit()
