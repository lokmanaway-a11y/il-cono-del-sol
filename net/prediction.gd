extends Node3D
# Réplique locale de déplacement. Elle n'exécute ni dégâts ni pouvoirs.
const Fighter = preload("res://sim/fighter.gd")
const EXTRAPOLATION_MS := 30.0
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
var _interval_ms := 33.333
var _jitter_ms := 0.0
var _clock_offset := 0.0
var _render_at := -INF
var _last_render_ms := 0.0

func setup(id: int, pact: int) -> void:
	body.id = id
	body.pact = pact
	add_child(body)
	body.collision_mask = 1 | 4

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
	elif ack > last_ack and history.has(ack):
		var sample: Dictionary = history[ack]
		var delta_pos: Vector3 = p.pos - sample.pos
		var delta_vel: Vector3 = p.vel - sample.vel
		correction = delta_pos if delta_pos.length() > POSITION_EPSILON else Vector3.ZERO
		if delta_vel.length_squared() > 16.0 and body.velocity.distance_squared_to(sample.vel) < 9.0:
			body.velocity += delta_vel.limit_length(8.0) * 0.4
	if p.stun > 0.0 and body.stun <= 0.0:
		body.velocity = p.vel
	for key in history.keys():
		if key <= ack:
			history.erase(key)
	last_ack = maxi(last_ack, ack)
	_locked = locked
	_server_at = at
	_server_position = p.pos
	for key in ["inv", "stun", "anchor", "pin", "respawn", "hp"]:
		body.set(key, p[key])
	body.barrage_locked = p.barrage_locked
	# Un instantané rafraîchit les dégâts et les états, mais ne remet pas la
	# caméra à une ancienne position avant le prochain pas de prédiction.
	if not reset:
		_show_prediction(p)

func _snap(p: Dictionary) -> void:
	body.reset_to(p.pos)
	body.collision_mask = 1 | 4
	if p.inv > 0:
		body.set_inverted(true)
	body._set_crouch(p.crouch)
	body.position = p.pos
	body.velocity = p.vel
	body.yaw = p.yaw
	body.pitch = p.pitch
	body.force_update_transform()
	correction = Vector3.ZERO
	history.clear()
	initialized = true

func predict(dt: float, input: Dictionary, p: Dictionary, serial: int) -> void:
	if not initialized or _locked:
		return
	body.update_timers(dt)
	body.move_tick(dt,input)
	var shift := (correction * (1.0 - exp(-12.0 * dt))).limit_length(10.0 * dt)
	if shift.length_squared() > 0.000001:
		var before := body.position
		body.move_and_collide(shift)
		var applied := body.position - before
		correction -= applied
		# Les positions encore sans accusé sont déjà corrigées dans le corps.
		# Reporter ce décalage évite de commander la même correction deux fois.
		for sample: Dictionary in history.values():
			sample.pos += applied
	history[serial] = {"pos":body.position,"vel":body.velocity}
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
	if frames.is_empty():
		_clock_offset = now - at
	else:
		var previous: Dictionary = frames.back()
		var span: float = at - previous.at
		if span <= 0.0:
			return
		_interval_ms = lerpf(_interval_ms, clampf(span, 15.0, 66.0), 0.15)
		var variation: float = absf(now - previous.received - span)
		_jitter_ms = lerpf(_jitter_ms, minf(variation, 100.0), 0.15)
		# Suivre lentement les horloges et les variations durables du trajet.
		_clock_offset += clampf((now - at - _clock_offset) * 0.12, -3.0, 3.0)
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
	frames.append({"at": at, "received": now, "players": remote})
	if frames.size() > 10:
		frames.pop_front()

func interpolate(state: Dictionary, mine: int, now := float(Time.get_ticks_msec())) -> Dictionary:
	if frames.size() < 2:
		return state
	var delay := clampf(_interval_ms * 0.72 + _jitter_ms * 1.8, 24.0, 80.0)
	var latest: Dictionary = frames.back()
	var limit: float = latest.at + EXTRAPOLATION_MS
	var target := minf(now - _clock_offset - delay, limit)
	if _render_at == -INF or now - _last_render_ms > 250.0:
		_render_at = target
	else:
		# Ralentir ou accélérer légèrement si le tampon change. L’horloge ne
		# remonte jamais le trajet déjà rendu quand un paquet arrive en retard.
		var dt := now - _last_render_ms
		_render_at += clampf(target - _render_at, dt * 0.80, dt * 1.25)
		_render_at = minf(_render_at, limit)
	_last_render_ms = now
	var a: Dictionary = frames[0]
	var b: Dictionary = frames[1]
	for i in range(1,frames.size()):
		a=frames[i-1]
		b=frames[i]
		if b.at >= _render_at:
			break
	var weight := clampf((_render_at - a.at) / (b.at - a.at), 0.0, 1.0)
	var ahead := maxf(0.0, _render_at - b.at) * 0.001
	var result := state.duplicate()
	result.players = state.players.duplicate()
	for id in result.players:
		if id == mine or not a.players.has(id) or not b.players.has(id):
			continue
		var start: Dictionary = a.players[id]
		var end: Dictionary = b.players[id]
		if start.pos.distance_squared_to(end.pos) > 9.0 or (start.respawn > 0.0) != (end.respawn > 0.0):
			continue
		var render := (start if weight < 1.0 else end).duplicate()
		render.pos = start.pos.lerp(end.pos, weight)
		if ahead > 0.0 and end.respawn <= 0.0 and end.rewind <= 0.0 and not end.barrage_locked:
			var velocity: Vector3 = end.vel
			if end.grounded:
				velocity.y = 0.0
			render.pos += velocity * ahead
		render.yaw = lerp_angle(start.yaw, end.yaw, weight)
		render.pitch = lerpf(start.pitch, end.pitch, weight)
		result.players[id] = render
	return result
