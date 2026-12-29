extends RefCounted

const Fighter = preload("res://sim/fighter.gd")
const Prop = preload("res://sim/prop.gd")
const Spells = preload("res://sim/spells.gd")
const WALL_PUNCH_CHARGE := 0.75

var sim: Node3D
var zones: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var previous_bodies: Dictionary = {}
var previous_clones: Dictionary = {}

func clear() -> void:
	zones.clear()
	projectiles.clear()
	previous_bodies.clear()
	previous_clones.clear()

func remove_owner(id: int) -> void:
	for index in range(zones.size() - 1, -1, -1):
		if zones[index].source == id:
			zones.remove_at(index)
	for index in range(projectiles.size() - 1, -1, -1):
		if projectiles[index].source == id:
			projectiles.remove_at(index)

func cast(player: Fighter, spell: int, alt: bool) -> void:
	if spell < 0 or spell >= Spells.CD.size() or not sim.alive(player):
		return
	if not player.kit.has(spell) and not (sim.training and player.id == 1):
		return
	if player.stun > 0.0:
		_deny(player, spell, "Paralysé")
		return
	if player.gravity_pending or player.pin > 0.0:
		_deny(player, spell, "Plaqué au sol")
		return
	if player.rewind > 0.0:
		_deny(player, spell, "Retour en cours")
		return
	if player.silence > 0.0:
		_deny(player, spell, "Sous Silence")
		return
	if not player.windup.is_empty():
		_deny(player, spell, "Canalisation en cours")
		return
	if player.cd[spell] > 0.0:
		_deny(player, spell, "Pouvoir en recharge")
		return
	if spell >= 12:
		_prepare_ultimate(player, spell)
		return
	player.spawn_guard = 0.0
	var origin := player.eye()
	var cooldown: float = Spells.CD[spell]
	if player.pact == 3 and player.is_on_floor() and player.velocity.length() < 0.8:
		cooldown *= 0.78
	if Spells.SPEED[spell] > 0.0:
		player.cd[spell] = cooldown
		_launch(player, spell)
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
	player.spawn_guard = 0.0
	var range_m := lerpf(Spells.PUNCH_MIN_RANGE, Spells.PUNCH_MAX_RANGE, strength)
	var origin := player.eye()
	var selected := _trace(player, origin, origin + player.aim() * range_m)
	if not selected.has("body") and not selected.has("clone"):
		selected = _punch_target(player, selected, range_m)
	var target: Node3D = selected.get("body")
	var point: Vector3 = selected.at
	var id := 0
	if _dispel_clone(selected, player, -1):
		id = selected.clone.id
	elif target is Fighter:
		id = target.id
		var damage := lerpf(Spells.PUNCH_MIN_DAMAGE, Spells.PUNCH_MAX_DAMAGE, strength)
		if sim.damage(target, damage, player.id, -1, "Coup de poing"):
			var direction: Vector3 = (target.center() - player.center()).normalized()
			var power := lerpf(0.55, 12.5, strength * strength)
			var impulse: Vector3 = (direction + target.up_direction * strength * 0.28).normalized() * power
			sim.push(target, impulse, player.id, -1, strength >= 0.60)
	elif target is Prop:
		var power := lerpf(4.1, 15.1, strength)
		target.apply_push(player.aim() * power + Vector3.UP * power * 0.24, player.id, -1)
		target.apply_torque_impulse(Vector3.UP.cross(player.aim()) * power * 0.14)
	elif strength >= WALL_PUNCH_CHARGE:
		_break_wall_hit(selected, player.aim())
	sim.emit_effect("punch", player.id, id, -1, origin, point, strength)

func _launch(player: Fighter, spell: int) -> void:
	var origin := player.eye()
	var direction := player.aim()
	var reach: float = Spells.RANGE[spell]
	var speed: float = Spells.SPEED[spell]
	projectiles.append({"source": player.id, "spell": spell, "origin": origin, "point": origin,
		"direction": direction, "remaining": reach, "speed": speed})
	sim.emit_effect("shot", player.id, 0, spell, origin, origin + direction * reach, speed)

