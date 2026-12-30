extends SceneTree

const Prediction := preload("res://net/prediction.gd")
const Session := preload("res://net/session.gd")
const Wire := preload("res://net/wire.gd")
const TICK_MS := 1000.0 / 60.0
const FLIGHT_MS := 72.0
const SPEED := 7.0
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
	_test_rendu()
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
	_expect(after.size() == 60 and Wire.INPUT_SIZE == 33, "chaque départ et arrêt part au pas courant, sur 33 octets")
	client.packet = PackedByteArray()
	client.send_input(input)
	_expect(client.packet.is_empty(), "une commande stable n’est pas renvoyée au premier pas")
	client.send_input(input)
	_expect(client.packet.size() == Wire.INPUT_SIZE, "une commande stable est répétée au second pas")
	print("Commande de mouvement, trajet simulé (médiane / maximum) v8 %.1f / %.1f ms, v9 %.1f / %.1f ms" % [
		_percentile(before, 0.5), before.max(), _percentile(after, 0.5), after.max()])
	client.tunnel.free()
	client.free()

func _test_camera() -> void:
	var camera := Prediction.new()
	root.add_child(camera)
	camera.setup(1, 0)
	camera.receive(_state(0.0, false), 1, 0, 1000.0)
	camera.body.position = Vector3(0.84, 0.0, 0.0)
	camera.body.velocity = Vector3.RIGHT * SPEED
	var incoming := _state(33.333, false)
	var original_pos: Vector3 = incoming.players[1].pos
	var old_camera_error := camera.body.position.distance_to(original_pos)
	camera.receive(incoming, 1, 0, 1033.333)
	var camera_error: float = incoming.players[1].pos.distance_to(camera.body.position)
	_expect(is_zero_approx(camera_error) and incoming.players[1].vel == camera.body.velocity,
		"un instantané sans nouvel accusé conserve la pose prédite")
	camera.history[1] = {"pos": Vector3(0.2, 0.0, 0.0), "vel": Vector3.RIGHT * SPEED}
	var corrected := _state(66.667, false)
	corrected.players[1].pos.x = 0.45
	camera.receive(corrected, 1, 1, 1066.667)
	_expect(is_equal_approx(camera.correction.x, 0.25), "la correction compare les positions au même accusé")
	camera.correction.x = 0.1
	camera.receive(_state(100.0, false), 1, 1, 1100.0)
	_expect(is_equal_approx(camera.correction.x, 0.1), "un accusé répété ne répète pas la correction")
	var teleported := _state(133.333, false)
	teleported.players[1].pos.x = 12.0
	camera.receive(teleported, 1, 1, 1133.333)
	_expect(camera.body.position == teleported.players[1].pos and camera.correction == Vector3.ZERO,
		"la téléportation de l’hôte s’applique sans glissement")
	var held := _state(166.667, false)
	held.players[1].barrage_locked = true
	held.players[1].pos.x = 12.0
	camera.receive(held, 1, 1, 1166.667)
	camera.predict(TICK_MS / 1000.0, Session.IDLE_INPUT, held.players[1], 2)
	_expect(camera.body.barrage_locked and camera.body.position == held.players[1].pos and camera.history.is_empty(),
		"l’immobilisation de l’hôte bloque la prédiction")
	print("Recul à la réception d’un instantané sans accusé v8 %.2f m, v9 %.2f m" % [old_camera_error, camera_error])
	camera.free()

func _test_rendu() -> void:
	var prediction := Prediction.new()
	root.add_child(prediction)
	prediction.setup(1, 0)
	var v8 := _programme(3)
	var v9 := _programme(2)
	var old_frames: Array[Dictionary] = []
	var current := {}
	var before: Array[float] = []
	var after: Array[float] = []
	var old_hold := 0
	var new_hold := 0
	var last_before := -INF
	var last_after := -INF
	for step in range(480 * 4):
		var now := step * TICK_MS / 4.0
		while not v8.is_empty() and v8[0].arrives <= now:
			var delivered: Dictionary = v8.pop_front()
			old_frames.append({"at": now, "x": delivered.stamp * SPEED / 1000.0})
			while old_frames.size() > 2 and (old_frames[1].at < now - 100.0 or old_frames.size() > 10):
				old_frames.pop_front()
		while not v9.is_empty() and v9[0].arrives <= now:
			var delivered: Dictionary = v9.pop_front()
			current = _state(delivered.stamp)
			prediction.receive(current, 1, 0, now)
		if now < 1000.0:
			continue
		var old_x := _rendu_v8(old_frames, now)
		var new_x: float = prediction.interpolate(current, 1, now).players[2].pos.x
		before.append(now - old_x * 1000.0 / SPEED)
		after.append(now - new_x * 1000.0 / SPEED)
		old_hold += int(is_equal_approx(last_before, old_x))
		new_hold += int(is_equal_approx(last_after, new_x))
		last_before = old_x
		last_after = new_x
	var old_p95 := _percentile(before, 0.95)
	var new_p95 := _percentile(after, 0.95)
	print("Âge du rendu distant, trajet simulé (médiane / P95) v8 %.1f / %.1f ms, v9 %.1f / %.1f ms" % [
		_percentile(before, 0.5), old_p95, _percentile(after, 0.5), new_p95])
	print("Échantillons figés sur mouvement continu v8 %d/%d, v9 %d/%d" % [old_hold, before.size(), new_hold, after.size()])
	_expect(new_p95 <= old_p95 - 35.0, "gain d’au moins 35 ms au P95 du rendu distant sur la trace")
	_expect(new_hold <= old_hold + 2, "la réduction du tampon conserve la fluidité sous gigue")
	prediction.free()

func _programme(step: int) -> Array[Dictionary]:
	var packets: Array[Dictionary] = []
	var arrives := 0.0
	for tick in range(0, 480, step):
		var stamp := tick * TICK_MS
		var jitter: float = JITTER_MS[(tick / 3) % JITTER_MS.size()]
		arrives = maxf(arrives, stamp + FLIGHT_MS + jitter)
		packets.append({"stamp": stamp, "arrives": arrives})
	return packets

func _rendu_v8(frames: Array[Dictionary], now: float) -> float:
	# Algorithme v8 sur la même horloge simulée, avant modification des arrivées et du tampon.
	var target := now - 100.0
	var first: Dictionary = frames[0]
	var second: Dictionary = frames[1]
	for index in range(1, frames.size()):
		first = frames[index - 1]
		second = frames[index]
		if second.at >= target:
			break
	return lerpf(first.x, second.x, clampf((target - first.at) / maxf(1.0, second.at - first.at), 0.0, 1.0))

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
