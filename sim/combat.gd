extends RefCounted

const Fighter = preload("res://sim/fighter.gd")
const Prop = preload("res://sim/prop.gd")
const Spells = preload("res://sim/spells.gd")
const WALL_PUNCH_CHARGE := 0.75

var sim: Node3D
var zones: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var tusk_serial := 0
var kunai_anchors: Dictionary = {}
var barrages: Dictionary = {}
var rika: Dictionary = {}
var astres: Dictionary = {}
var previous_bodies: Dictionary = {}
var previous_clones: Dictionary = {}
var projectile_shape := SphereShape3D.new()
var projectile_sweep := PhysicsShapeQueryParameters3D.new()

func _init() -> void:
	projectile_sweep.shape = projectile_shape
	projectile_sweep.collision_mask = 1

func clear() -> void:
	for id: int in astres.keys():
		_cancel_astre(id)
	zones.clear()
	projectiles.clear()
	kunai_anchors.clear()
	barrages.clear()
	rika.clear()
	previous_bodies.clear()
	previous_clones.clear()

func remove_owner(id: int) -> void:
	drop_kunai(id)
	cancel_barrage(id)
	cancel_rika(id)
	cancel_astre_for(id)
	for index in range(zones.size() - 1, -1, -1):
		if zones[index].source == id:
			zones.remove_at(index)
	for index in range(projectiles.size() - 1, -1, -1):
		if projectiles[index].source == id:
			projectiles.remove_at(index)

func cast(player: Fighter, spell: int, alt: bool) -> void:
	var throwing_kunai := spell == Spells.THROW_KUNAI
	if throwing_kunai:
		spell = Spells.HIRAISHIN
	if spell < 0 or spell >= Spells.CD.size() or not sim.alive(player):
		return
	if not (sim.training and player.id == 1):
		if not player.kit.has(spell) or (spell in [Spells.RIKA, Spells.ASTRE] and player.kit.back() != spell):
			return
	if player.barrage_locked:
		_deny(player, spell, "Pris dans le barrage")
		return
	if player.astre_locked:
		_deny(player, spell, "Pris dans l’astre")
		return
	if player.stun > 0.0:
		_deny(player, spell, "Paralysé")
		return
	if player.gravity_pending or player.pin > 0.0:
		_deny(player, spell, "Plaqué au mur" if player.pin_normal != Vector3.ZERO else "Plaqué au sol")
		return
	if player.rewind > 0.0:
		_deny(player, spell, "Retour en cours")
		return
	if player.silence > 0.0:
		_deny(player, spell, "Sous Silence")
		return
	if spell == Spells.HIRAISHIN:
		if throwing_kunai:
			_throw_kunai(player)
		else:
			_teleport_kunai(player)
		return
	if player.cd[spell] > 0.0 or (spell == Spells.BARRAGE and barrages.has(player.id)):
		_deny(player, spell, "Pouvoir en recharge")
		return
	if spell in Spells.ULTIMATES:
		_cast_ultimate(player, spell)
		return
	player.spawn_guard = 0.0
	var origin := player.eye()
	var cooldown: float = Spells.CD[spell]
	if spell == Spells.BARRAGE:
		player.cd[spell] = cooldown
		barrages[player.id] = {"start": sim.clock, "next": 1, "origin": origin, "target": 0, "last_aim": sim.clock}
		var end := origin + player.aim() * float(Spells.RANGE[spell])
		sim.emit_effect("cast", player.id, 0, spell, origin, end)
		return
	if spell == Spells.CELESTIAL:
		player.cd[spell] = cooldown
		var center := player.center()
		zones.append({"spell": spell, "source": player.id, "point": center,
			"age": 0.0, "start": sim.clock, "contacts": {}})
		sim.emit_effect("cast", player.id, 0, spell, center, center, Spells.CELESTIAL_TIME)
		return
	if spell == Spells.TUSK:
		player.cd[spell] = cooldown
		player.equip_tusk()
		sim.emit_effect("cast", player.id, player.id, spell, origin, origin, Spells.TUSK_TIME)
		return
	if spell == Spells.RASENGAN:
		player.cd[spell] = cooldown
		player.equip_rasengan()
		sim.emit_effect("cast", player.id, player.id, spell, origin, origin, Spells.RASENGAN_TIME)
		return
	if Spells.SPEED[spell] > 0.0:
		player.cd[spell] = cooldown
		_launch(player, spell, player.aim())
		return
	var result: Dictionary
	match spell:
		0, 1, 3, 7:
			result = _targeted(player, spell, alt)
		2:
			result = _repel(player)
		4:
			result = _rewind(player)
		9:
			player.reflect = 2.35
			result = {"b": player.center(), "target": player.id, "value": player.reflect}
		10:
			if sim.add_clone(player):
				result = {"b": sim.clones.back().pos}
			else:
				result = {"error": "Trajectoire en cours d’enregistrement"}
		11:
			result = _compress(player)
	if result.has("error"):
		_deny(player, spell, result.error)
		return
	player.cd[spell] = cooldown
	_emit_result("cast", player, spell, origin, result)

func punch(player: Fighter, strength: float) -> void:
	_punch(player, strength, player.aim(), -1)

func _punch(player: Fighter, strength: float, aim: Vector3, spell: int) -> void:
	if player.barrage_locked or player.astre_locked:
		return
	var rasengan := spell == Spells.RASENGAN
	player.spawn_guard = 0.0
	var range_m := lerpf(Spells.PUNCH_MIN_RANGE, Spells.PUNCH_MAX_RANGE, strength)
	var origin := player.eye()
	var selected := _trace(player, origin, origin + aim * range_m)
	if not selected.has("body") and not selected.has("clone"):
		selected = _punch_target(player, selected, range_m, aim)
	var target: Node3D = selected.get("body")
	var point: Vector3 = selected.at
	var id := 0
	if _dispel_clone(selected, player, spell):
		id = selected.clone.id
	elif target is Fighter:
		id = target.id
		var damage := Spells.RASENGAN_DAMAGE if rasengan else lerpf(Spells.PUNCH_MIN_DAMAGE, Spells.PUNCH_MAX_DAMAGE, strength)
		if sim.damage(target, damage, player.id, spell, "Coup de poing"):
			var direction: Vector3 = (target.center() - player.center()).normalized()
			if rasengan:
				var away := direction.slide(target.up_direction).normalized()
				var impulse: Vector3 = (away + target.up_direction * 0.36).normalized() * Spells.RASENGAN_PUSH
				sim.repel(target, impulse, player.id, spell)
			else:
				var power := lerpf(0.55, 12.5, strength * strength)
				var impulse: Vector3 = (direction + target.up_direction * strength * 0.28).normalized() * power
				sim.push(target, impulse, player.id, spell, strength >= 0.60)
	elif target is Prop and not rasengan:
		var power := lerpf(4.1, 15.1, strength)
		target.apply_push(aim * power + Vector3.UP * power * 0.24, player.id, spell)
		target.apply_torque_impulse(Vector3.UP.cross(aim) * power * 0.14)
	elif strength >= WALL_PUNCH_CHARGE and not rasengan:
		_break_wall_hit(selected, aim)
	sim.emit_effect("punch", player.id, id, spell, origin, point, strength)

func fire_tusk(player: Fighter, angles: Vector2) -> void:
	if player.tusk <= 0 or player.tusk_delay > 0.00001 or not _can_use_armed_primary(player):
		return
	player.spawn_guard = 0.0
	player.tusk -= 1
	player.tusk_delay = Spells.TUSK_INTERVAL
	if player.tusk == 0:
		player.clear_tusk()
	tusk_serial += 1
	_launch(player, Spells.TUSK, Fighter.aim_direction(angles), tusk_serial)

func strike_rasengan(player: Fighter, angles: Vector2) -> void:
	if player.rasengan <= 0.0 or not _can_use_armed_primary(player):
		return
	player.rasengan = 0.0
	player.punch_delay = Fighter.PUNCH_MAX_DELAY
	_punch(player, 1.0, Fighter.aim_direction(angles), Spells.RASENGAN)

