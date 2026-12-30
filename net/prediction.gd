extends Node3D
# Réplique locale de déplacement. Elle n'exécute ni dégâts ni pouvoirs.
const Fighter = preload("res://sim/fighter.gd")
const EXTRAPOLATION_MS := 80.0
const EXTRAPOLATION_DISTANCE := 0.58
const COLLISIONS := 1 | 4
const POSITION_EPSILON := 0.06
const CORRECTION_ACCELERATION := 36.0
var body := Fighter.new()
var history := {}
var proxies: Array[StaticBody3D] = []
var _prop_positions := PackedVector3Array()
var _prop_rotations := PackedVector3Array()
var frames: Array[Dictionary] = []
var correction := Vector3.ZERO
var _correction_speed := 0.0
var _history_offset := Vector3.ZERO
var initialized := false
var last_ack := -1
var _locked := false
var _server_at := 0.0
var _server_position := Vector3.ZERO
var _server_velocity := Vector3.ZERO
var _server_grounded := false
var _ack_at := 0.0
var _unexplained_motion := Vector3.ZERO
var _latest_serial := -1
var _drive_since := 0
var _drive_direction := Vector3.ZERO
var _drive_flags := 0
var _interval_ms := 33.333
var _jitter_ms := 0.0
var _clock_offset := 0.0
var _render_delay := 14.0
var _render_at := -INF
var _last_render_ms := 0.0
var _standing_capsule := CapsuleShape3D.new()
var _crouching_capsule := CapsuleShape3D.new()
var _remote_sweep := PhysicsShapeQueryParameters3D.new()

func setup(id: int) -> void:
	body.id = id
	add_child(body)
	body.collision_mask = COLLISIONS
	_standing_capsule.height = Fighter.STAND - 0.04
	_crouching_capsule.height = Fighter.CROUCH - 0.04
	_standing_capsule.radius = Fighter.RADIUS - 0.02
	_crouching_capsule.radius = Fighter.RADIUS - 0.02
	_remote_sweep.collision_mask = COLLISIONS

# Répliques passives. La dynamique des voitures et caisses reste sur l’hôte.
func _update_props(props: Array) -> void:
	for i in props.size():
		if i >= proxies.size():
			var prop=preload("res://sim/prop.gd").new()
			prop.initialize(Vector3.ZERO,preload("res://world/kasumi.gd").prop_kind(i))
			var proxy=StaticBody3D.new()
			proxy.collision_layer=4
			proxy.collision_mask=0
			prop.remove_child(prop.collider)
			proxy.add_child(prop.collider)
			prop.free()
			add_child(proxy)
			proxies.append(proxy)
			_prop_positions.append(Vector3.INF)
			_prop_rotations.append(Vector3.INF)
		var pos: Vector3 = props[i].pos
		var rot: Vector3 = props[i].rot
		if _prop_positions[i] != pos or _prop_rotations[i] != rot:
			proxies[i].transform = Transform3D(Basis.from_euler(rot), pos)
			_prop_positions[i] = pos
			_prop_rotations[i] = rot

