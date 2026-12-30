extends SceneTree

const Prediction := preload("res://net/prediction.gd")
const Session := preload("res://net/session.gd")
const Wire := preload("res://net/wire.gd")
const TICK_MS := 1000.0 / 60.0
const FLIGHT_MS := 72.0
const SPEED := 7.0
# Version 0.3.13 mesurée sur les mêmes paquets v9 et la même horloge.
# Les colonnes donnent l’âge médian, son P95, le P95 de l’erreur de vitesse et les images figées.
const REFERENCE := {
	30: [[115.9, 129.2, 1.75, 0], [124.2, 173.1, 7.0, 85]],
	60: [[101.8, 110.8, 1.55, 0], [103.1, 114.5, 1.75, 0]],
}
# Retards variables dans une même trace, avec rafales TCP et arrivées ordonnées.
const JITTER_MS := [0.0, 6.0, -5.0, 2.0, 12.0, -2.0, 4.0, -3.0, 43.0, -5.0, 7.0, 0.0]

class ClientMesure extends Session:
	var packet := PackedByteArray()

	func _send(_id: int, bytes: PackedByteArray, _channel: int) -> void:
		packet = bytes

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_commandes()
	_test_camera()
	await _test_correction_locale()
	await _test_collisions()
	for step in [2, 1]:
		for burst in [false, true]:
			_test_rendu(step, burst)
	print("Latence — ", "OK" if failures == 0 else "ÉCHEC")
	quit(int(failures > 0))

func _test_commandes() -> void:
	var client := ClientMesure.new()
	client.phase = "game"
	client.mine = 2
	client.roster = {2: {}}
	var before: Array[float] = []
	var after: Array[float] = []
	var input := Session.IDLE_INPUT.duplicate()
	for tick in range(1, 61):
		input.move = Vector2.RIGHT if tick % 2 == 1 else Vector2.ZERO
		client.packet = PackedByteArray()
		client.send_input(input)
		# Simulation du trajet après l’envoi, à chaque décalage sur le cycle v8 de trois pas.
		before.append(FLIGHT_MS + ((3 - tick % 3) % 3) * TICK_MS)
		if client.packet.size() != Wire.INPUT_SIZE:
			continue
		var command := Wire.read_input(client.packet, 0)
		if not command.is_empty() and command.data.move == input.move and command.ticks.serial == tick:
			after.append(FLIGHT_MS)
	_expect(after.size() == 60 and Wire.INPUT_SIZE == 25, "chaque départ et arrêt part au pas courant, sur 25 octets")
	client.packet = PackedByteArray()
	client.send_input(input)
	_expect(client.packet.is_empty(), "une commande stable n’est pas renvoyée au premier pas")
	client.send_input(input)
	_expect(client.packet.size() == Wire.INPUT_SIZE, "une commande stable est répétée au second pas")
	# Le premier datagramme est perdu. Les angles du relâchement sont
	# ceux de la caméra courante, le tir doit conserver ceux du clic.
	input.punch=true
	input.yaw=-.48
	input.pitch=.28
	client.send_input(input)
	var front:int=client.serial
	input.punch=false
	input.yaw=1.42
	input.pitch=-.22
	client.send_input(input)
	var retry=Wire.read_input(client.packet,0)
	_expect(retry.ticks.punch==front and retry.ticks.punch_angles.distance_to(Vector2(-.48,.28))<.0002 and absf(retry.data.yaw-1.42)<.0002, "visée de l'appui conservée après perte du premier paquet")
	var invalid:PackedByteArray=client.packet.duplicate()
	invalid[19]=Wire.RETRY_TICKS+1
	_expect(Wire.read_input(invalid,0).is_empty(),"refus d'un front périmé")
	invalid=client.packet.duplicate()
	invalid.encode_s16(23,16385)
	_expect(Wire.read_input(invalid,0).is_empty(),"refus d'une inclinaison de tir hors bornes")
	print("Commande de mouvement, trajet simulé (médiane / maximum) v8 %.1f / %.1f ms, v9 %.1f / %.1f ms" % [
		_percentile(before, 0.5), before.max(), _percentile(after, 0.5), after.max()])
	client.tunnel.free()
	client.free()

