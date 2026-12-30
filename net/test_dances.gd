extends SceneTree

const Session := preload("res://net/session.gd")
const Wire := preload("res://net/wire.gd")
const PORT := 17778
const KIT := [0, 1, 2, 3, 12]

var host := Session.new()
var dancer := Session.new()
var observer := Session.new()
var failures := 0
var blocked := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_attach(host, "Host")
	var socket := host._socket()
	if socket.create_server(PORT, "127.0.0.1") != OK:
		printerr("Impossible d’ouvrir le port local ", PORT)
		quit(2)
		return
	host.mine = 1
	host.hosting = true
	host.phase = "lobby"
	host.roster[1] = {"nick": "Hôte", "skin": 0, "ready": false}
	host.dance_allowed = func(peer_id: int) -> bool: return not blocked.has(peer_id)
	host._bind(socket)
	_join(dancer, "Danseur")
	_join(observer, "Observateur")
	if not await _until(func() -> bool: return dancer.roster.size() == 3 and observer.roster.size() == 3,
			"admission des invités"):
		quit(1)
		return
	var dancer_id := dancer.mine
	_check(not dancer.request_dance(8), "danse indisponible au salon")
	_check(host.ready_up(KIT, 0) and dancer.ready_up(KIT, 0) and observer.ready_up(KIT, 0), "kits prêts")
	if not await _until(func() -> bool: return host.kits.size() == 3, "kits validés par l’hôte"):
		quit(1)
		return
	_check(host.launch(), "lancement de la partie")
	if not await _until(func() -> bool: return dancer.phase == "game" and observer.phase == "game", "lancement reçu"):
		quit(1)
		return
	await create_timer(0.4).timeout

	blocked[dancer_id] = true
	dancer.request_dance(8)
	await create_timer(0.08).timeout
	_check(host.dances.is_empty(), "état du combattant contrôlé par l’hôte")
	blocked.erase(dancer_id)
	_check(not dancer.request_dance(9) and not dancer.request_dance(-2), "bornes du catalogue côté client")
	_check(host.request_dance(0), "lancement local de Groove")
	if not await _until(func() -> bool: return observer.dances.has(1), "lancement de l’hôte répliqué"):
		quit(1)
		return
	var host_start: float = observer.dances[1].start
	dancer.stop_dance(1)
	dancer._control_to(1, ["dance", dancer._epoch, -1, 1])
	dancer._control_to(1, ["dance", dancer._epoch, 9])
	dancer._control_to(1, ["dance", dancer._epoch, "8"])
	dancer._control_to(1, ["dance", dancer._epoch + 1, 8])
	await create_timer(0.08).timeout
	_check(host.dances.size() == 1 and host.dances.has(1), "source, époque, type et bornes vérifiés par l’hôte")

	_check(dancer.request_dance(8), "commande invitée envoyée")
	if not await _until(func() -> bool: return observer.dances.has(dancer_id), "deux danses simultanées répliquées"):
		quit(1)
		return
	var first: Dictionary = observer.dances[dancer_id]
	var stale := host._dance_state()
	_check(first.id == 8 and observer.dances[1].start == host_start, "le lancement d’un autre joueur conserve la phase")
	await create_timer(0.2).timeout
	observer.dances.clear()
	observer.request_dance_sync()
	if not await _until(func() -> bool: return observer.dances.size() == 2, "rattrapage des danses en cours"):
		quit(1)
		return
	var caught_up: Dictionary = observer.dances[dancer_id]
	_check(caught_up.serial == first.serial and absf(caught_up.start - host.dances[dancer_id].start) < 0.08
		and Time.get_ticks_msec() * 0.001 - caught_up.start > 0.15, "le rattrapage reprend au temps écoulé")
	dancer.request_dance(8)
	if not await _until(func() -> bool: return observer.dances[dancer_id].serial > first.serial, "relance de la même danse"):
		quit(1)
		return
	var restarted: Dictionary = observer.dances[dancer_id]
	_check(restarted.start > first.start + 0.15, "la relance redémarre la piste")
	host._control_to(observer.mine, stale)
	await create_timer(0.08).timeout
	_check(observer.dances[dancer_id] == restarted, "le contrôle obsolète ne remplace pas un lancement récent")
	blocked[dancer_id] = true
	dancer.request_dance(-1)
	await _until(func() -> bool: return observer.dances.size() == 1, "le joueur arrête sa danse même en état incompatible")
	host.stop_dance(1)
	await _until(func() -> bool: return observer.dances.is_empty(), "arrêt autoritaire répliqué")
	blocked.erase(dancer_id)
	dancer.request_dance(1)
	await _until(func() -> bool: return observer.dances.has(dancer_id), "danse avant déconnexion")
	dancer.leave()
	await _until(func() -> bool: return observer.dances.is_empty() and not observer.roster.has(dancer_id), "déconnexion nettoyée")
	host.request_dance(7)
	await _until(func() -> bool: return observer.dances.has(1), "danse avant résultats")
	host.finish({})
	await _until(func() -> bool: return observer.phase == "results", "résultats reçus")
	_check(host.dances.is_empty() and observer.dances.is_empty(), "fin de partie nettoyée")
	observer.leave()
	host.leave()
	print("Danses réseau — ", "OK" if failures == 0 else "ÉCHEC")
	quit(int(failures > 0))

func _attach(session: Node, label: String) -> void:
	var branch := Node.new()
	branch.name = label
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	branch.add_child(session)

func _join(session: Session, nick: String) -> void:
	_attach(session, nick)
	session._hello = ["hello", Wire.VERSION, nick, 0]
	session._join_address = "ws://127.0.0.1:%d" % PORT
	session._join_deadline = Time.get_ticks_msec() + 3000
	_check(session._open_guest(), "client ouvert")

func _until(condition: Callable, message: String) -> bool:
	var timeout := Time.get_ticks_msec() + 3000
	while not condition.call() and Time.get_ticks_msec() < timeout:
		await process_frame
	return _check(condition.call(), message)

func _check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		printerr(message)
	return condition
