extends SceneTree

# Exécuter `godot --headless --max-fps 120 --script tests/teams_network.gd` à la racine du jeu.
# Les sessions partagent le processus et utilisent le port local 17777.

const Session := preload("res://net/session.gd")
const Wire := preload("res://net/wire.gd")
const KIT := [0, 1, 2, 3, 12]
const PORT := 17777
var failures := 0
var host := Session.new()
var ariane := Session.new()
var basile := Session.new()
var camille := Session.new()
var round_events := []
var score_changes := 0

func _initialize() -> void:
	call_deferred("run")

func attach(session: Node, name: String) -> void:
	var branch := Node.new()
	branch.name = name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	branch.add_child(session)

func guest(session: Session, nick: String) -> void:
	attach(session, nick)
	session._hello = ["hello", Wire.VERSION, nick, 0]
	session._join_address = "ws://127.0.0.1:%d" % PORT
	session._join_deadline = Time.get_ticks_msec() + 5000
	check(session._open_guest(), "client ouvert")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("ÉCHEC ", message)

func until(condition: Callable, message: String) -> bool:
	var limit := Time.get_ticks_msec() + 4000
	while not condition.call() and Time.get_ticks_msec() < limit:
		await process_frame
	var reached: bool = condition.call()
	check(reached, message)
	return reached

func run() -> void:
	attach(host, "host")
	var transport := host._socket()
	if transport.create_server(PORT, "127.0.0.1") != OK:
		printerr("ÉCHEC écoute locale ", PORT)
		quit(2)
		return
	host.mine = 1
	host.hosting = true
	host.phase = "lobby"
	host.roster[1] = {"nick": "Hôte", "skin": 0, "ready": false}
	host._bind(transport)
	check(host.set_team_mode(true) and host.set_one_life(true) and host.set_bots(true), "configuration TDM et une vie")
	guest(ariane, "Ariane")
	if not await until(func() -> bool: return ariane.phase == "lobby", "première invitée"):
		quit(1)
		return
	guest(basile, "Basile")
	if not await until(func() -> bool: return ariane.roster.size() == 3 and basile.phase == "lobby", "deuxième invité"):
		quit(1)
		return
	var ariane_id := ariane.mine
	var basile_id := basile.mine
	check(ariane.teams == host.teams and basile.teams == host.teams and ariane.one_life and basile.one_life, "configuration publique au salon")
	check(host.teams == {1: 1, ariane_id: 2, basile_id: 1, -2: 1, -3: 2}, "équilibre des trois humains et des deux IA")
	check(host.ready_up(KIT, 0) and ariane.ready_up(KIT, 0) and basile.ready_up(KIT, 0), "confirmation des kits")
	await until(func() -> bool: return host.kits.size() == 3, "confirmation sur l’hôte")
	ariane._control_to(1, ["switch_team", 1])
	await create_timer(0.06).timeout
	check(host.teams[1] == 1 and host.kits.size() == 3, "impossible de déplacer un autre joueur")
	check(ariane.switch_team(), "bascule de l’invitée")
	await until(func() -> bool: return ariane.teams.get(ariane_id) == 1 and host.kits.is_empty(), "bascule et remise à zéro publique")
	check(not host.launch(), "équipe vide refusée au départ")
	check(host.switch_team() and host.teams[1] == 2, "deuxième bascule pour échange")
	check(host.ready_up(KIT, 0) and ariane.ready_up(KIT, 0) and basile.ready_up(KIT, 0), "nouveaux kits")
	await until(func() -> bool: return host.kits.size() == 3, "préparation du match")
	check(host.launch(), "lancement équipes")
	await until(func() -> bool: return ariane.phase == "game" and basile.phase == "game", "lancement aux invités")
	check(ariane.kits.is_empty() and basile.pacts.is_empty(), "kits et pactes privés")
	check(not host.set_team_mode(false) and not host.set_one_life(false) and not host.set_bots(false), "configuration figée")
	basile.round_changed.connect(func() -> void:
		round_events.append([basile.round_no, basile.round_wins.duplicate(), basile.round_over, basile.round_winner]))
	basile.changed.connect(func() -> void: score_changes += 1)
	host.update_team_scores([2, 1])
	host.update_team_scores([2, 1])
	host.update_team_scores(["2", 99])
	host.update_round(1, {1: 1}, true, 1)
	host.update_round(1, {1: 1}, true, 1)
	host.update_round(4, {1: 1}, true, 1)
	await until(func() -> bool: return basile.team_scores == [2, 1] and round_events.size() == 1, "score et manche sur la liaison fiable")
	check(round_events == [[1, {1: 1}, true, 1]] and score_changes == 1, "bornes et déduplication des scores et des manches")
	ariane.leave()
	await until(func() -> bool: return not basile.roster.has(ariane_id), "déconnexion pendant la partie")
	check(host.teams.has(ariane_id) and basile.teams == host.teams, "équipes préservées après départ")
	host.update_round(2, {1: 1}, false, 0)
	host.update_round(2, {1: 2}, true, 1)
	host.finish({})
	await until(func() -> bool: return basile.phase == "results", "résultats reçus")
	check(basile.teams.has(ariane_id) and basile.team_scores == [2, 1] and basile.round_wins == {1: 2}, "scores et répartition disponibles aux résultats")
	check(host.rematch(), "revanche")
	await until(func() -> bool: return basile.phase == "lobby", "retour salon reçu")
	check(not basile.teams.has(ariane_id) and basile.team_scores == [0, 0] and basile.round_wins.is_empty() and basile.round_no == 1 and not basile.round_over, "réinitialisation au salon")
	check(round_events.size() == 4, "signal de manche sur les changements")
	check(host.set_team_mode(false) and host.set_bots(false), "mêlée vie unique")
	guest(camille, "Camille")
	await until(func() -> bool: return camille.phase == "lobby" and basile.roster.has(camille.mine), "nouvelle invitée")
	check(host.ready_up(KIT, 0) and basile.ready_up(KIT, 0) and camille.ready_up(KIT, 0), "kits mêlée")
	await until(func() -> bool: return host.kits.size() == 3, "préparation mêlée")
	host.bots = true
	check(host.launch(), "affectation historique bots après préparation")
	await until(func() -> bool: return camille.phase == "game", "lancement mêlée")
	check(camille.teams.is_empty() and not camille.team_mode and camille.bots and camille.one_life, "configuration mêlée répliquée")
	host.update_round(1, {basile_id: 1}, true, basile_id)
	basile.leave()
	await until(func() -> bool: return not camille.roster.has(basile_id), "départ du vainqueur en mêlée")
	host.update_round(2, {basile_id: 1, -2: 1}, true, -2)
	host.finish({})
	await until(func() -> bool: return camille.phase == "results", "résultats mêlée")
	check(camille.round_wins == {basile_id: 1, -2: 1} and camille.round_winner == -2, "scores du joueur parti et de l’IA préservés")
	camille.leave()
	host.leave()
	print("RÉSEAU ÉQUIPES ET VIE UNIQUE ", "OK" if failures == 0 else "ÉCHEC")
	quit(int(failures > 0))