func _test_camera() -> void:
	var camera := Prediction.new()
	root.add_child(camera)
	camera.setup(1)
	camera.receive(_state(0.0, false), 1, 0, 1000.0)
	var right := Session.IDLE_INPUT.duplicate()
	right.move = Vector2.RIGHT
	for serial in range(1, 7):
		camera.predict(TICK_MS / 1000.0, right, {}, serial)
	camera.body.position = Vector3(0.84, 0.0, 0.0)
	camera.body.velocity = Vector3.RIGHT * SPEED
	var incoming := _state(33.333, false)
	camera.receive(incoming, 1, 0, 1033.333)
	_expect(incoming.players[1].pos == camera.body.position and camera.correction == Vector3.ZERO,
		"un mouvement en transit reste prédit pendant que l’hôte est encore immobile")
	camera.history[1] = {"pos": Vector3(0.2, 0.0, 0.0), "vel": Vector3.RIGHT * SPEED, "drive_since": 1}
	var corrected := _state(66.667, false)
	corrected.players[1].pos.x = 0.45
	corrected.players[1].vel.x = SPEED
	camera.receive(corrected, 1, 1, 1066.667)
	_expect(is_equal_approx(camera.correction.x, 0.25), "la correction compare les positions au même accusé")
	# Une partie de cette correction a déjà été appliquée aux états en attente.
	camera.correction.x = 0.1
	camera.history[3] = {"pos": Vector3(0.583333, 0.0, 0.0), "vel": Vector3.RIGHT * SPEED, "drive_since": 1}
	var held_ack := _state(100.0, false)
	held_ack.players[1].pos.x = 0.683333
	held_ack.players[1].vel.x = SPEED
	camera.receive(held_ack, 1, 1, 1100.0)
	_expect(is_equal_approx(camera.correction.x, 0.1), "l’hôte peut avancer sous le même ordre sans doubler une correction")
	var left := right.duplicate()
	left.move = Vector2.LEFT
	camera.predict(TICK_MS / 1000.0, left, {}, 7)
	var pose_before := camera.body.position
	var velocity_before := camera.body.velocity
	var correction_before := camera.correction.x
	var pushed := _state(166.667, false)
	pushed.players[1].pos.x = 1.550002
	pushed.players[1].vel.x = SPEED
	camera.receive(pushed, 1, 1, 1166.667)
	_expect(is_equal_approx(camera.correction.x, correction_before + 0.4) and camera.body.position == pose_before,
		"un déplacement de l’hôte sous le même accusé s’ajoute à la correction sans décaler la caméra d’un coup")
	var accepted := _state(200.0, false)
	accepted.players[1].pos = camera.history[6].pos
	accepted.players[1].vel = -velocity_before
	camera.receive(accepted, 1, 6, 1200.0)
	_expect(camera.body.velocity == velocity_before and camera.correction == Vector3.ZERO,
		"un accusé ancien ne remplace pas la vitesse d’un changement de direction prédit")
	var teleported := _state(233.333, false)
	teleported.players[1].pos.x = 12.0
	camera.receive(teleported, 1, 6, 1233.333)
	_expect(camera.body.position == teleported.players[1].pos and camera.correction == Vector3.ZERO,
		"la téléportation de l’hôte s’applique sans glissement")
	var held := _state(266.667, false)
	held.players[1].barrage_locked = true
	held.players[1].pos.x = 12.0
	camera.receive(held, 1, 6, 1266.667)
	camera.predict(TICK_MS / 1000.0, right, held.players[1], 8)
	_expect(camera.body.barrage_locked and camera.body.position == held.players[1].pos and camera.history.is_empty(),
		"l’immobilisation de l’hôte bloque la prédiction")
	camera.free()

func _test_correction_locale() -> void:
	var ground := _obstacle(Vector3(0.0, -0.5, 0.0), Vector3(12.0, 1.0, 12.0))
	var prediction := Prediction.new()
	root.add_child(prediction)
	prediction.setup(1)
	await physics_frame
	await process_frame
	prediction.receive(_state(0.0, false), 1, 0, 1000.0)
	var pushed := _state(TICK_MS * 2.0, false)
	pushed.players[1].pos.x = 1.0
	prediction.receive(pushed, 1, 0, 1000.0 + TICK_MS * 2.0)
	var previous := 0.0
	var previous_speed := 0.0
	var first_step := 0.0
	var peak_change := 0.0
	var settled := INF
	for serial in range(1, 37):
		prediction.predict(TICK_MS / 1000.0, Session.IDLE_INPUT, pushed.players[1], serial)
		var next := prediction.body.position.x
		var speed := (next - previous) / (TICK_MS / 1000.0)
		if serial == 1:
			first_step = next
		peak_change = maxf(peak_change, absf(speed - previous_speed))
		if next >= 0.9 and settled == INF:
			settled = serial * TICK_MS
		previous = next
		previous_speed = speed
	print("Correction locale de 1 m. Premier pas %.1f cm, variation max %.2f m/s en un pas, 90 %% corrigés en %.1f ms" % [
		first_step * 100.0, peak_change, settled])
	_expect(first_step <= 0.02 and peak_change < 2.0 and settled <= 350.0,
		"la correction locale monte progressivement en vitesse et résorbe 90 % de l’écart en 350 ms")
	prediction.free()
	ground.free()

