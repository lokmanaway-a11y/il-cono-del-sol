extends Node3D
# Réplique locale de déplacement. Elle n'exécute ni dégâts ni pouvoirs.
const Fighter = preload("res://sim/fighter.gd")
const EXTRAPOLATION_MS := 60.0
const EXTRAPOLATION_DISTANCE := 0.42
const COLLISIONS := 1 | 4
const POSITION_EPSILON := 0.06
var body := Fighter.new()
var history := {}
var proxies: Array[StaticBody3D] = []
var frames: Array[Dictionary] = []
var correction := Vector3.ZERO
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
var _render_at := -INF
var _last_render_ms := 0.0
var _standing_capsule := CapsuleShape3D.new()
var _crouching_capsule := CapsuleShape3D.new()
var _remote_sweep := PhysicsShapeQueryParameters3D.new()

func setup(id: int, pact: int) -> void:
	body.id = id
	body.pact = pact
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
		proxies[i].transform=Transform3D(Basis.from_euler(props[i].rot),props[i].pos)

func receive(state: Dictionary, mine: int, ack: int, now := float(Time.get_ticks_msec())) -> void:
	_update_props(state.props)
	var at := -float(state.time) * 1000.0
	_record_frame(state.players, mine, at, now)
	if not state.players.has(mine):
		return
	var p: Dictionary = state.players[mine]
	var locked: bool = p.respawn > 0.0 or p.pin > 0.0 or p.rewind > 0.0 or p.barrage_locked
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
	for key in history.keys():
		if key <= ack:
			history.erase(key)
	last_ack = maxi(last_ack, ack)
	_locked = locked
	_server_at = at
	_server_position = p.pos
	_server_velocity = p.vel
	_server_grounded = p.grounded
	for key in ["inv", "stun", "anchor", "pin", "respawn", "hp"]:
		body.set(key, p[key])
	body.barrage_locked = p.barrage_locked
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
			_set_correction(p.pos - sample.pos)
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
		_set_correction(p.pos - continued.pos)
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
	correction = delta if delta.length() > POSITION_EPSILON else Vector3.ZERO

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
	if flags != _drive_flags or not direction.is_equal_approx(_drive_direction) or input.get("jump", false) or input.get("dash", false):
		_drive_since = serial
		_drive_direction = direction
		_drive_flags = flags
	var shift := (correction * (1.0 - exp(-12.0 * dt))).limit_length(10.0 * dt)
	if shift.length_squared() > 0.000001:
		var before := body.position
		var hit := body.move_and_collide(shift)
		var applied := body.position - before
		correction -= applied
		if hit and correction.dot(hit.get_normal()) < 0.0:
			correction = correction.slide(hit.get_normal())
		# Les positions encore sans accusé sont déjà corrigées dans le corps.
		# Reporter ce décalage évite de commander la même correction deux fois.
		for sample: Dictionary in history.values():
			sample.pos += applied
	history[serial] = {"pos": body.position, "vel": body.velocity, "drive_since": _drive_since}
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
		_interval_ms = lerpf(_interval_ms, clampf(span, 1000.0 / 60.0, 1000.0 / 30.0), 0.20)
		# L’heure de réception ne suit les rafales que par la marge de gigue.
		_clock_offset += clampf((transit - _clock_offset) * (0.35 if transit < _clock_offset else 0.015), -6.0, 3.0)
		_jitter_ms = lerpf(_jitter_ms, clampf(transit - _clock_offset, 0.0, 100.0), 0.14)
		for id in previous.players:
			if not players.has(id):
				continue
			var start: Dictionary = previous.players[id]
			var end: Dictionary = players[id]
			if start.pos.distance_to(end.pos) > 1.2 + 0.036 * span or (start.respawn > 0.0) != (end.respawn > 0.0):
				for sample in frames:
					sample.players.erase(id)
	var remote := players.duplicate()
	remote.erase(mine)
	frames.append({"at": at, "players": remote, "extensions": {}})
	if frames.size() > 10:
		frames.pop_front()

func interpolate(state: Dictionary, mine: int, now := float(Time.get_ticks_msec())) -> Dictionary:
	if frames.size() < 2:
		return state
	var delay := clampf(_interval_ms * 0.60 + _jitter_ms * 1.20, 12.0, 80.0)
	var latest: Dictionary = frames.back()
	var limit: float = latest.at + EXTRAPOLATION_MS
	var target := minf(now - _clock_offset - delay, limit)
	if _render_at == -INF or now - _last_render_ms > 250.0:
		_render_at = target
	else:
		var dt := maxf(0.0, now - _last_render_ms)
		# Laisser l’horloge converger vers la cible sans reculer. En fin de
		# trajectoire connue, ralentir progressivement avant de devoir attendre.
		var pace := clampf(1.0 + (target - _render_at - dt) / EXTRAPOLATION_MS, 0.78, 1.22)
		var remaining := maxf(0.0, limit - _render_at)
		_render_at += minf(remaining, dt * minf(pace, remaining / 8.0))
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
		var render := (start if weight < 1.0 else end).duplicate()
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
	if end.respawn > 0.0 or end.rewind > 0.0 or end.pin > 0.0 or end.barrage_locked:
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