func _can_use_armed_primary(player: Fighter) -> bool:
	return player.primary_pressed and player.stun <= 0.0 and player.silence <= 0.0 and player.pin <= 0.0 \
		and not player.gravity_pending and not player.barrage_locked and not player.astre_locked \
		and player.rewind <= 0.0 and player.mantle <= 0.0

func _launch(player: Fighter, spell: int, direction: Vector3, serial := 0) -> void:
	var origin := player.eye()
	var reach: float = Spells.RANGE[spell]
	var speed: float = Spells.SPEED[spell]
	projectiles.append({"source": player.id, "spell": spell, "origin": origin, "point": origin,
		"direction": direction, "remaining": reach, "speed": speed, "serial": serial})
	sim.emit_effect("shot", player.id, 0, spell, origin, origin + direction * reach, speed,
		"%d|" % serial if serial > 0 else "")

func advance_projectiles(dt: float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var player: Fighter = sim.players.get(shot.source)
		var travel := minf(shot.remaining, shot.speed * dt)
		var end: Vector3 = shot.point + shot.direction * travel
		var radius: float = Spells.TUSK_RADIUS if shot.spell == Spells.TUSK else Spells.PROJECTILE_RADIUS.get(shot.spell, 0.0)
		var selected := _trace_projectile(player, shot.point, end, true, radius)
		shot.remaining -= travel
		if shot.remaining <= 0.0 or selected.has("body") or selected.has("clone") or selected.has("blocked"):
			projectiles.remove_at(index)
			var result := _resolve_target(player, shot.spell, selected)
			_emit_result("impact", player, shot.spell, shot.origin, result, shot.serial)
		else:
			shot.point = end
	_advance_kunai(dt)

func record_projectile_positions() -> void:
	previous_bodies.clear()
	previous_clones.clear()
	if projectiles.is_empty() and not kunai_anchors.values().any(func(kunai): return kunai.remaining > 0.0):
		return
	for body: Fighter in sim.players.values():
		if sim.alive(body):
			previous_bodies[body] = body.center()
	for cube: Prop in sim.props:
		previous_bodies[cube] = cube.position
	for clone: Dictionary in sim.clones:
		previous_clones[clone.id] = clone.pos

func _throw_kunai(player: Fighter) -> void:
	const SPELL := Spells.HIRAISHIN
	if player.kunai_stock <= 0:
		_deny(player, SPELL, "Plus de kunaï")
		return
	drop_kunai(player.id)
	player.kunai_stock -= 1
	if player.cd[SPELL] <= 0.0:
		player.cd[SPELL] = Spells.CD[SPELL]
	player.spawn_guard = 0.0
	var origin := player.eye()
	var direction := player.aim().normalized()
	var reach: float = Spells.RANGE[SPELL]
	kunai_anchors[player.id] = {"point": origin, "direction": direction,
		"remaining": reach, "normal": Vector3.ZERO}
	sim.emit_effect("shot", player.id, 0, SPELL, origin, origin + direction * reach, Spells.SPEED[SPELL], "Kunai")

func drop_kunai(owner: int) -> void:
	if not kunai_anchors.has(owner):
		return
	var point: Vector3 = kunai_anchors[owner].point
	kunai_anchors.erase(owner)
	sim.emit_effect("impact", owner, 0, Spells.HIRAISHIN, point, point, 0.0, "Chute")

func _advance_kunai(dt: float) -> void:
	const SPELL := Spells.HIRAISHIN
	for owner: int in kunai_anchors.keys():
		var kunai: Dictionary = kunai_anchors[owner]
		if kunai.remaining <= 0.0:
			if not _kunai_supported(kunai):
				drop_kunai(owner)
			continue
		var player: Fighter = sim.players.get(owner)
		var travel := minf(kunai.remaining, Spells.SPEED[SPELL] * dt)
		var end: Vector3 = kunai.point + kunai.direction * travel
		var selected := _trace_projectile(player, kunai.point, end, false)
		kunai.point = selected.at
		kunai.remaining -= travel
		if selected.has("blocked") or selected.has("body"):
			kunai.remaining = 0.0
			kunai.normal = selected.get("normal", -kunai.direction)
			if selected.has("rid"):
				kunai.support = selected.rid
			sim.emit_effect("impact", owner, 0, SPELL, kunai.direction, kunai.point, 0.0, "Planté")
		elif kunai.remaining <= 0.0 or end.y < sim.FALL_LIMIT:
			drop_kunai(owner)

func _kunai_supported(kunai: Dictionary) -> bool:
	if not kunai.has("support"):
		return true
	var offset: Vector3 = kunai.normal * 0.055
	var hit: Dictionary = sim.ray(kunai.point + offset, kunai.point - offset)
	return not hit.is_empty() and hit.rid == kunai.support

func _teleport_kunai(player: Fighter) -> void:
	const SPELL := Spells.HIRAISHIN
	if player.anchor > 0.0:
		_deny(player, SPELL, "Hiraishin bloqué par Ancrage")
		return
	var kunai: Dictionary = kunai_anchors.get(player.id, {})
	if not kunai.is_empty() and not _kunai_supported(kunai):
		drop_kunai(player.id)
		kunai = {}
	if kunai.is_empty():
		_deny(player, SPELL, "Aucun kunaï actif")
		return
	var feet := _kunai_destination(player, kunai)
	if not feet.is_finite():
		_deny(player, SPELL, "Destination trop étroite")
		return
	var start := player.center()
	kunai_anchors.erase(player.id)
	sim.place(player, feet, player.velocity)
	player.spawn_guard = 0.0
	sim.emit_effect("cast", player.id, 0, SPELL, start, player.center(), 0.0, "Hiraishin")

func _kunai_destination(player: Fighter, kunai: Dictionary) -> Vector3:
	var normal: Vector3 = kunai.normal
	var up := player.up_direction
	var half_height := player.height() * 0.5
	var clearance := Fighter.RADIUS + (half_height - Fighter.RADIUS) * absf(normal.dot(up))
	var center: Vector3 = kunai.point + normal * (clearance + 0.065)
	var surface: Vector3 = kunai.point + normal * 0.055
	var side := normal.cross(up).normalized()
	if side == Vector3.ZERO:
		side = kunai.direction.cross(up).normalized()
	var offsets := [Vector3.ZERO, up * 0.26, up * 0.56, -up * 0.32, up * 0.92,
		side * 0.54, -side * 0.54, normal * 0.42, side * 0.54 + up * 0.56, -side * 0.54 + up * 0.56]
	for offset: Vector3 in offsets:
		var candidate := center + offset
		var feet := candidate - up * half_height
		if feet.y > sim.FALL_LIMIT and sim.visible_to(surface, candidate) and sim.can_place(player, feet, [], true):
			return feet
	return Vector3.INF

func _emit_result(kind: String, player: Fighter, spell: int, origin: Vector3, result: Dictionary, serial := 0) -> void:
	var prefix := "%d|" % serial if serial > 0 else ""
	var miss: String = result.get("miss", "")
	if not miss.is_empty():
		sim.emit_effect("miss", player.id, 0, spell, origin, result.b, 0.0, prefix + miss)
		return
	sim.emit_effect(kind, player.id, result.get("target", 0), spell, result.get("a", origin),
		result.get("b", origin), result.get("value", 0.0), prefix + result.get("msg", ""))

func tick(dt: float) -> void:
	_tick_barrages()
	_tick_rika()
	for index in range(zones.size() - 1, -1, -1):
		var zone := zones[index]
		zone.age += dt
		var done := false
		match int(zone.spell):
			12:
				done = _rupture_tick(zone)
			13:
				done = _singularity_tick(zone, dt)
			14:
				done = _loop_tick(zone)
			Spells.PALM:
				done = _palm_tick(zone)
			Spells.CELESTIAL:
				done = _celestial_tick(zone)
		if done:
			zones.remove_at(index)
	_tick_astres()

func cancel_barrage(id: int) -> void:
	var barrage: Dictionary = barrages.get(id, {})
	if barrage.is_empty():
		return
	var source: Fighter = sim.players.get(id)
	var origin: Vector3 = source.eye() if is_instance_valid(source) else barrage.origin
	barrages.erase(id)
	_set_barrage_target(barrage, 0)
	sim.emit_effect("miss", id, 0, Spells.BARRAGE, origin, origin, 0.0, "Barrage interrompu")

func _tick_barrages() -> void:
	for id: int in barrages.keys():
		if not barrages.has(id):
			continue
		var source: Fighter = sim.players.get(id)
		if not sim.alive(source) or source.barrage_locked or source.astre_locked or source.stun > 0.0 or source.silence > 0.0 \
			or source.gravity_pending or source.pin > 0.0 or source.rewind > 0.0 \
			or source.position.y < sim.FALL_LIMIT:
			cancel_barrage(id)
			continue
		var barrage: Dictionary = barrages[id]
		barrage.origin = source.eye()
		var selected := {}
		if barrage.target != 0:
			var held: Fighter = sim.players.get(barrage.target)
			selected = _barrage_follow(source, held)
			if selected.has("body"):
				barrage.last_aim = sim.clock
			elif selected.is_empty() or sim.clock - barrage.last_aim > Spells.BARRAGE_TRACK_GRACE:
				_set_barrage_target(barrage, 0)
		var elapsed: float = sim.clock - barrage.start
		while barrages.has(id):
			var number: int = barrage.next
			var last := number > Spells.BARRAGE_DIRECTS
			var time := Spells.BARRAGE_LAST if last else Spells.BARRAGE_DELAY + (number - 1) * Spells.BARRAGE_INTERVAL
			if elapsed + 0.000001 < time:
				break
			barrage.next = number + 1
			if last:
				barrages.erase(id)
			if barrage.target == 0:
				selected = _barrage_trace(source)
			_barrage_strike(source, barrage, number, last, selected)

func _set_barrage_target(barrage: Dictionary, target: int) -> void:
	var previous: int = barrage.target
	if previous == target:
		return
	barrage.target = target
	var released: Fighter = sim.players.get(previous)
	if is_instance_valid(released):
		released.barrage_locked = barrages.values().any(func(active): return active.target == previous)

func _barrage_trace(source: Fighter) -> Dictionary:
	var origin := source.eye()
	return _trace(source, origin, origin + source.aim() * float(Spells.RANGE[Spells.BARRAGE]))

func _barrage_follow(source: Fighter, target: Fighter) -> Dictionary:
	if not sim.alive(target) or target.spawn_guard > 0.0:
		return {}
	var origin := source.eye()
	var forward := source.aim()
	var reach: float = Spells.RANGE[Spells.BARRAGE]
	var center := target.center()
	var half_axis := Vector3.UP * (target.height() * 0.5 - Fighter.RADIUS)
	var points := Geometry3D.get_closest_points_between_segments(origin, origin + forward * reach, center - half_axis, center + half_axis)
	if forward.dot(points[1] - origin) <= 0.0:
		return {}
	var contact := _trace(source, origin, points[1])
	if contact.get("body") != target or origin.distance_squared_to(contact.at) > reach * reach:
		return {}
	var radius := Fighter.RADIUS + Spells.BARRAGE_TRACK_MARGIN
	if points[0].distance_squared_to(points[1]) <= radius * radius:
		return contact
	# La cible reste à portée et visible pendant la grâce, mais aucun direct ne porte.
	return {"at": contact.at}

func _barrage_strike(source: Fighter, barrage: Dictionary, number: int, last: bool, selected: Dictionary) -> void:
	const SPELL := Spells.BARRAGE
	var origin := source.eye()
	var target := selected.get("body") as Fighter
	if last:
		_set_barrage_target(barrage, 0)
	if _dispel_clone(selected, source, SPELL) or target == null:
		return
	if not sim.damage(target, 12.0 if last else 3.0, source.id, SPELL, "Barrage"):
		_set_barrage_target(barrage, 0)
		return
	sim.emit_effect("impact", source.id, target.id, SPELL, origin, selected.at, float(number))
	if not sim.alive(target):
		_set_barrage_target(barrage, 0)
	elif last:
		var horizontal := source.aim().slide(target.up_direction).normalized()
		sim.push(target, (horizontal + target.up_direction * 0.30).normalized() * 15.0, source.id, SPELL)
	elif not target.astre_locked:
		_set_barrage_target(barrage, target.id)
		barrage.last_aim = sim.clock
		target.hold_barrage()
		cancel_barrage(target.id)

func cancel_rika(id: int, interrupted := true) -> void:
	var active: Dictionary = rika.get(id, {})
	if active.is_empty():
		return
	rika.erase(id)
	var point: Vector3 = active.point
	var reason := "Rika interrompue" if interrupted else "Rika disparaît"
	sim.emit_effect("miss", id, 0, Spells.RIKA, point, point, 0.0, reason)

func _tick_rika() -> void:
	for id: int in rika.keys():
		if not rika.has(id):
			continue
		var source: Fighter = sim.players.get(id)
		if not sim.alive(source) or source.position.y < sim.FALL_LIMIT:
			cancel_rika(id)
			continue
		var active: Dictionary = rika[id]
		var age: float = sim.clock - active.start - Spells.RIKA_DELAY
		if age < -0.000001:
			continue
		var point := _rika_point(source)
		active.point = point
		if not active.appeared:
			active.appeared = true
			sim.emit_effect("shot", id, 0, Spells.RIKA, point, source.center(), Spells.RIKA_DURATION)
		# La priorité change dès le croisement, même pendant le repos entre
		# deux rafales. Seule la nouvelle cible est envoyée au rendu.
		var target := _rika_target(source, active.focus)
		var focus := target.id if target != null else 0
		if focus != active.focus:
			active.focus = focus
			sim.emit_effect("focus", id, focus, Spells.RIKA, point, target.center() if target != null else point)
		while rika.has(id) and active.next <= Spells.RIKA_STRIKES:
			var number: int = active.next
			var index := number - 1
			var burst := floori(float(index) / Spells.RIKA_STRIKES_PER_BURST)
			var beat := index % Spells.RIKA_STRIKES_PER_BURST
			var strike_at := burst + Spells.RIKA_FIRST_STRIKE + beat * Spells.RIKA_STRIKE_INTERVAL
			if age + 0.000001 < strike_at:
				break
			active.next += 1
			if sim.alive(target):
				var contact := target.center()
				var distance := point.distance_to(contact)
				var origin := point.move_toward(contact, maxf(0.0, distance - Spells.RANGE[Spells.RIKA]))
				sim.emit_effect("impact", id, target.id, Spells.RIKA, origin, contact, float(number))
				sim.damage(target, Spells.RIKA_DAMAGE, id, Spells.RIKA, "Rika")
		if age + 0.000001 >= Spells.RIKA_DURATION:
			cancel_rika(id, false)

func _rika_point(source: Fighter) -> Vector3:
	var eye := source.eye()
	var desired := eye + Vector3.BACK.rotated(Vector3.UP, source.yaw) * 1.25 + source.up_direction * 0.18
	var obstacle: Dictionary = sim.ray(eye, desired, 1, [], true)
	if obstacle.is_empty():
		return desired
	return eye.move_toward(obstacle.position, maxf(0.0, eye.distance_to(obstacle.position) - 0.15))

func _rika_target(source: Fighter, previous: int) -> Fighter:
	var center := source.center()
	var eye := source.eye()
	var nearest: Fighter
	var best_distance: float = Spells.RANGE[Spells.RIKA] ** 2
	for candidate: Fighter in sim.players.values():
		if candidate == source or not sim.alive(candidate) or candidate.spawn_guard > 0.0 or sim.allies(source.id, candidate.id):
			continue
		var at := candidate.center()
		var distance := at.distance_squared_to(center)
		if distance > best_distance:
			continue
		# À distance strictement égale, conserver la cible courante.
		if distance == best_distance and nearest != null and (nearest.id == previous or (candidate.id != previous and candidate.id > nearest.id)):
			continue
		if not sim.visible_to(eye, at):
			continue
		nearest = candidate
		best_distance = distance
	return nearest

func _deny(player: Fighter, spell: int, message: String) -> void:
	sim.emit_effect("deny", player.id, player.id, spell, player.eye(), player.eye(), 0.0, message)

func _targeted(player: Fighter, spell: int, alt: bool) -> Dictionary:
	if spell == 7 and alt:
		return _anchor(player, player)
	var origin := player.eye()
	var selected := _aim_fighter(player, spell, Spells.RAY_MARGIN, true)
	if spell == 7 and not selected.has("body") and not selected.has("clone"):
		return _anchor(player, player)
	if spell == 0 and not selected.has("body") and not selected.has("clone") \
		and not selected.has("blocked") and (not player.is_on_floor() or player.suppress_floor):
		return _air_blink(player, selected.at)
	return _resolve_target(player, spell, selected)

func _air_blink(player: Fighter, at: Vector3) -> Dictionary:
	if player.anchor > 0.0:
		return {"b": at, "miss": "Effacement bloqué par Ancrage"}
	var direction := player.aim()
	var distance := player.eye().distance_to(at)
	var contact := KinematicCollision3D.new()
	if player.test_move(player.global_transform, sim.global_basis * (direction * distance), contact, player.safe_margin):
		distance = contact.get_travel().dot(sim.global_basis * direction) - 0.05
	for retreat in 5:
		var travel := distance - retreat * 0.10
		if travel < 1.0:
			break
		var destination := player.position + direction * travel
		if destination.y <= sim.FALL_LIMIT + 1.0 or not sim.can_place(player, destination, [], true):
			continue
		sim.place(player, destination, player.velocity)
		player.landing_protected = true
		return {"b": player.eye(), "target": player.id, "msg": "Effacement aérien"}
	return {"b": at, "miss": "Passage trop étroit"}

func _resolve_target(player: Fighter, spell: int, selected: Dictionary) -> Dictionary:
	if _dispel_clone(selected, player, spell):
		return {"b": selected.at, "msg": "Double dissipé"}
	var target: Node3D = selected.get("body")
	if target == null:
		return {"b": selected.at, "miss": "Obstacle" if selected.has("blocked") else "Tir manqué"}
	var source := player
	if target is Fighter:
		if target.spawn_guard > 0.0 or sim.allies(source.id, target.id):
			return {"b": selected.at, "miss": "Cible protégée"}
		var pair := _reflect(source, target, spell)
		source = pair[0]
		target = pair[1]
	var result: Dictionary
	match spell:
		0:
			result = _pull(source, target)
		1:
			result = _paralyze(source, target)
		3:
			result = _swap(source, target)
		5:
			result = _gravity(source, target)
		6:
			result = _invert(source, target)
		7:
			result = _anchor(source, target)
		8:
			result = _silence(target)
		Spells.TUSK:
			if target is Fighter:
				sim.damage(target, Spells.TUSK_DAMAGE, source.id, spell, "Tusk")
				result = {"target": target.id}
	if result.has("error"):
		return {"b": selected.at, "miss": result.error}
	if spell != 0:
		result.b = selected.at
	return result

func _pull(source: Fighter, target: Node3D) -> Dictionary:
	if target.anchor > 0.0:
		return {"error": "Cible ancrée"}
	if target is Prop:
		var start: Vector3 = target.position
		var toward := source.center() - start
		var speed := clampf(toward.length() * 2.05, 7.0, 22.0)
		target.apply_push(toward.normalized() * speed + Vector3.UP * 1.6, source.id, 0)
		return {"a": source.center() - toward.limit_length(Spells.PULL_STOP), "b": start,
			"value": speed, "msg": "Attraction"}
	var victim := target as Fighter
	if victim.astre_locked:
		return {"error": "Cible prise dans l’astre"}
	if victim.gravity_pending or victim.pin > 0.0:
		return {"error": "Cible plaquée au mur" if victim.pin_normal != Vector3.ZERO else "Cible plaquée au sol"}
	victim.cancel_traversal()
	var flat := (victim.position - source.position).slide(source.up_direction)
	var offset := flat.limit_length(Spells.PULL_STOP)
	var destination := source.position + offset
	if victim.up_direction != source.up_direction:
		destination += source.up_direction * victim.height()
	var start := victim.position
	var start_center := victim.center()
	var travel := destination - start
	if travel.length_squared() > 0.0001:
		victim.move_and_collide(travel, false, victim.safe_margin)
		victim.force_update_transform()
		if victim.position.distance_squared_to(start) < 0.0001 and flat.length() > Spells.PULL_STOP:
			return {"error": "Attraction obstruée"}
	victim.impact_time = 0.0
	victim.last_attacker = source.id
	victim.attacker_time = 5.0
	var duration := _stun(victim, Spells.PULL_STUN)
	victim.velocity = Vector3.ZERO
	return {"a": victim.center(), "b": start_center, "target": victim.id,
		"value": duration, "msg": "Attraction"}

func _paralyze(source: Fighter, target: Node3D) -> Dictionary:
	if target is Prop:
		target.lock(0.40)
		return {"b": target.position, "value": 0.40}
	var duration := _stun(target, Spells.PARALYSIS_STUN)
	sim.damage(target, Spells.PARALYSIS_DAMAGE, source.id, 1, "Paralysie")
	return {"target": target.id, "value": duration}

func _stun(target: Fighter, base_duration: float) -> float:
	var duration: float = sim.control(target, base_duration)
	target.cancel_traversal()
	target.stun = maxf(target.stun, duration)
	target.velocity = target.up_direction * minf(0.0, target.velocity.dot(target.up_direction))
	target.charging = false
	target.charge = 0.0
	target.slide = 0.0
	target.jump_buffer = 0.0
	return duration

func _repel(player: Fighter) -> Dictionary:
	var from := player.eye()
	var forward := player.aim()
	var reach: float = Spells.RANGE[2]
	var hit: Dictionary = sim.ray(from, from + forward * reach)
	var result := {"b": hit.get("position", from + forward * reach), "miss": "Aucune cible dans le cône"}
	var wall_hit := {}
	if is_instance_valid(sim.shutters) and sim.shutters.owns(hit.get("collider")):
		wall_hit = _trace(player, from, from + forward * reach)
	var closest := INF
	for entry in _around(player.center(), reach, player.id):
		var target = entry.body
		var delta: Vector3 = entry.point - from
		var distance := delta.length()
		if distance <= 0.03 or distance > reach or forward.dot(delta / distance) < 0.31:
			continue
		var strength := lerpf(23.0, 13.5, distance / reach)
		if target is Prop:
			if target.anchor > 0.0:
				continue
			target.apply_push((delta.normalized() + Vector3.UP * 0.26).normalized() * strength, player.id, 2)
		else:
			if target.spawn_guard > 0.0:
				continue
			var pair := _reflect(player, target, 2)
			var source: Fighter = pair[0]
			var victim: Fighter = pair[1]
			var away := (victim.center() - source.center()).normalized()
			sim.damage(victim, lerpf(16.0, 8.0, distance / reach), source.id, 2, "Répulsion")
			sim.repel(victim, (away.slide(victim.up_direction).normalized() + victim.up_direction * 0.36).normalized() * strength, source.id)
		if distance < closest:
			closest = distance
			result = {"b": entry.point, "value": reach, "target": target.id if target is Fighter else 0}
	# Les cibles derrière la maçonnerie restent abritées pendant cette impulsion.
	if _break_wall_hit(wall_hit, forward) and from.distance_to(wall_hit.at) < closest:
		result = {"b": wall_hit.at, "value": reach, "msg": "Maçonnerie brisée"}
	var up := player.up_direction
	if not hit.is_empty() and hit.normal.dot(up) >= cos(player.floor_max_angle) \
		and forward.dot(up) <= -0.26 and player.anchor <= 0.0:
		var horizontal := player.velocity.slide(up) - forward.slide(up) * 7.5
		var rise := clampf(player.velocity.dot(up) + 17.8, 16.8, 20.5)
		player.cancel_traversal()
		player.velocity = horizontal.limit_length(19.0) + up * rise
		player.slide = 0.0
		player.coyote = 0.0
		player.jump_buffer = 0.0
		player.suppress_floor = true
		player.landing_protected = true
		result = {"b": hit.position, "value": reach, "target": player.id, "msg": "Propulsion"}
	return result

func _break_wall_hit(selected: Dictionary, direction: Vector3) -> bool:
	if not is_instance_valid(sim.shutters) or not selected.has("obstacle"):
		return false
	return sim.shutters.break_at(selected.obstacle, selected.at, direction)

func _celestial_tick(zone: Dictionary) -> bool:
	const SPELL := Spells.CELESTIAL
	var age: float = sim.clock - zone.start
	var reach: float = Spells.RANGE[SPELL]
	var complete := age + 0.000001 >= Spells.CELESTIAL_TIME
	var radius := reach if complete else reach * age / Spells.CELESTIAL_TIME
	var point: Vector3 = zone.point
	var source: int = zone.source
	for target: Fighter in sim.players.values():
		if target.id == source or not sim.alive(target) or sim.allies(source, target.id):
			continue
		var contact := target.center()
		if not _celestial_contact(zone.contacts, target, point, contact, radius) or target.spawn_guard > 0.0:
			continue
		var outward := contact - point
		var strength := lerpf(35.0, 24.0, outward.length() / reach)
		var up := target.up_direction
		var direction := (outward.slide(up).normalized() + up * 0.36).normalized()
		sim.emit_effect("impact", source, target.id, SPELL, point, contact, strength, "Répulsion céleste")
		if sim.damage(target, 15.0, source, SPELL, "Répulsion céleste"):
			sim.repel(target, direction * strength, source, SPELL)
	for prop: Prop in sim.props:
		if not _celestial_contact(zone.contacts, prop, point, prop.position, radius) or prop.anchor > 0.0:
			continue
		var outward := prop.position - point
		var strength := lerpf(35.0, 24.0, outward.length() / reach)
		var direction := (outward.slide(Vector3.UP).normalized() + Vector3.UP * 0.26).normalized()
		prop.apply_push(direction * strength, source, SPELL)
		sim.emit_effect("impact", source, 0, SPELL, point, prop.position, strength, "Objet")
	return complete

func _celestial_contact(contacts: Dictionary, body: CollisionObject3D, from: Vector3, to: Vector3, radius: float) -> bool:
	var id := body.get_instance_id()
	var distance := from.distance_squared_to(to)
	if distance > radius * radius or contacts.has(id):
		return false
	# Le front de l’onde passe une fois, même si une paroi bloque le contact.
	contacts[id] = true
	return distance < 0.0001 or sim.ray(from, to, 1, [], true).is_empty()

func _swap(source: Fighter, target: Node3D) -> Dictionary:
	if source.anchor > 0.0 or target.anchor > 0.0:
		return {"error": "Permutation bloquée par Ancrage"}
	if target is Fighter and target.astre_locked:
		return {"error": "Cible prise dans l’astre"}
	if target is Fighter and (target.gravity_pending or target.pin > 0.0):
		return {"error": "Cible plaquée au mur" if target.pin_normal != Vector3.ZERO else "Cible plaquée au sol"}
	var source_center := source.center()
	if target is Fighter:
		var target_center: Vector3 = target.center()
		var destination := target_center - source.up_direction * source.height() * 0.5
		var other_destination: Vector3 = source_center - target.up_direction * target.height() * 0.5
		if not sim.can_place(source, destination, [target.get_rid()]) \
			or not sim.can_place(target, other_destination, [source.get_rid()]):
			return {"error": "Destination trop étroite"}
		sim.place(source, destination, source.velocity)
		sim.place(target, other_destination, target.velocity)
		return {"b": target_center, "target": target.id}
	var prop := target as Prop
	var prop_center := prop.position
	var up := source.up_direction
	var body_half_height := source.height() * 0.5
	var prop_half_height := prop.extent_along(up)
	var fighter_destination := prop_center - up * body_half_height
	var prop_destination := source_center
	if not sim.can_place(source, fighter_destination, [prop.get_rid()], true):
		fighter_destination = prop_center + up * (0.055 - prop_half_height)
	if not _prop_fits(prop, prop_destination, prop.rotation, source.get_rid()):
		prop_destination = source.position + up * (prop_half_height + 0.055)
	if not sim.can_place(source, fighter_destination, [prop.get_rid()], true) \
		or not _prop_fits(prop, prop_destination, prop.rotation, source.get_rid()) \
		or _swap_shapes_overlap(source, fighter_destination, prop, prop_destination):
		return {"error": "Destination trop étroite"}
	sim.place(source, fighter_destination, source.velocity)
	prop.place_at(prop_destination, prop.rotation, prop.linear_velocity, prop.angular_velocity)
	return {"b": prop_center}

func _swap_shapes_overlap(source: Fighter, feet: Vector3, prop: Prop, prop_center: Vector3) -> bool:
	var to_prop := Transform3D(prop.basis, prop_center).affine_inverse()
	var size := Prop.local_box_size(prop.kind)
	var bounds := AABB(-size * 0.5, size).grow(Fighter.RADIUS + 0.015)
	var start := to_prop * (feet + source.up_direction * Fighter.RADIUS)
	var end := to_prop * (feet + source.up_direction * (source.height() - Fighter.RADIUS))
	return bounds.has_point(start) or bounds.has_point(end) or bounds.intersects_segment(start, end) != null

func _rewind(player: Fighter) -> Dictionary:
	if player.anchor > 0.0:
		return {"error": "Retour bloqué par Ancrage"}
	if player.history.is_empty() or sim.clock - player.history.front().t < 3.0:
		return {"error": "Le pouvoir requiert trois secondes de trajectoire"}
	var goal: float = sim.clock - 3.0
	var path: Array[Dictionary] = [{"t": sim.clock, "center": player.center(),
		"vel": player.velocity, "crouch": player.crouch}]
	for index in range(player.history.size() - 1, -1, -1):
		var sample := player.history[index]
		if sample.t > goal:
			path.append(sample)
			continue
		var newer: Dictionary = path.back()
		var mix := inverse_lerp(float(sample.t), float(newer.t), goal)
		path.append({"t": goal, "center": sample.center.lerp(newer.center, mix),
			"vel": sample.vel.lerp(newer.vel, mix), "crouch": sample.crouch if mix < 0.5 else newer.crouch})
		break
	var eye_offset := (Fighter.CROUCH if path.back().crouch else Fighter.STAND) * 0.5 - 0.16
	var destination: Vector3 = path.back().center + player.up_direction * eye_offset
	player.start_rewind(path)
	return {"b": destination, "target": player.id, "value": Fighter.REWIND_DURATION}

func _gravity(source: Fighter, target: Node3D) -> Dictionary:
	if target.anchor > 0.0:
		return {"error": "Cible ancrée"}
	if target is Prop:
		target.inv = 0.0
		target.gravity_scale = 1.0
		target.apply_push(Vector3.DOWN * 19.0, source.id, 5)
		return {"b": target.position, "value": 19.0}
	if target.gravity_pending:
		return {"error": "Gravité en cours"}
	target.start_gravity(source.id)
	return {"target": target.id}

func _invert(source: Fighter, target: Node3D) -> Dictionary:
	if target.anchor > 0.0:
		return {"error": "La cible est ancrée"}
	if target is Prop:
		target.inv = 3.2
		target.gravity_scale = -1.0
		target.apply_push(Vector3.UP * 4.2, source.id, 6)
		return {"b": target.position, "value": target.inv}
	if target.gravity_pending or target.pin > 0.0:
		return {"error": "Cible plaquée au mur" if target.pin_normal != Vector3.ZERO else "Cible plaquée au sol"}
	target.cancel_traversal()
	var duration: float = sim.control(target, 2.15)
	target.inv = maxf(target.inv, duration)
	target.set_inverted(true)
	sim.push(target, Vector3.UP * 4.0, source.id, 6)
	return {"b": target.center(), "target": target.id, "value": duration}

func _anchor(source: Fighter, target: Node3D) -> Dictionary:
	if target is Prop:
		target.lock(2.5)
		return {"b": target.position, "value": target.anchor}
	var duration := 2.6 if target == source else float(sim.control(target, 1.58))
	target.cancel_traversal()
	target.gravity_pending = false
	target.pin = 0.0
	target.pin_normal = Vector3.ZERO
	target.anchor = maxf(target.anchor, duration)
	target.velocity *= 0.22
	target.stagger = 0.0
	target.impact_time = 0.0
	if target.inverted:
		target.inv = 0.0
		target.set_inverted(false)
	return {"b": target.center(), "target": target.id, "value": duration}

func _silence(target: Node3D) -> Dictionary:
	if not target is Fighter:
		return {"error": "Silence exige un adversaire"}
	var duration: float = sim.control(target, 2.15)
	target.silence = maxf(target.silence, duration)
	return {"b": target.center(), "target": target.id, "value": duration}

func _reflect(source: Fighter, target: Fighter, spell: int) -> Array:
	if target.reflect <= 0.0 or source == target or source.spawn_guard > 0.0:
		return [source, target]
	target.reflect = 0.0
	sim.emit_effect("cast", target.id, source.id, 9, target.center(), source.center(), float(spell), "Ricochet")
	return [target, source]

func _compress(player: Fighter) -> Dictionary:
	var point := _field_center(player, Spells.RANGE[11])
	for entry in _around(point, 5.0, player.id):
		var target = entry.body
		var force: Vector3 = point - entry.point
		var magnitude := clampf(force.length() * 3.7, 0.0, 19.0)
		if target is Fighter:
			sim.damage(target, 8.0, player.id, 11, "Compression")
			if magnitude > 0.6:
				sim.push(target, force.normalized() * magnitude, player.id, 11)
		elif magnitude > 0.6:
			target.apply_push(force.normalized() * magnitude, player.id, 11)
	return {"b": point, "value": 5.0}

func _cast_ultimate(player: Fighter, spell: int) -> void:
	if player.ult < 100.0:
		_deny(player, spell, "Ultime en charge")
		return
	player.spawn_guard = 0.0
	player.ult = 0.0
	player.cd[spell] = Spells.CD[spell]
	if spell == Spells.ASTRE:
		_cast_astre(player)
		return
	if spell == Spells.RIKA:
		var point := _rika_point(player)
		rika[player.id] = {"start": sim.clock, "next": 1, "appeared": false, "point": point, "focus": 0}
		sim.emit_effect("cast", player.id, 0, spell, player.eye(), point, Spells.RIKA_DELAY)
		return
	if spell == Spells.PALM:
		var origin := player.eye()
		var selected := _aim_fighter(player, Spells.PALM, Spells.PALM_AIM_MARGIN)
		var victim := selected.get("body") as Fighter
		var point: Vector3 = selected.at
		var target := 0 if victim == null else victim.id
		zones.append({"spell": spell, "source": player.id, "point": point, "origin": origin,
			"age": 0.0, "target": target, "deaths": -1 if victim == null else victim.deaths})
		sim.emit_effect("cast", player.id, target, spell, origin, point, Spells.PALM_CLAP_TIME)
		return
	var point := _field_center(player, Spells.RANGE[spell])
	var radius: float = Spells.ULT_RADIUS[spell - 12]
	# Quand on vise le bitume ou un toit, le cœur flotte juste au-dessus.
	# La poussée et le rendu utilisent tous deux le point choisi par l’hôte.
	if spell == 13:
		var clearance := radius * Spells.CORE_RATIO + 0.075
		var floor_hit: Dictionary = sim.ray(point, point + Vector3.DOWN * clearance)
		if not floor_hit.is_empty() and floor_hit.normal.y > 0.75:
			var lifted: Vector3 = floor_hit.position + Vector3.UP * clearance
			if sim.visible_to(point, lifted) and sim.visible_to(player.eye(), lifted):
				point = lifted
	zones.append({"spell": spell, "source": player.id, "point": point, "age": 0.0,
		"radius": radius, "pulse": 0, "records": {}})
	sim.emit_effect("cast", player.id, 0, spell, player.eye(), point, radius)

func _aim_fighter(player: Fighter, spell: int, margin: float, precise: bool = false) -> Dictionary:
	var origin := player.eye()
	var direction := player.aim()
	var end := origin + direction * float(Spells.RANGE[spell])
	var aimed := _trace(player, origin, end)
	# Un objet ou un leurre sur la ligne de tir garde toujours la priorité.
	if precise and (aimed.has("body") or aimed.has("clone")):
		return aimed
	if aimed.get("body") is Fighter:
		return {"at": aimed.body.center(), "body": aimed.body}
	var limit: Vector3 = aimed.at
	var depth := origin.distance_to(limit)
	var selected := aimed
	if aimed.has("blocked") and not precise:
		selected.at = limit - direction * minf(depth, 0.04)
	for target: Fighter in sim.players.values():
		if target == player or not sim.alive(target) or sim.allies(player.id, target.id):
			continue
		var center := target.center()
		var distance := direction.dot(center - origin)
		if distance <= 0.0 or distance >= depth:
			continue
		if _capsule_intersection(origin, limit, center, target.height(), margin).is_finite() \
			and _trace(player, origin, center).get("body") == target:
			depth = distance
			selected = {"at": origin + direction * depth, "body": target}
	return selected

func _cast_astre(player: Fighter) -> void:
	const SPELL := Spells.ASTRE
	var selected := _aim_fighter(player, SPELL, Spells.ASTRE_AIM_MARGIN)
	var victim := selected.get("body") as Fighter
	if victim == null:
		var reason := "Obstacle" if selected.has("blocked") or selected.has("body") else "Cible hors de portée ou manquée"
		if _dispel_clone(selected, player, SPELL):
			reason = "Double dissipé"
		sim.emit_effect("miss", player.id, 0, SPELL, selected.at, selected.at, 0.0, reason)
		return
	if victim.spawn_guard > 0.0 or victim.anchor > 0.0 or victim.astre_locked \
		or victim.barrage_locked or victim.gravity_pending or victim.pin > 0.0:
		var point := victim.center()
		sim.emit_effect("miss", player.id, 0, SPELL, point, point, 0.0, "Cible protégée")
		return
	if victim.reflect > 0.0:
		_reflect(player, victim, SPELL)
		var point := victim.center()
		sim.emit_effect("miss", player.id, 0, SPELL, point, point, 0.0, "Astre repoussé par Ricochet")
		return
	var from := victim.center()
	var lift := Spells.ASTRE_LIFT * (0.34 if victim.shield > 0.0 else 1.0)
	var up: Vector3 = sim.global_basis * Vector3.UP
	var contact := KinematicCollision3D.new()
	if victim.test_move(victim.global_transform, up * lift, contact, victim.safe_margin):
		lift = maxf(0.0, contact.get_travel().dot(up.normalized()) / up.length() - 0.05)
	var to := from + Vector3.UP * lift
	victim.hold_astre()
	astres[player.id] = {"target": victim.id, "start": sim.clock, "a": from, "b": to, "point": from}
	sim.emit_effect("cast", player.id, victim.id, SPELL, from, to, Spells.ASTRE_TIME)

func cancel_astre_for(id: int) -> void:
	for owner: int in astres.keys():
		if astres.has(owner) and (owner == id or astres[owner].target == id):
			_cancel_astre(owner)

func _cancel_astre(id: int) -> void:
	var astre: Dictionary = astres[id]
	_release_astre(id)
	sim.emit_effect("miss", id, astre.target, Spells.ASTRE, astre.point, astre.point, 0.0, "Astre interrompu")

func _release_astre(id: int) -> void:
	var victim: Fighter = sim.players.get(astres[id].target)
	astres.erase(id)
	if sim.alive(victim):
		victim.astre_locked = false
		victim.landing_protected = true

func _tick_astres() -> void:
	for id: int in astres.keys():
		if not astres.has(id):
			continue
		var astre: Dictionary = astres[id]
		var source: Fighter = sim.players.get(id)
		var victim: Fighter = sim.players.get(astre.target)
		if not sim.alive(source) or source.stun > 0.0 or source.silence > 0.0 \
			or source.barrage_locked or source.astre_locked or source.gravity_pending or source.pin > 0.0 \
			or source.rewind > 0.0 or source.position.y < sim.FALL_LIMIT \
			or not sim.alive(victim) or not victim.astre_locked or victim.spawn_guard > 0.0 \
			or victim.anchor > 0.0 or victim.gravity_pending or victim.position.y < sim.FALL_LIMIT \
			or sim.allies(id, victim.id):
			_cancel_astre(id)
			continue
		var elapsed: float = sim.clock - astre.start
		var progress := smoothstep(0.0, Spells.ASTRE_LIFT_TIME, elapsed)
		var goal: Vector3 = astre.a.lerp(astre.b, progress)
		var travel := goal - victim.center()
		if travel.length_squared() > 0.00000001:
			victim.move_and_collide(sim.global_basis * travel, false, victim.safe_margin)
			victim.force_update_transform()
		astre.point = victim.center()
		if astre.point.distance_squared_to(goal) > 0.0025:
			_cancel_astre(id)
		elif elapsed + 0.000001 >= Spells.ASTRE_TIME:
			_release_astre(id)
			_explode_astre(source, victim, astre.b)

func _explode_astre(source: Fighter, victim: Fighter, center: Vector3) -> void:
	const SPELL := Spells.ASTRE
	const RADIUS := Spells.ASTRE_RADIUS
	sim.emit_effect("impact", source.id, victim.id, SPELL, center, center, RADIUS)
	for entry in _around(center, RADIUS, source.id):
		var target = entry.body
		var offset: Vector3 = entry.point - center
		var intensity := 1.0 - clampf(offset.length() / RADIUS, 0.0, 1.0)
		var outward := offset.slide(Vector3.UP).normalized()
		if outward.is_zero_approx():
			outward = (center - source.center()).slide(Vector3.UP).normalized()
		var force := outward * lerpf(6.0, 14.0, intensity) + Vector3.UP * lerpf(1.0, 3.0, intensity)
		if target is Fighter:
			var amount := lerpf(Spells.ASTRE_EDGE_DAMAGE, Spells.ASTRE_DAMAGE, intensity)
			if sim.damage(target, amount, source.id, SPELL, "Naissance de l’astre divin"):
				sim.push(target, force, source.id, SPELL, target != victim)
		else:
			target.apply_push(force, source.id, SPELL)
	if is_instance_valid(sim.shutters):
		sim.shutters.break_in_radius(center, RADIUS)

func _palm_tick(zone: Dictionary) -> bool:
	if zone.age < Spells.PALM_CLAP_TIME:
		return false
	var victim: Fighter
	var closest := Spells.PALM_CLAP_RADIUS * Spells.PALM_CLAP_RADIUS
	for target: Fighter in sim.players.values():
		if target.id == zone.source or not sim.alive(target) or target.spawn_guard > 0.0 or sim.allies(zone.source, target.id):
			continue
		if target.id == zone.target and target.deaths != zone.deaths:
			continue
		var center := target.center()
		var distance: float = center.distance_squared_to(zone.point)
		if distance > closest or not sim.visible_to(zone.point, center) or not sim.visible_to(zone.origin, center):
			continue
		victim = target
		closest = distance
	if victim != null and sim.damage(victim, 46.0, zone.source, Spells.PALM, "Paume des mille mains") and sim.alive(victim):
		_stun(victim, 0.65)
	return true

func _rupture_tick(zone: Dictionary) -> bool:
	var times := [0.0, 0.37, 0.72]
	var pulse: int = zone.pulse
	if zone.age < times[pulse]:
		return false
	var radius: float = zone.radius - float(pulse) * 0.78
	for entry in _around(zone.point, radius, zone.source):
		var delta: Vector3 = zone.point - entry.point
		var target = entry.body
		var force := delta.normalized() * minf(delta.length() * (4.7 + float(pulse)), 19.0)
		if target is Fighter:
			sim.damage(target, [11.0, 14.0, 24.0][pulse], zone.source, 12, "Rupture spatiale")
			sim.push(target, force, zone.source, 12)
		else:
			target.apply_push(force, zone.source, 12)
	if pulse == 0 and is_instance_valid(sim.shutters):
		sim.shutters.break_in_radius(zone.point, radius)
	zone.pulse += 1
	return zone.pulse >= times.size()

func _singularity_tick(zone: Dictionary, dt: float) -> bool:
	var point: Vector3 = zone.point
	var source: int = zone.source
	var expel: bool = zone.age >= 1.22
	for entry in _around(point, zone.radius, source):
		var target = entry.body
		var to_point: Vector3 = point - entry.point
		var force := to_point.limit_length(1.0) * (22.0 * dt)
		if expel:
			var horizontal := -to_point.slide(Vector3.UP).normalized()
			if horizontal.length_squared() < 0.001:
				horizontal = Vector3.FORWARD
			force = (horizontal + Vector3.UP * 0.49).normalized() * 25.0
		if target is Fighter:
			if expel:
				sim.damage(target, 36.0, source, 13, "Sphère de l’espace infini")
			sim.push(target, force, source, 13, expel)
		else:
			target.apply_push(force, source, 13)
	if expel and is_instance_valid(sim.shutters):
		sim.shutters.break_in_radius(point, zone.radius)
	return expel

func _loop_tick(zone: Dictionary) -> bool:
	var records: Dictionary = zone.records
	var contenders := _around(zone.point, zone.radius, zone.source)
	for entry in contenders:
		var target = entry.body
		if records.has(target):
			continue
		if target is Fighter:
			if target.spawn_guard > 0.0:
				continue
			records[target] = {"center": target.center(), "vel": target.velocity, "deaths": target.deaths}
		else:
			records[target] = {"pos": target.position, "rot": target.rotation,
				"vel": target.linear_velocity, "spin": target.angular_velocity}
	if zone.age < 1.12 * (zone.pulse + 1):
		return false
	for entry in contenders:
		var target = entry.body
		if not records.has(target) or target.anchor > 0.0:
			continue
		var saved: Dictionary = records[target]
		if target is Fighter:
			if target.deaths != saved.deaths or target.spawn_guard > 0.0 \
				or target.gravity_pending or target.pin > 0.0 or target.astre_locked:
				continue
			var feet: Vector3 = saved.center - target.up_direction * target.height() * 0.5
			var destination: Vector3 = sim.nearest_walkable(target, feet)
			if destination.is_finite():
				sim.place(target, destination, saved.vel)
				sim.damage(target, 10.0, zone.source, 14, "Boucle temporelle")
		elif _prop_fits(target, saved.pos, saved.rot):
			target.place_at(saved.pos, saved.rot, saved.vel, saved.spin)
	zone.pulse += 1
	return zone.pulse >= 3

func _field_center(player: Fighter, reach: float) -> Vector3:
	var at := player.eye() + player.aim() * reach
	var hit := _attack_ray(player, player.eye(), at)
	if hit.is_empty():
		return at
	return hit.position + hit.normal * 0.28 if hit.collider is StaticBody3D else hit.position

func _around(point: Vector3, radius: float, source: int) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for target: Fighter in sim.players.values():
		if target.id == source or not sim.alive(target) or sim.allies(source, target.id):
			continue
		var at := target.center()
		if at.distance_squared_to(point) <= radius * radius and sim.visible_to(point, at):
			candidates.append({"body": target, "point": at})
	for target: Prop in sim.props:
		if target.position.distance_squared_to(point) <= radius * radius and sim.visible_to(point, target.position):
			candidates.append({"body": target, "point": target.position})
	return candidates

func _attack_ray(player: Fighter, origin: Vector3, end: Vector3, hit_inside := false) -> Dictionary:
	var excluded: Array[RID] = [player.get_rid()]
	if not sim.teams.is_empty():
		for teammate: Fighter in sim.players.values():
			if sim.allies(player.id, teammate.id):
				excluded.append(teammate.get_rid())
	return sim.ray(origin, end, 1 | 2 | 4, excluded, hit_inside)

func _trace(player: Fighter, origin: Vector3, end: Vector3) -> Dictionary:
	var selected := {"at": end}
	var collision := _attack_ray(player, origin, end, true)
	if not collision.is_empty():
		selected.at = collision.position
		if collision.collider is Fighter and sim.alive(collision.collider) or collision.collider is Prop:
			selected.body = collision.collider
		else:
			selected.blocked = true
			selected.obstacle = collision.collider
	var nearest := origin.distance_squared_to(selected.at)
	for clone: Dictionary in sim.clones:
		if clone.id == player.id or sim.allies(player.id, clone.id):
			continue
		var center: Vector3 = clone.pos + Vector3.UP * (Fighter.STAND * 0.5)
		var point := _capsule_intersection(origin, end, center, Fighter.STAND)
		if point.is_finite() and origin.distance_squared_to(point) < nearest:
			nearest = origin.distance_squared_to(point)
			selected = {"at": point, "clone": clone}
	return selected

func _trace_projectile(player: Fighter, origin: Vector3, end: Vector3, include_clones: bool = true, radius: float = 0.0) -> Dictionary:
	var hit: Dictionary = sim.ray(origin, end, 1, [], true)
	var selected := {"at": end}
	var nearest := 1.00001
	if not hit.is_empty():
		selected = {"at": hit.position, "blocked": true, "normal": hit.normal, "rid": hit.rid}
		nearest = _segment_fraction(origin, end, hit.position)
	if radius > 0.0:
		var wall := _projectile_wall(origin, end, radius)
		if not wall.is_empty() and wall.fraction < nearest:
			nearest = wall.fraction
			selected = {"at": wall.at, "blocked": true}
	# Le trajet relatif couvre les corps qui traversent la ligne de tir entre deux pas.
	for body: Fighter in sim.players.values():
		if body == player or not sim.alive(body) or sim.allies(player.id, body.id):
			continue
		var center := body.center()
		var relative_origin: Vector3 = origin + center - previous_bodies.get(body, center)
		var contact := _capsule_intersection(relative_origin, end, center, body.height(), radius)
		var fraction := _segment_fraction(relative_origin, end, contact)
		if fraction < nearest:
			nearest = fraction
			selected = {"at": origin.lerp(end, fraction), "body": body}
	for cube: Prop in sim.props:
		var relative_origin: Vector3 = origin + cube.position - previous_bodies.get(cube, cube.position)
		var to_local := cube.transform.affine_inverse()
		var contact: Variant = Prop.intersect_local(cube.kind, to_local * relative_origin, to_local * end, radius)
		if contact == null:
			continue
		var fraction := _segment_fraction(relative_origin, end, cube.transform * contact)
		if fraction < nearest:
			nearest = fraction
			selected = {"at": origin.lerp(end, fraction), "body": cube}
	if not include_clones:
		return selected
	for clone: Dictionary in sim.clones:
		if clone.id == player.id or sim.allies(player.id, clone.id):
			continue
		var center: Vector3 = clone.pos + Vector3.UP * (Fighter.STAND * 0.5)
		var relative_origin: Vector3 = origin + clone.pos - previous_clones.get(clone.id, clone.pos)
		var contact := _capsule_intersection(relative_origin, end, center, Fighter.STAND, radius)
		var fraction := _segment_fraction(relative_origin, end, contact)
		if fraction < nearest:
			nearest = fraction
			selected = {"at": origin.lerp(end, fraction), "clone": clone}
	return selected

func _projectile_wall(origin: Vector3, end: Vector3, radius: float) -> Dictionary:
	projectile_shape.radius = radius
	projectile_sweep.transform = Transform3D(Basis.IDENTITY, origin)
	var space: PhysicsDirectSpaceState3D = sim.get_world_3d().direct_space_state
	projectile_sweep.motion = Vector3.ZERO
	# Le balayage ignore les obstacles que la sphère touche déjà au départ.
	var contact := space.get_rest_info(projectile_sweep)
	if not contact.is_empty():
		return {"at": contact.point, "fraction": 0.0}
	projectile_sweep.motion = end - origin
	var fractions := space.cast_motion(projectile_sweep)
	if fractions.is_empty() or fractions[0] >= 1.0:
		return {}
	var center := origin.lerp(end, fractions[1])
	projectile_sweep.transform.origin = center + origin.direction_to(end) * 0.002
	projectile_sweep.motion = Vector3.ZERO
	contact = space.get_rest_info(projectile_sweep)
	return {"at": contact.get("point", center), "fraction": fractions[0]}

func _segment_fraction(origin: Vector3, end: Vector3, point: Vector3) -> float:
	if not point.is_finite():
		return INF
	var distance_squared := origin.distance_squared_to(end)
	return sqrt(origin.distance_squared_to(point) / distance_squared) if distance_squared > 0.0 else 0.0

func _capsule_intersection(origin: Vector3, end: Vector3, center: Vector3, height: float, padding: float = 0.0) -> Vector3:
	var radius := Fighter.RADIUS + padding
	var half_cylinder := height * 0.5 - Fighter.RADIUS
	var relative := origin - center
	var closest_on_axis := Vector3.UP * clampf(relative.y, -half_cylinder, half_cylinder)
	if relative.distance_squared_to(closest_on_axis) <= radius * radius:
		return origin
	var nearest := Vector3.INF
	# Le cylindre de Geometry3D suit Z. La capsule du combattant suit Y.
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	var cylinder := Geometry3D.segment_intersects_cylinder(turn * relative, turn * (end - center), 2.0 * half_cylinder, radius)
	if not cylinder.is_empty():
		nearest = turn.transposed() * cylinder[0] + center
	for offset in [-half_cylinder, half_cylinder]:
		var cap := Geometry3D.segment_intersects_sphere(origin, end, center + Vector3.UP * offset, radius)
		if not cap.is_empty() and origin.distance_squared_to(cap[0]) < origin.distance_squared_to(nearest):
			nearest = cap[0]
	return nearest

func _punch_target(player: Fighter, selected: Dictionary, reach: float, forward: Vector3) -> Dictionary:
	var origin := player.eye() - player.up_direction * 0.30
	var closest := minf(reach, player.eye().distance_to(selected.at))
	for target: Fighter in sim.players.values():
		if target == player or not sim.alive(target) or sim.allies(player.id, target.id):
			continue
		var point := target.center() + target.up_direction * 0.23
		var delta := point - origin
		var depth := delta.dot(forward)
		if depth <= 0.0 or depth > closest or delta.slide(forward).length_squared() > 0.62 * 0.62:
			continue
		var hit := _attack_ray(player, origin, point)
		if not hit.is_empty() and hit.collider == target:
			closest = depth
			selected = {"body": target, "at": hit.position}
	return selected

func _dispel_clone(selected: Dictionary, player: Fighter, spell: int) -> bool:
	if not selected.has("clone"):
		return false
	sim.clones.erase(selected.clone)
	sim.emit_effect("hit", player.id, 0, spell, player.eye(), selected.at, 0.0, "Le double se dissipe")
	return true

func _prop_fits(prop: Prop, at: Vector3, euler: Vector3, extra: RID = RID()) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = prop.collider.shape
	query.transform = sim.global_transform * Transform3D(Basis.from_euler(euler), at)
	query.collision_mask = 1 | 2 | 4
	var excluded_rids: Array[RID] = [prop.get_rid()]
	if extra.is_valid():
		excluded_rids.append(extra)
	query.exclude = excluded_rids
	return sim.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