func _test_collisions() -> void:
	var ground := _obstacle(Vector3(0.0, -0.5, 0.0), Vector3(12.0, 1.0, 12.0))
	var wall := _obstacle(Vector3(0.8, 1.0, 0.0), Vector3(0.2, 2.0, 8.0))
	var prediction := Prediction.new()
	root.add_child(prediction)
	prediction.setup(1)
	await physics_frame
	await process_frame
	var local := _state(0.0, false)
	prediction.receive(local, 1, 0, 1000.0)
	var pushed := _state(33.333, false)
	pushed.players[1].pos.x = 1.0
	prediction.receive(pushed, 1, 0, 1033.333)
	_expect(prediction.correction.x > 0.99, "un déplacement de l’hôte se corrige même sans commande récente")
	var max_x := 0.0
	for serial in range(1, 36):
		prediction.predict(TICK_MS / 1000.0, Session.IDLE_INPUT, local.players[1], serial)
		max_x = maxf(max_x, prediction.body.position.x)
	_expect(max_x > 0.20 and max_x <= 0.37 and is_zero_approx(prediction.correction.x),
		"une correction locale s’arrête au mur et abandonne sa composante bloquée")
	var start := _state(66.667)
	start.players[2].pos.x = 0.066667
	var end := _state(100.0)
	end.players[2].pos.x = 0.3
	prediction.receive(start, 1, 0, 1066.667)
	prediction.receive(end, 1, 0, 1100.0)
	var extrapolated: float = prediction.interpolate(end, 1, 1220.0).players[2].pos.x
	_expect(extrapolated > 0.30 and extrapolated <= 0.39, "l’extrapolation d’un adversaire tient compte du mur")
	var stopped := _state(133.333)
	stopped.players[2].pos.x = 0.35
	stopped.players[2].vel = Vector3.ZERO
	prediction.receive(stopped, 1, 0, 1220.0)
	var still: float = prediction.interpolate(stopped, 1, 1310.0).players[2].pos.x
	_expect(is_equal_approx(still, 0.35), "un adversaire arrêté sur le dernier état ne continue pas d’avancer")
	var jumped := _state(150.0)
	jumped.players[2].pos.x = 5.0
	prediction.receive(jumped, 1, 0, 1311.0)
	_expect(is_equal_approx(prediction.interpolate(jumped, 1, 1312.0).players[2].pos.x, 5.0),
		"la téléportation distante efface la trajectoire précédente")
	var pinned := _state(166.667)
	pinned.players[1].pos.x = 0.34
	pinned.players[2].pos.x = 5.25
	for id in [1, 2]:
		pinned.players[id].pin = 0.6
		pinned.players[id].pin_normal = Vector3.LEFT
	var payload := Wire.snapshot(1, 1, pinned)
	payload.append_array(Wire.personal({}))
	var decoded := Wire.read_snapshot(payload, 1, 0)
	prediction.receive(decoded.state, 1, 0, 1328.0)
	prediction.predict(TICK_MS / 1000.0, {"move": Vector2.LEFT, "dash": true}, decoded.state.players[1], 36)
	var locked := prediction.interpolate(decoded.state, 1, 1330.0)
	_expect(prediction.body.pin > 0.0 and prediction.body.pin_normal.is_equal_approx(Vector3.LEFT)
		and prediction.body.position.is_equal_approx(pinned.players[1].pos) and prediction.history.is_empty(),
		"la normale du plaquage reçue est conservée et les commandes locales sont bloquées")
	_expect(locked.players[2].pin > 0.0 and locked.players[2].pos.is_equal_approx(pinned.players[2].pos),
		"le plaquage distant remplace immédiatement les poses antérieures")
	var suspended := _state(200.0)
	for player: Dictionary in suspended.players.values():
		player.astre_locked = true
		player.grounded = false
		player.pos.y = 2.0
		player.vel = Vector3.UP * 6.0
	prediction.receive(suspended, 1, 0, 1361.0)
	prediction.predict(TICK_MS / 1000.0, {"move": Vector2.LEFT, "dash": true}, suspended.players[1], 37)
	_expect(prediction.body.astre_locked and prediction.body.position == suspended.players[1].pos and prediction.history.is_empty(),
		"l’astre bloque la commande locale pendant l’ascension")
	var rising := suspended.duplicate(true)
	rising.time -= 0.04
	for player: Dictionary in rising.players.values():
		player.pos.y = 2.24
	prediction.receive(rising, 1, 0, 1401.0)
	var rising_pose: Dictionary = prediction.interpolate(rising, 1, 1550.0).players[2]
	_expect(rising_pose.pos == rising.players[2].pos, "l’ascension d’un adversaire respecte les positions de l’hôte")
	var released := rising.duplicate(true)
	released.time -= 0.04
	for player: Dictionary in released.players.values():
		player.astre_locked = false
		player.vel = Vector3.DOWN * 8.0
	prediction.receive(released, 1, 0, 1551.0)
	prediction.predict(TICK_MS / 1000.0, {"move": Vector2.LEFT}, released.players[1], 38)
	_expect(not prediction.body.astre_locked and prediction.history.has(38), "la fin de l’astre rétablit la prédiction")
	prediction.free()
	wall.free()
	ground.free()