func receive(state: Dictionary, mine: int, ack: int, now := Time.get_ticks_usec() * 0.001) -> void:
	_update_props(state.props)
	var at := -float(state.time) * 1000.0
	_record_frame(state.players, mine, at, now)
	if not state.players.has(mine):
		return
	var p: Dictionary = state.players[mine]
	var astre_locked: bool = p.get("astre_locked", false)
	var locked: bool = p.respawn > 0.0 or p.pin > 0.0 or p.rewind > 0.0 or p.barrage_locked or astre_locked
	var elapsed := clampf((at - _server_at) * 0.001, 0.0, 0.25)
	# Un déplacement impossible entre deux états de l’hôte indique une rupture
	# (téléportation ou réapparition) et ne se corrige pas sur plusieurs images.
	var teleport: bool = initialized and p.pos.distance_to(_server_position) > 1.2 + 36.0 * elapsed
	var reset: bool = not initialized or locked or _locked or teleport or body.inverted != (p.inv > 0.0)
	if reset:
		_snap(p)
		_ack_at = at
	else:
		_reconcile(p, ack, at, elapsed)
	if p.stun > 0.0 and body.stun <= 0.0:
		body.velocity = p.vel
	if ack > last_ack:
		for key in history.keys():
			if key > ack:
				break
			history.erase(key)
	last_ack = maxi(last_ack, ack)
	_locked = locked
	_server_at = at
	_server_position = p.pos
	_server_velocity = p.vel
	_server_grounded = p.grounded
	for key in ["inv", "stun", "anchor", "pin", "respawn", "hp"]:
		body.set(key, p[key])
	body.pin_normal = p.get("pin_normal", Vector3.ZERO)
	body.barrage_locked = p.barrage_locked
	body.astre_locked = astre_locked
	var tusk: int = p.get("tusk", 0)
	var rasengan: float = p.get("rasengan", 0.0)
	if tusk > 0 and body.tusk == 0:
		body.equip_tusk()
	elif rasengan > 0.0 and body.rasengan <= 0.0:
		body.equip_rasengan()
	body.tusk = tusk
	body.tusk_time = p.get("tusk_time", 0.0)
	body.rasengan = rasengan
	# Un instantané rafraîchit les dégâts et les états, mais ne remet pas la
	# caméra à une ancienne position avant le prochain pas de prédiction.
	if not reset:
		_show_prediction(p)

func _reconcile(p: Dictionary, ack: int, at: float, elapsed: float) -> void:
	if ack < last_ack:
		return
	if ack > last_ack:
		_ack_at = at
		_unexplained_motion = Vector3.ZERO
		if history.has(ack):
			var sample: Dictionary = history[ack]
			_set_correction(p.pos - _history_position(sample))
			var delta_vel: Vector3 = p.vel - sample.vel
			# Une nouvelle direction prédite peut encore être en transit.
			if _drive_since <= ack and delta_vel.length_squared() > 16.0 and body.velocity.distance_squared_to(sample.vel) < 9.0:
				body.velocity += delta_vel.limit_length(8.0) * 0.4
		return
	if elapsed <= 0.0:
		return
	if _latest_serial <= ack:
		_set_correction(p.pos - body.position)
		return
	# L’hôte continue de simuler le dernier ordre même si l’accusé ne bouge
	# pas. Comparer au pas correspondant tant que la conduite est identique.
	var extra_steps := roundi((at - _ack_at) * 0.001 * Engine.physics_ticks_per_second)
	var continued: Dictionary = history.get(ack + extra_steps, {})
	if not continued.is_empty() and continued.drive_since <= ack:
		_set_correction(p.pos - _history_position(continued))
		_unexplained_motion = Vector3.ZERO
		return
	# Les ordres différents restent prédits. Le déplacement supplémentaire
	# de l’hôte révèle encore un recul ou une poussée pendant leur transit.
	var expected := (_server_velocity + Vector3(p.vel)) * (0.5 * elapsed)
	if _server_grounded and p.grounded:
		expected.y = 0.0
	_unexplained_motion += p.pos - _server_position - expected
	if _unexplained_motion.length() > POSITION_EPSILON:
		correction += _unexplained_motion
		_unexplained_motion = Vector3.ZERO

func _set_correction(delta: Vector3) -> void:
	if delta.dot(correction) <= 0.0:
		_correction_speed = 0.0
	correction = delta if delta.length() > POSITION_EPSILON else Vector3.ZERO

func _history_position(sample: Dictionary) -> Vector3:
	var offset: Vector3 = sample.get("offset", _history_offset)
	return sample.pos + (_history_offset - offset)

func _snap(p: Dictionary) -> void:
	body.reset_to(p.pos)
	body.collision_mask = COLLISIONS
	if p.inv > 0:
		body.set_inverted(true)
	body._set_crouch(p.crouch)
	body.position = p.pos
	body.velocity = p.vel
	body.yaw = p.yaw
	body.pitch = p.pitch
	body.force_update_transform()
	correction = Vector3.ZERO
	_correction_speed = 0.0
	_history_offset = Vector3.ZERO
	_unexplained_motion = Vector3.ZERO
	_drive_since = _latest_serial + 1
	history.clear()
	initialized = true

