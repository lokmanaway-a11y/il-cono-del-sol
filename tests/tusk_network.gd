extends SceneTree

const Session := preload("res://net/session.gd")
const Sim := preload("res://sim/sim.gd")
const Spells := preload("res://sim/spells.gd")
const DT := 1.0 / 60.0
const HOST_KIT := [0, 1, 2, 4, Spells.ASTRE]
const GUEST_KIT := [0, 1, 2, Spells.TUSK, Spells.ASTRE]

var host := Session.new()
var guest := Session.new()
var sim := Sim.new()
var snapshot := {}
var personal := {}
var events: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_attach(host, "Host")
	_attach(guest, "Guest")
	var direct := OS.get_cmdline_user_args().has("direct")
	host.direct_allowed = direct
	guest.direct_allowed = direct
	guest.frame.connect(func(state: Dictionary, private_state: Dictionary) -> void:
		snapshot = state
		personal = private_state)
	guest.effect.connect(events.append)
	if _check(host.host("Hôte", 0, false) and guest.join_room("127.0.0.1", "Invité", 1), "ouverture du salon local"):
		await _play(direct)
	guest.leave()
	host.leave()
	if not sim.is_inside_tree():
		sim.free()
	print("Tusk réseau (%s) — %s" % ["WebRTC direct" if direct else "WebSocket", "OK" if failures == 0 else "ÉCHEC"])
	quit(int(failures > 0))

func _attach(session: Node, branch_name: String) -> void:
	var branch := Node.new()
	branch.name = branch_name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	branch.add_child(session)

func _play(direct: bool) -> void:
	if not await _until(func() -> bool: return guest.phase == "lobby", "admission de l’invité"):
		return
	_check(not guest.ready_up([0, 1, 2, 4, Spells.TUSK], 1), "Tusk refusé comme ultime")
	_check(host.ready_up(HOST_KIT, 0) and guest.ready_up(GUEST_KIT, 1), "Tusk accepté comme pouvoir classique")
	if not await _until(func() -> bool: return host.kits.size() == 2, "validation des kits par l’hôte"):
		return
	_check(guest.kits.is_empty() and host.kits[guest.mine] == GUEST_KIT, "kit privé au salon")
	if direct:
		if not await _until(_direct_probed, "liaison WebRTC établie et sondée"):
			return
		# Les deux pairs du même moteur sondent le WebSocket et l’UDP à des
		# phases différentes. Donner la priorité au chemin testé dans ce scénario.
		for path in host._paths.values() + guest._paths.values():
			path.ws_rtt = maxf(path.ws_rtt, path.rtt + 30.0)
		var paths_open := func() -> bool: return host.using_direct(guest.mine) and guest.using_direct(1)
		if not await _until(paths_open, "liaison directe dans les deux sens"):
			return
	if not _check(host.launch(), "lancement de la partie") or not await _until(func() -> bool: return guest.phase == "game", "départ reçu"):
		return
	_check(guest.kits.is_empty(), "kit privé en partie")
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80, 1, 80)
	floor.add_child(shape)
	floor.position = Vector3(0, -0.5, 0)
	root.add_child(floor)
	root.add_child(sim)
	sim.fx.connect(host.send_fx)
	sim.start(host.roster, host.kits, [Vector3(0, 0.02, -6), Vector3(0, 0.02, 0)], [], false)
	var input := Session.IDLE_INPUT.duplicate()
	input.cast = Spells.TUSK
	host.send_input(input)
	await _step(3)
	_check(_count("cast") == 0 and snapshot.players[1].tusk == 0, "activation hors kit ignorée par l’hôte")
	guest.send_input(input)
	await _step(4)
	var loaded: Dictionary = snapshot.players[guest.mine]
	_check(_count("cast") == 1 and loaded.tusk == Spells.TUSK_MAX and loaded.tusk_time > 7.8 and loaded.tusk_time <= 8.0,
		"activation, munitions et durée reçues")
	_check(personal.cd.size() == Spells.CD.size() and personal.cd[Spells.TUSK] > 0.0 and sim.private_state(1).cd[Spells.TUSK] == 0.0,
		"recharge privée du seul lanceur")
	_check(not loaded.has("kit") and not loaded.has("cd") and not loaded.has("ult"), "instantané public sans données privées")
	input.cast = -1
	input.pitch = -0.1
	input.punch = true
	await _step(20, input)
	_check(_count("shot") == 1 and _count("impact") == 1 and _count("hit") == 1 and snapshot.players[guest.mine].tusk == 4,
		"un clic maintenu donne un seul tir, un impact et des dégâts")
	input.punch = false
	await _step(2, input)
	for remaining in range(3, -1, -1):
		input.yaw = 0.0
		input.punch = true
		guest.send_input(input)
		input.yaw = PI / 2.0
		input.punch = false
		guest.send_input(input)
		await _step(15, input)
		_check(snapshot.players[guest.mine].tusk == remaining, "clic bref répliqué, %d ongles restants" % remaining)
	_check(_count("shot") == Spells.TUSK_MAX and snapshot.players[guest.mine].tusk_time == 0.0,
		"cinq tirs distincts et état public remis à zéro")
	var shots := events.filter(func(event: Dictionary) -> bool: return event.kind == "shot" and event.spell == Spells.TUSK)
	_check(shots.all(func(event: Dictionary) -> bool: return event.b.z - event.a.z < -25.0), "le clic bref garde sa visée avant le relâchement")
	_check(events.all(func(event: Dictionary) -> bool: return event.kind != "punch"), "aucun coup de poing pendant Tusk")
	if direct:
		_check(host._paths[guest.mine].received > 0 and guest._paths[1].received > 0, "datagrammes de jeu dans les deux sens")

func _direct_probed() -> bool:
	var paths := host._paths.values() + guest._paths.values()
	return paths.size() == 2 and paths.all(func(path: Variant) -> bool:
		return path.rtc.is_open() and path._samples >= 2 and path.ws_rtt >= 0.0)

func _step(count: int, controls := {}) -> void:
	for _index in count:
		if not controls.is_empty():
			guest.send_input(controls)
		await physics_frame
		sim.step(DT, host.take_inputs())
		var state := sim.snapshot()
		state.time = 60.0 - sim.clock
		host.broadcast(state, {1: sim.private_state(1), guest.mine: sim.private_state(guest.mine)})
	await process_frame

func _count(kind: String) -> int:
	return events.filter(func(event: Dictionary) -> bool: return event.spell == Spells.TUSK and event.kind == kind).size()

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
