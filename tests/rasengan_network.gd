extends SceneTree

const Session := preload("res://net/session.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const ARMAMENTS := [0, 1, Spells.TUSK, Spells.RASENGAN, Spells.ASTRE]
const OBSERVER_KIT := [0, 1, 2, 4, Spells.ASTRE]
const DT := 1.0 / 60.0

var host := Session.new()
var guest := Session.new()
var observer := Session.new()
var sim := Sim.new()
var snapshot := {}
var personal := {}
var observer_personal := {}
var events: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_attach(host, "Host")
	_attach(guest, "Guest")
	_attach(observer, "Observer")
	var direct := OS.get_cmdline_user_args().has("direct")
	host.direct_allowed = direct
	guest.direct_allowed = direct
	guest.frame.connect(func(state: Dictionary, private_state: Dictionary) -> void:
		snapshot = state
		personal = private_state)
	observer.frame.connect(func(_state: Dictionary, private_state: Dictionary) -> void:
		observer_personal = private_state)
	guest.effect.connect(events.append)
	if _check(host.host("Hôte", 0, false)
			and guest.join_room("127.0.0.1", "Invité", 1)
			and observer.join_room("127.0.0.1", "Témoin", 2), "ouverture du salon local"):
		await _play(direct)
	observer.leave()
	guest.leave()
	host.leave()
	if not sim.is_inside_tree():
		sim.free()
	print("Rasengan réseau (%s) — %s" % ["WebRTC direct" if direct else "WebSocket", "OK" if failures == 0 else "ÉCHEC"])
	quit(int(failures > 0))

func _attach(session: Node, branch_name: String) -> void:
	var branch := Node.new()
	branch.name = branch_name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	branch.add_child(session)

func _play(direct: bool) -> void:
	if not await _until(func() -> bool: return guest.phase == "lobby" and observer.phase == "lobby", "admission des invités"):
		return
	_check(not guest.ready_up([0, 1, 2, 4, Spells.RASENGAN], 1), "Rasengan refusé comme ultime")
	_check(host.ready_up(ARMAMENTS, 0) and guest.ready_up(ARMAMENTS, 1) and observer.ready_up(OBSERVER_KIT, 2),
		"Rasengan accepté comme pouvoir classique")
	if not await _until(func() -> bool: return host.kits.size() == 3, "validation des kits par l’hôte"):
		return
	_check(guest.kits.is_empty() and observer.kits.is_empty() and host.kits[guest.mine] == ARMAMENTS, "kits privés au salon")
	if direct and not await _activate_direct():
		return
	if not _check(host.launch(), "lancement de la partie") \
			or not await _until(func() -> bool: return guest.phase == "game" and observer.phase == "game", "départ reçu"):
		return
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80, 1, 80)
	floor.add_child(shape)
	floor.position = Vector3(0, -0.5, 0)
	root.add_child(floor)
	root.add_child(sim)
	sim.fx.connect(host.send_fx)
	sim.start(host.roster, host.kits, [Vector3(0, 0.02, -1.65), Vector3(4, 0.02, 4), Vector3(8, 0.02, 8)], [], false)
	sim.players[guest.mine].reset_to(Vector3(0, 0.02, 0))
	sim.players[observer.mine].reset_to(Vector3(8, 0.02, 8))
	var rasengan := Session.IDLE_INPUT.merged({"cast": Spells.RASENGAN}, true)
	var tusk := Session.IDLE_INPUT.merged({"cast": Spells.TUSK}, true)
	observer.send_input(rasengan)
	guest.send_input(tusk)
	host.send_input(rasengan)
	await _step(6)
	if not await _until(func() -> bool: return not snapshot.is_empty() and not observer_personal.is_empty(), "instantanés reçus"):
		return
	_check(snapshot.players[observer.mine].rasengan == 0.0 and _effects("cast", observer.mine).is_empty(),
		"activation hors kit invalidée par l’hôte")
	_check(snapshot.players[guest.mine].tusk == Spells.TUSK_MAX and snapshot.players[1].rasengan > 4.7,
		"armement des deux joueurs dans l’instantané")
	guest.send_input(rasengan)
	host.send_input(tusk)
	await _step(6)
	var local: Dictionary = snapshot.players[guest.mine]
	var remote: Dictionary = snapshot.players[1]
	_check(local.tusk == 0 and local.tusk_time == 0.0 and local.rasengan > 4.7 and local.rasengan <= Spells.RASENGAN_TIME,
		"Rasengan prend la place de Tusk chez l’invité")
	_check(remote.rasengan == 0.0 and remote.tusk == Spells.TUSK_MAX and remote.tusk_time > 7.7,
		"Tusk prend la place de Rasengan chez l’hôte")
	_check(_effects("cast", guest.mine).size() == 1 and _effects("cast", guest.mine)[0].value == Spells.RASENGAN_TIME,
		"événement d’activation reçu une fois")
	_check(guest.kits.is_empty() and observer.kits.is_empty() and not local.has("kit") and not local.has("cd") and not local.has("ult"),
		"kits et données privées absents des instantanés publics")
	_check(personal.cd.size() == Spells.CD.size() and personal.cd[Spells.RASENGAN] > 15.7
			and personal.cd[Spells.RASENGAN] <= 16.0 and observer_personal.cd[Spells.RASENGAN] == 0.0,
		"chaque invité reçoit uniquement sa propre recharge de Rasengan")
	guest.send_input(Session.IDLE_INPUT.merged({"punch": true}, true))
	guest.send_input(Session.IDLE_INPUT.merged({"yaw": PI / 2.0}, true))
	await _step(12)
	var punches := _effects("punch", guest.mine)
	var hits := _effects("hit", guest.mine)
	_check(punches.size() == 1 and punches[0].target == 1 and punches[0].value == 1.0,
		"un clic bref porte immédiatement la frappe dans la direction du clic")
	_check(hits.size() == 1 and hits[0].target == 1 and hits[0].value == 48.0 and snapshot.players[1].hp == 52.0,
		"dégâts appliqués sur l’hôte puis répliqués")
	_check(snapshot.players[guest.mine].rasengan == 0.0 and snapshot.players[guest.mine].charge == 0.0,
		"la frappe a consommé Rasengan sans charge de poing")
	if direct:
		_check(host._paths[guest.mine].received > 0 and guest._paths[1].received > 0, "datagrammes de jeu dans les deux sens")