func _obstacle(center: Vector3, size: Vector3) -> StaticBody3D:
	var obstacle := StaticBody3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	var shape := CollisionShape3D.new()
	shape.shape = bounds
	obstacle.add_child(shape)
	obstacle.position = center
	root.add_child(obstacle)
	return obstacle

func _test_rendu(step: int, burst: bool) -> void:
	var prediction := Prediction.new()
	root.add_child(prediction)
	prediction.setup(1)
	var packets := _programme(step, burst)
	var current := {}
	var ages: Array[float] = []
	var speed_errors: Array[float] = []
	var held := 0
	var reversed := 0
	var last := -INF
	var render_step := TICK_MS / 4.0
	var last_serial := 0
	for frame in range(480 * 4):
		var now := frame * render_step
		while not packets.is_empty() and packets[0].arrives <= now:
			var delivery: Dictionary = packets.pop_front()
			var bytes := Wire.snapshot(1, delivery.serial, _state(delivery.stamp))
			bytes.append_array(Wire.personal({}))
			var decoded := Wire.read_snapshot(bytes, 1, last_serial)
			last_serial = decoded.serial
			current = decoded.state
			prediction.receive(current, 1, decoded.personal.ack, now)
		if current.is_empty():
			continue
		var x: float = prediction.interpolate(current, 1, now).players[2].pos.x
		if now >= 1000.0:
			var dx := x - last
			ages.append(now - x * 1000.0 / SPEED)
			speed_errors.append(absf(dx / (render_step * 0.001) - SPEED))
			held += int(absf(dx) < 0.00001)
			reversed += int(dx < -0.00001)
		last = x
	var hz := roundi(60.0 / step)
	var reference: Array = REFERENCE[hz][int(burst)]
	var median := _percentile(ages, 0.5)
	var p95 := _percentile(ages, 0.95)
	var speed_p95 := _percentile(speed_errors, 0.95)
	print("Référence v9 et rendu actuel à %d Hz, %s. Âge médian/P95 %.1f/%.1f → %.1f/%.1f ms, erreur vitesse P95 %.2f → %.2f m/s, figés %d → %d/%d, reculs %d" % [
		hz, "gigue et perte" if burst else "gigue", reference[0], reference[1], median, p95,
		reference[2], speed_p95, reference[3], held, ages.size(), reversed])
	_expect(median < reference[0] - 5.0 and p95 < reference[1] - 5.0,
		"le rendu gagne au moins 5 ms sur les deux mesures d’âge avec les mêmes paquets v9")
	_expect(speed_p95 < reference[2] and held <= reference[3] and reversed == 0,
		"le rendu sous gigue varie moins en vitesse, sans davantage d’arrêts ni reculs")
	prediction.free()

func _programme(step: int, burst: bool) -> Array[Dictionary]:
	var packets: Array[Dictionary] = []
	var arrives := 0.0
	for tick in range(0, 480, step):
		if burst and (tick % 72 == 38 or tick % 72 == 40):
			continue
		var stamp := tick * TICK_MS
		var jitter: float = JITTER_MS[(tick / 3) % JITTER_MS.size()]
		if burst and tick % 72 >= 42 and tick % 72 <= 44:
			jitter += 50.0
		arrives = maxf(arrives, stamp + FLIGHT_MS + jitter)
		packets.append({"stamp": stamp, "arrives": arrives, "serial": tick + 1})
	return packets

func _state(stamp: float, remote := true) -> Dictionary:
	var local := {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0,
		"hp": 100.0, "respawn": 0.0, "stun": 0.0, "anchor": 0.0, "pin": 0.0, "rewind": 0.0,
		"inv": 0.0, "barrage_locked": false, "grounded": true, "crouch": false}
	var players := {1: local}
	if remote:
		var other := local.duplicate()
		other.pos.x = stamp * SPEED / 1000.0
		other.vel.x = SPEED
		players[2] = other
	return {"time": 360.0 - stamp / 1000.0, "props": [], "players": players}

func _percentile(values: Array[float], percentile: float) -> float:
	if values.is_empty():
		return INF
	values.sort()
	return values[roundi((values.size() - 1) * percentile)]

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)