func advance_projectiles(dt: float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var player: Fighter = sim.players.get(shot.source)
		var travel := minf(shot.remaining, shot.speed * dt)
		var end: Vector3 = shot.point + shot.direction * travel
		var selected := _trace_projectile(player, shot.point, end)
		shot.remaining -= travel
		if shot.remaining <= 0.0 or selected.has("body") or selected.has("clone") or selected.has("blocked"):
			projectiles.remove_at(index)
			var result := _resolve_target(player, shot.spell, selected)
			_emit_result("impact", player, shot.spell, shot.origin, result)
		else:
			shot.point = end

func record_projectile_positions() -> void:
	previous_bodies.clear()
	previous_clones.clear()
	if projectiles.is_empty():
		return
	for body: Fighter in sim.players.values():
		if sim.alive(body):
			previous_bodies[body] = body.center()
	for cube: Prop in sim.props:
		previous_bodies[cube] = cube.position
	for clone: Dictionary in sim.clones:
		previous_clones[clone.id] = clone.pos

func _emit_result(kind: String, player: Fighter, spell: int, origin: Vector3, result: Dictionary) -> void:
	var miss: String = result.get("miss", "")
	if not miss.is_empty():
		sim.emit_effect("miss", player.id, 0, spell, origin, result.b, 0.0, miss)
		return
	sim.emit_effect(kind, player.id, result.get("target", 0), spell, origin,
		result.get("b", origin), result.get("value", 0.0), result.get("msg", ""))

func tick(dt: float) -> void:
	for player: Fighter in sim.players.values():
		if player.windup.is_empty():
			continue
		if player.stun > 0.0 or player.silence > 0.0 or not sim.alive(player):
			interrupt(player, "Canalisation interrompue")
			continue
		if player.position.distance_squared_to(player.windup.origin) > 18.5:
			interrupt(player, "Canalisation rompue par le déplacement")
			continue
		player.windup.time -= dt
		if player.windup.time <= 0.0:
			_release_ultimate(player)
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
		if done:
			zones.remove_at(index)

func interrupt(player: Fighter, msg: String) -> void:
	if player.windup.is_empty():
		return
	var spell: int = player.windup.spell
	player.windup.clear()
	player.ult = maxf(player.ult, 55.0)
	player.cd[spell] = 4.0
	_deny(player, spell, msg)

func _deny(player: Fighter, spell: int, message: String) -> void:
	sim.emit_effect("deny", player.id, player.id, spell, player.eye(), player.eye(), 0.0, message)

func _targeted(player: Fighter, spell: int, alt: bool) -> Dictionary:
	if spell == 7 and alt:
		return _anchor(player, player)
	var origin := player.eye()
	var selected := _trace(player, origin, origin + player.aim() * float(Spells.RANGE[spell]))
	if spell == 7 and not selected.has("body") and not selected.has("clone"):
		return _anchor(player, player)
	return _resolve_target(player, spell, selected)

func _resolve_target(player: Fighter, spell: int, selected: Dictionary) -> Dictionary:
	if _dispel_clone(selected, player, spell):
		return {"b": selected.at, "msg": "Double dissipé"}
	var target: Node3D = selected.get("body")
	if target == null:
		return {"b": selected.at, "miss": "Obstacle" if selected.has("blocked") else "Tir manqué"}
	var source := player
	if target is Fighter:
		if target.spawn_guard > 0.0:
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
	if result.has("error"):
		return {"b": selected.at, "miss": result.error}
	result.b = selected.at
	return result

func _pull(source: Fighter, target: Node3D) -> Dictionary:
	if target.anchor > 0.0:
		return {"error": "Cible ancrée"}
	if target is Prop:
		var toward := source.center() - target.position
		var speed := clampf(toward.length() * 2.05, 7.0, 22.0)
		target.apply_push(toward.normalized() * speed + Vector3.UP * 1.6, source.id, 0)
		return {"value": speed, "msg": "Attraction"}
	var victim := target as Fighter
	if victim.gravity_pending or victim.pin > 0.0:
		return {"error": "Cible plaquée au sol"}
	victim.cancel_traversal()
	var flat := (victim.position - source.position).slide(source.up_direction)
	var offset := flat.limit_length(Spells.PULL_STOP)
	var destination := source.position + offset
	if victim.up_direction != source.up_direction:
		destination += source.up_direction * victim.height()
	var start := victim.position
	var travel := destination - start
	if travel.length_squared() > 0.0001:
		victim.move_and_collide(travel, false, victim.safe_margin)
		victim.force_update_transform()
		if victim.position.distance_squared_to(start) < 0.0001 and flat.length() > Spells.PULL_STOP:
			return {"error": "Attraction obstruée"}
	victim.impact_time = 0.0
	victim.last_attacker = source.id
	victim.attacker_time = 5.0
	var duration := _stun(victim, Spells.PULL_STUN, "Effacement")
	victim.velocity = Vector3.ZERO
	return {"target": victim.id, "value": duration, "msg": "Attraction"}

func _paralyze(source: Fighter, target: Node3D) -> Dictionary:
	if target is Prop:
		target.lock(0.40)
		return {"b": target.position, "value": 0.40}
	var duration := _stun(target, Spells.PARALYSIS_STUN, "Paralysie")
	sim.damage(target, Spells.PARALYSIS_DAMAGE, source.id, 1, "Paralysie")
	return {"target": target.id, "value": duration}

func _stun(target: Fighter, base_duration: float, spell_name: String) -> float:
	var duration: float = sim.control(target, base_duration)
	target.cancel_traversal()
	target.stun = maxf(target.stun, duration)
	target.velocity = target.up_direction * minf(0.0, target.velocity.dot(target.up_direction))
	target.charging = false
	target.charge = 0.0
	target.slide = 0.0
	target.jump_buffer = 0.0
	interrupt(target, "Canalisation interrompue par %s" % spell_name)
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
			sim.push(victim, (away.slide(victim.up_direction).normalized() + victim.up_direction * 0.36).normalized() * strength, source.id, 2)
		if distance < closest:
			closest = distance
			result = {"b": entry.point, "value": reach, "target": target.id if target is Fighter else 0}
	# Les cibles derrière la maçonnerie restent abritées pendant cette impulsion.
	if _break_wall_hit(wall_hit, forward) and from.distance_to(wall_hit.at) < closest:
		result = {"b": wall_hit.at, "value": reach, "msg": "Maçonnerie brisée"}
	return result

func _break_wall_hit(selected: Dictionary, direction: Vector3) -> bool:
	if not is_instance_valid(sim.shutters) or not selected.has("obstacle"):
		return false
	return sim.shutters.break_at(selected.obstacle, selected.at, direction)

func _swap(source: Fighter, target: Node3D) -> Dictionary:
	if source.anchor > 0.0 or target.anchor > 0.0:
		return {"error": "Permutation bloquée par Ancrage"}
	if target is Fighter and (target.gravity_pending or target.pin > 0.0):
		return {"error": "Cible plaquée au sol"}
	var source_center := source.center()
	var target_center: Vector3 = target.center() if target is Fighter else target.position
	var destination := target_center - source.up_direction * source.height() * 0.5
	if target is Prop and target.inv <= 0.0 and source.inv <= 0.0:
		# Un cube au sol est plus bas qu’un combattant.
		destination.y = maxf(destination.y, target_center.y - 0.34)
	if not sim.can_place(source, destination, [target.get_rid()]):
		return {"error": "Destination trop étroite"}
	if target is Fighter:
		var other_destination: Vector3 = source_center - target.up_direction * target.height() * 0.5
		if not sim.can_place(target, other_destination, [source.get_rid()]):
			return {"error": "Destination trop étroite"}
		sim.place(source, destination, source.velocity)
		sim.place(target, other_destination, target.velocity)
		return {"b": target_center, "target": target.id}
	if not _cube_fits(target, source_center, target.rotation, source.get_rid()):
		return {"error": "Destination trop étroite"}
	sim.place(source, destination, source.velocity)
	target.place_at(source_center, target.rotation, target.linear_velocity, target.angular_velocity)
	return {"b": target_center}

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
	interrupt(target, "Canalisation interrompue par Gravité")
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
		return {"error": "Cible plaquée au sol"}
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
	interrupt(target, "Canalisation interrompue par Silence")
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

func _prepare_ultimate(player: Fighter, spell: int) -> void:
	if player.ult < 100.0:
		_deny(player, spell, "Ultime en charge")
		return
	player.spawn_guard = 0.0
	var point := _field_center(player, Spells.RANGE[spell])
	var duration: float = Spells.ULT_PREP[spell - 12]
	player.ult = 0.0
	player.windup = {"spell": spell, "point": point, "time": duration, "origin": player.position}
	sim.emit_effect("warn", player.id, 0, spell, player.eye(), point, duration, "Canalisation")

func _release_ultimate(player: Fighter) -> void:
	var spell: int = player.windup.spell
	var point: Vector3 = player.windup.point
	var radius: float = Spells.ULT_RADIUS[spell - 12]
	player.windup.clear()
	player.cd[spell] = Spells.CD[spell]
	zones.append({"spell": spell, "source": player.id, "point": point, "age": 0.0,
		"radius": radius, "pulse": 0, "records": {}})
	sim.emit_effect("cast", player.id, 0, spell, player.eye(), point, radius)

func _rupture_tick(zone: Dictionary) -> bool:
	var times := [0.04, 0.37, 0.72]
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
				or target.gravity_pending or target.pin > 0.0:
				continue
			var feet: Vector3 = saved.center - target.up_direction * target.height() * 0.5
			var destination: Vector3 = sim.nearest_walkable(target, feet)
			if destination.is_finite():
				sim.place(target, destination, saved.vel)
				sim.damage(target, 10.0, zone.source, 14, "Boucle temporelle")
		elif _cube_fits(target, saved.pos, saved.rot):
			target.place_at(saved.pos, saved.rot, saved.vel, saved.spin)
	zone.pulse += 1
	return zone.pulse >= 3

func _field_center(player: Fighter, reach: float) -> Vector3:
	var at := player.eye() + player.aim() * reach
	var hit: Dictionary = sim.ray(player.eye(), at, 1 | 2 | 4, [player.get_rid()])
	if hit.is_empty():
		return at
	return hit.position + hit.normal * 0.28 if hit.collider is StaticBody3D else hit.position

func _around(point: Vector3, radius: float, exclude_id: int) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for target: Fighter in sim.players.values():
		if target.id == exclude_id or not sim.alive(target):
			continue
		var at := target.center()
		if at.distance_squared_to(point) <= radius * radius and sim.visible_to(point, at):
			candidates.append({"body": target, "point": at})
	for target: Prop in sim.props:
		if target.position.distance_squared_to(point) <= radius * radius and sim.visible_to(point, target.position):
			candidates.append({"body": target, "point": target.position})
	return candidates

func _trace(player: Fighter, origin: Vector3, end: Vector3) -> Dictionary:
	var selected := {"at": end}
	var collision: Dictionary = sim.ray(origin, end, 1 | 2 | 4, [player.get_rid()], true)
	if not collision.is_empty():
		selected.at = collision.position
		if collision.collider is Fighter and sim.alive(collision.collider) or collision.collider is Prop:
			selected.body = collision.collider
		else:
			selected.blocked = true
			selected.obstacle = collision.collider
	var nearest := origin.distance_squared_to(selected.at)
	for clone: Dictionary in sim.clones:
		if clone.id == player.id:
			continue
		var center: Vector3 = clone.pos + Vector3.UP * (Fighter.STAND * 0.5)
		var point := _capsule_intersection(origin, end, center, Fighter.STAND)
		if point.is_finite() and origin.distance_squared_to(point) < nearest:
			nearest = origin.distance_squared_to(point)
			selected = {"at": point, "clone": clone}
	return selected

func _trace_projectile(player: Fighter, origin: Vector3, end: Vector3) -> Dictionary:
	var hit: Dictionary = sim.ray(origin, end, 1, [], true)
	var selected := {"at": end}
	var nearest := 1.00001
	if not hit.is_empty():
		selected = {"at": hit.position, "blocked": true}
		nearest = _segment_fraction(origin, end, hit.position)
	# Le trajet relatif couvre les corps qui traversent la ligne de tir entre deux pas.
	for body: Fighter in sim.players.values():
		if body == player or not sim.alive(body):
			continue
		var center := body.center()
		var relative_origin: Vector3 = origin + center - previous_bodies.get(body, center)
		var contact := _capsule_intersection(relative_origin, end, center, body.height())
		var fraction := _segment_fraction(relative_origin, end, contact)
		if fraction < nearest:
			nearest = fraction
			selected = {"at": origin.lerp(end, fraction), "body": body}
	for cube: Prop in sim.props:
		var relative_origin: Vector3 = origin + cube.position - previous_bodies.get(cube, cube.position)
		var to_local := cube.transform.affine_inverse()
		var contact: Variant = Prop.intersect_local(cube.kind,to_local * relative_origin,to_local * end)
		if contact == null:
			continue
		var fraction := _segment_fraction(relative_origin, end, cube.transform * contact)
		if fraction < nearest:
			nearest = fraction
			selected = {"at": origin.lerp(end, fraction), "body": cube}
	for clone: Dictionary in sim.clones:
		if clone.id == player.id:
			continue
		var center: Vector3 = clone.pos + Vector3.UP * (Fighter.STAND * 0.5)
		var relative_origin: Vector3 = origin + clone.pos - previous_clones.get(clone.id, clone.pos)
		var contact := _capsule_intersection(relative_origin, end, center, Fighter.STAND)
		var fraction := _segment_fraction(relative_origin, end, contact)
		if fraction < nearest:
			nearest = fraction
			selected = {"at": origin.lerp(end, fraction), "clone": clone}
	return selected

func _segment_fraction(origin: Vector3, end: Vector3, point: Vector3) -> float:
	if not point.is_finite():
		return INF
	var distance_squared := origin.distance_squared_to(end)
	return sqrt(origin.distance_squared_to(point) / distance_squared) if distance_squared > 0.0 else 0.0

func _capsule_intersection(origin: Vector3, end: Vector3, center: Vector3, height: float) -> Vector3:
	const RADIUS := Fighter.RADIUS
	var half_cylinder := height * 0.5 - RADIUS
	var relative := origin - center
	var closest_on_axis := Vector3.UP * clampf(relative.y, -half_cylinder, half_cylinder)
	if relative.distance_squared_to(closest_on_axis) <= RADIUS * RADIUS:
		return origin
	var nearest := Vector3.INF
	var cylinder := Geometry3D.segment_intersects_cylinder(relative, end - center, 2.0 * half_cylinder, RADIUS)
	if not cylinder.is_empty():
		nearest = cylinder[0] + center
	for offset in [-half_cylinder, half_cylinder]:
		var cap := Geometry3D.segment_intersects_sphere(origin, end, center + Vector3.UP * offset, RADIUS)
		if not cap.is_empty() and origin.distance_squared_to(cap[0]) < origin.distance_squared_to(nearest):
			nearest = cap[0]
	return nearest

func _punch_target(player: Fighter, selected: Dictionary, reach: float) -> Dictionary:
	var origin := player.eye() - player.up_direction * 0.30
	var forward := player.aim()
	var closest := minf(reach, player.eye().distance_to(selected.at))
	for target: Fighter in sim.players.values():
		if target == player or not sim.alive(target):
			continue
		var point := target.center() + target.up_direction * 0.23
		var delta := point - origin
		var depth := delta.dot(forward)
		if depth <= 0.0 or depth > closest or delta.slide(forward).length_squared() > 0.62 * 0.62:
			continue
		var hit: Dictionary = sim.ray(origin, point, 1 | 2 | 4, [player.get_rid()])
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

func _cube_fits(cube: Prop, at: Vector3, euler: Vector3, extra: RID = RID()) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * 0.69
	query.shape = shape
	query.transform = Transform3D(Basis.from_euler(euler), sim.to_global(at))
	query.collision_mask = 1 | 2 | 4
	var excluded_rids: Array[RID] = [cube.get_rid()]
	if extra.is_valid():
		excluded_rids.append(extra)
	query.exclude = excluded_rids
	return sim.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