func _activate_direct() -> bool:
	var probed := func() -> bool:
		var paths := host._paths.values() + guest._paths.values()
		return paths.size() == 2 and paths.all(func(path: Variant) -> bool:
			return path.rtc.is_open() and path._samples >= 2 and path.ws_rtt >= 0.0)
	if not await _until(probed, "liaison WebRTC établie et sondée"):
		return false
	# Le scrutage de trois pairs dans le même moteur favorise parfois le WS.
	for path in host._paths.values() + guest._paths.values():
		path.ws_rtt = maxf(path.ws_rtt, path.rtt + 45.0)
	return await _until(func() -> bool: return host.using_direct(guest.mine) and guest.using_direct(1), "liaison directe dans les deux sens")

func _step(count: int) -> void:
	for _index in count:
		await physics_frame
		sim.step(DT, host.take_inputs())
		var state := sim.snapshot()
		state.time = 60.0 - sim.clock
		var privates := {}
		for id in host.roster:
			privates[id] = sim.private_state(id)
		host.broadcast(state, privates)
	await process_frame

func _effects(kind: String, source: int) -> Array[Dictionary]:
	return events.filter(func(event: Dictionary) -> bool:
		return event.kind == kind and event.spell == Spells.RASENGAN and event.id == source)

func _until(condition: Callable, message: String) -> bool:
	var deadline := Time.get_ticks_msec() + 4000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _check(condition.call(), message)

func _check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		printerr("ÉCHEC ", message)
	return condition