func predict(dt: float, input: Dictionary, p: Dictionary, serial: int) -> void:
	if not initialized or _locked:
		return
	body.update_timers(dt)
	body.move_tick(dt,input)
	_latest_serial = serial
	var direction := body.move_direction(input.get("move", Vector2.ZERO))
	var flags := int(input.get("run", false)) | (int(input.get("crouch", false)) << 1) | (int(input.get("climb", false)) << 2)
	if flags != _drive_flags or direction.distance_squared_to(_drive_direction) > 0.000225 or input.get("jump", false) or input.get("dash", false):
		_drive_since = serial
		_drive_direction = direction
		_drive_flags = flags
	var distance := correction.length()
	var acceleration_step := CORRECTION_ACCELERATION * dt
	# Garder assez de distance pour ralentir sans saut sur le dernier pas.
	var braking_speed := sqrt(2.0 * CORRECTION_ACCELERATION * distance + acceleration_step ** 2 * 0.25) - acceleration_step * 0.5
	var speed := minf(braking_speed, minf(10.0, distance * 14.0))
	_correction_speed = minf(braking_speed, move_toward(_correction_speed, speed, acceleration_step))
	var shift := correction.limit_length(_correction_speed * dt)
	if shift.length_squared() > 0.000001:
		var before := body.position
		var hit := body.move_and_collide(shift)
		var applied := body.position - before
		correction -= applied
		if hit and correction.dot(hit.get_normal()) < 0.0:
			correction = correction.slide(hit.get_normal())
		# Le cumul décale les pas encore sans accusé sans réécrire leur historique.
		_history_offset += applied
	history[serial] = {"pos": body.position, "vel": body.velocity, "drive_since": _drive_since, "offset": _history_offset}
	if history.size() > 180:
		history.erase(history.keys()[0])
	_show_prediction(p)

func _show_prediction(p: Dictionary) -> void:
	p.pos = body.position
	p.vel = body.velocity
	p.yaw = body.yaw
	p.pitch = body.pitch
	p.grounded = body.is_on_floor() and not body.suppress_floor
	p.air_jump = body.air_jump_used
	p.wall_mode = body.wall_mode
	p.wall_normal = body.wall_normal
	p.crouch = body.crouch
	p.sliding = body.slide > 0.
	p.dashing = body.dash_timer > 1.06
	p.charge = body.charge
	p.mantle = body.mantle
	p.vault = body.mantle_vault
	p.high_ledge = body.high_ledge

func _record_frame(players: Dictionary, mine: int, at: float, now: float) -> void:
	var transit := now - at
	if frames.is_empty():
		_clock_offset = transit
	else:
		var previous: Dictionary = frames.back()
		var span: float = at - previous.at
		if span <= 0.0:
			return
		var cadence := clampf(span, 1000.0 / 60.0, 1000.0 / 30.0)
		_interval_ms = lerpf(_interval_ms, cadence, 0.28 if cadence < _interval_ms else 0.035)
		# L’heure de réception ne suit les rafales que par la marge de gigue.
		_clock_offset += clampf((transit - _clock_offset) * (0.35 if transit < _clock_offset else 0.015), -6.0, 3.0)
		_jitter_ms = lerpf(_jitter_ms, clampf(transit - _clock_offset, 0.0, 100.0), 0.08)
		for id in previous.players:
			if not players.has(id):
				continue
			var start: Dictionary = previous.players[id]
			var end: Dictionary = players[id]
			if start.pos.distance_to(end.pos) > 1.2 + 0.036 * span or _motion_mode(start) != _motion_mode(end):
				for sample in frames:
					sample.players.erase(id)
	var remote := players.duplicate()
	remote.erase(mine)
	frames.append({"at": at, "players": remote, "extensions": {}})
	if frames.size() > 10:
		frames.pop_front()

func _motion_mode(player: Dictionary) -> int:
	return int(player.respawn > 0.0) | (int(player.pin > 0.0) << 1) | (int(player.rewind > 0.0) << 2) \
		| (int(player.barrage_locked) << 3) | (int(player.inv > 0.0) << 4) | (int(player.get("astre_locked", false)) << 5)

func interpolate(state: Dictionary, mine: int, now := Time.get_ticks_usec() * 0.001) -> Dictionary:
	if frames.size() < 2:
		return state
	var delay := clampf(_interval_ms * 0.55 + _jitter_ms * 0.82, 12.0, 80.0)
	var latest: Dictionary = frames.back()
	var limit: float = latest.at + EXTRAPOLATION_MS
	if _render_at == -INF or now - _last_render_ms > 250.0:
		_render_delay = delay
		_render_at = minf(now - _clock_offset - _render_delay, limit)
	else:
		var dt := maxf(0.0, now - _last_render_ms)
		_render_delay = move_toward(_render_delay, delay, dt * 0.018)
		var phase := now - _clock_offset - _render_delay - (_render_at + dt)
		# La phase se recale en douceur et ne change jamais le sens de lecture.
		var adjusted := signf(phase) * maxf(0.0, absf(phase) - 1.5)
		var pace := clampf(1.0 + adjusted / 180.0, 0.90, 1.10)
		var remaining := maxf(0.0, limit - _render_at)
		_render_at += minf(remaining, dt * minf(pace, remaining / 12.0))
	_last_render_ms = now
	var a: Dictionary = frames[0]
	var b: Dictionary = frames[1]
	for i in range(1,frames.size()):
		a=frames[i-1]
		b=frames[i]
		if b.at >= _render_at:
			break
	var weight := clampf((_render_at - a.at) / (b.at - a.at), 0.0, 1.0)
	var ahead := clampf((_render_at - b.at) / EXTRAPOLATION_MS, 0.0, 1.0)
	var result := state.duplicate()
	result.players = state.players.duplicate()
	for id in result.players:
		if id == mine or not a.players.has(id) or not b.players.has(id):
			continue
		var start: Dictionary = a.players[id]
		var end: Dictionary = b.players[id]
		var sampled := start if weight < 1.0 else end
		if start.pos == end.pos and start.yaw == end.yaw and start.pitch == end.pitch:
			result.players[id] = sampled
			continue
		var render := sampled.duplicate()
		render.pos = start.pos.lerp(end.pos, weight)
		if ahead > 0.0:
			if not b.extensions.has(id):
				b.extensions[id] = _remote_extension(start, end, (b.at - a.at) * 0.001)
			var extension: Dictionary = b.extensions[id]
			render.pos += extension.motion * minf(ahead, extension.fraction)
		render.yaw = lerp_angle(start.yaw, end.yaw, weight)
		render.pitch = lerpf(start.pitch, end.pitch, weight)
		result.players[id] = render
	return result

func _remote_extension(start: Dictionary, end: Dictionary, elapsed: float) -> Dictionary:
	var extension := {"motion": Vector3.ZERO, "fraction": 0.0}
	if end.respawn > 0.0 or end.rewind > 0.0 or end.pin > 0.0 or end.barrage_locked or end.get("astre_locked", false):
		return extension
	var velocity: Vector3 = end.vel
	var travelled: Vector3 = end.pos - start.pos
	if end.grounded:
		velocity.y = 0.0
		travelled.y = 0.0
	# Prolonger seulement un mouvement confirmé par deux positions. La part
	# extrapolée s’arrête devant les obstacles statiques et les objets répliqués.
	if velocity.length_squared() < 0.01 or travelled.length_squared() < 0.0001:
		return extension
	if travelled.normalized().dot(velocity.normalized()) < 0.8 or travelled.length() < velocity.length() * elapsed * 0.5:
		return extension
	var motion := velocity * (EXTRAPOLATION_MS * 0.001)
	var distance_fraction := minf(1.0, EXTRAPOLATION_DISTANCE / motion.length())
	var up := Vector3.DOWN if end.inv > 0.0 else Vector3.UP
	var height := Fighter.CROUCH if end.crouch else Fighter.STAND
	_remote_sweep.shape = _crouching_capsule if end.crouch else _standing_capsule
	_remote_sweep.transform = Transform3D(Basis.IDENTITY, end.pos + up * (height * 0.5))
	_remote_sweep.motion = motion * distance_fraction
	var sweep := get_world_3d().direct_space_state.cast_motion(_remote_sweep)
	return {"motion": motion, "fraction": sweep[0] * distance_fraction}
