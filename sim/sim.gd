extends Node3D

signal fx(event: Dictionary)

const Fighter = preload("res://sim/fighter.gd")
const Prop = preload("res://sim/prop.gd")
const Spells = preload("res://sim/spells.gd")
const Combat = preload("res://sim/combat.gd")
const Shutters = preload("res://world/shutters.gd")

const DEFAULT_KIT := [0, 1, 2, 5, 13]
const HISTORY_TIME := 3.4
const RESPAWN_TIME := 2.45
const FALL_LIMIT := -10.0

var players: Dictionary = {}
var teams: Dictionary = {}
var team_scores: Array[int] = [0, 0]
var props: Array[Prop] = []
var spawns: Array = []
var spawn_slots: Dictionary = {}
var clones: Array[Dictionary] = []
var combat := Combat.new()
var clock := 0.0
var training := false
var one_life := false
var safe_center := Vector2.ZERO
var safe_radius := INF
var bots_active := true
var shutters: Shutters

func _init() -> void:
	combat.sim = self

func start(roster: Dictionary, kits: Dictionary, start_points: Array, prop_points: Array, practice: bool) -> void:
	training = practice
	team_scores = [0, 0]
	_reset_round(start_points)
	var ids := roster.keys()
	ids.sort()
	for id in ids:
		_add_player(id, kits.get(id, DEFAULT_KIT), players.size())
	if training:
		if not players.has(1):
			_add_player(1, kits.get(1, DEFAULT_KIT), 0)
		_add_player(-1, [], 1)
		_add_player(-2, [0, 1, 2, 7, 13], 2)
		_add_player(-3, [0, 2, 4, 8, 12], 3)
	for point in prop_points:
		if point is Dictionary:
			_add_prop(point.at, point.kind)
		else:
			_add_prop(point)

func next_round(points: Array) -> void:
	var fighters := players.values()
	var objects := props.duplicate()
	_reset_round(points if not points.is_empty() else spawns)
	for previous: Fighter in fighters:
		_add_player(previous.id, previous.kit, players.size())
		var player: Fighter = players[previous.id]
		player.kills = previous.kills
		player.deaths = previous.deaths
	for cube: Prop in objects:
		_add_prop(cube.home, cube.kind)

func _reset_round(points: Array) -> void:
	combat.clear()
	for body in players.values() + props:
		remove_child(body)
		body.queue_free()
	players.clear()
	props.clear()
	spawn_slots.clear()
	clones.clear()
	clock = 0.0
	spawns = points.duplicate()
	if spawns.is_empty():
		spawns = [Vector3(0, 0.02, 0), Vector3(0, 0.02, -7), Vector3(7, 0.02, 0), Vector3(-7, 0.02, 0)]

func step(dt: float, inputs: Dictionary) -> void:
	clock += dt
	var commands := {}
	for id in players:
		var player: Fighter = players[id]
		player.update_timers(dt)
		if player.respawn > 0.0:
			if not one_life:
				player.respawn -= dt
				if player.respawn <= 0.0:
					_respawn(player)
			continue
		var input: Dictionary = {}
		if id != -1:
			input = inputs.get(id, {}) if id > 0 else (_bot_inputs(player, dt) if bots_active and clock >= 4.0 else {})
			commands[id] = input
		player.move_tick(dt, input)
		_check_impact(player)
	_update_clones(dt)
	combat.advance_projectiles(dt)
	for id in commands:
		var player: Fighter = players[id]
		if not alive(player):
			continue
		var input: Dictionary = commands[id]
		var spell: int = input.get("cast", -1)
		var arming := spell in [Spells.TUSK, Spells.RASENGAN]
		if arming:
			combat.cast(player, spell, input.get("alt", false))
		if player.tusk > 0 or player.rasengan > 0.0:
			var angles: Vector2 = input.get("punch_angles", Vector2(player.yaw, player.pitch))
			if player.rasengan > 0.0:
				combat.strike_rasengan(player, angles)
			else:
				combat.fire_tusk(player, angles)
		elif player.release_charge >= 0.0 and player.stun <= 0.0:
			combat.punch(player, player.release_charge)
		if spell >= 0 and not arming:
			combat.cast(player, spell, input.get("alt", false))
	combat.tick(dt)
	for cube in props:
		cube.tick(dt)
		_check_prop_impact(cube)
	for id in players:
		var player: Fighter = players[id]
		if player.hp <= 0.0:
			continue
		if player.position.y < FALL_LIMIT:
			var attacker := player.last_attacker if player.attacker_time > 0.0 else 0
			kill(player, attacker, player.impact_spell if attacker != 0 else -1, "Chute hors de l’arène")
			continue
		_record(player, dt)
	combat.record_projectile_positions()

func remove_player(id: int) -> void:
	if not players.has(id):
		return
	var body: Fighter = players[id]
	players.erase(id)
	spawn_slots.erase(id)
	remove_child(body)
	body.queue_free()
	for index in range(clones.size() - 1, -1, -1):
		if clones[index].id == id:
			clones.remove_at(index)
	combat.remove_owner(id)

func snapshot() -> Dictionary:
	var public_players := {}
	var public_props: Array[Dictionary] = []
	var public_clones: Array[Dictionary] = []
	for id in players:
		var p: Fighter = players[id]
		public_players[id] = {
			"pos": p.position, "vel": p.velocity, "yaw": p.yaw, "pitch": p.pitch,
			"hp": p.hp, "kills": p.kills, "deaths": p.deaths, "respawn": p.respawn,
			"crouch": p.crouch, "stun": p.stun, "anchor": p.anchor, "silence": p.silence,
			"reflect": p.reflect, "inv": p.inv, "shield": maxf(p.shield, p.spawn_guard), "charge": p.charge,
			"tusk": p.tusk, "tusk_time": p.tusk_time, "rasengan": p.rasengan,
			"mantle": p.mantle, "vault":p.mantle_vault, "high_ledge":p.high_ledge, "pin": p.pin, "pin_normal": p.pin_normal, "rewind": p.rewind,
			"wall_mode": p.wall_mode, "wall_normal": p.wall_normal,
			"grounded": p.is_on_floor() and not p.suppress_floor,
			"air_jump": p.air_jump_used, "barrage_locked": p.barrage_locked, "astre_locked": p.astre_locked,
			"sliding": p.slide > 0.0, "dashing": p.dash_timer > 1.06 and not p.barrage_locked and not p.astre_locked,
		}
	for cube in props:
		public_props.append({"pos": cube.position, "rot": cube.rotation})
	for clone in clones:
		public_clones.append({"id": clone.id, "pos": clone.pos, "yaw": clone.yaw})
	return {"players": public_players, "props": public_props, "clones": public_clones,
		"walls": shutters.masks.duplicate() if is_instance_valid(shutters) else [0, 0, 0, 0]}

func private_state(id: int) -> Dictionary:
	var player: Fighter = players.get(id)
	if player == null:
		var empty: Array[float] = []
		empty.resize(Spells.CD.size())
		empty.fill(0.0)
		return {"cd": empty, "ult": 0.0, "kunai": 0, "marked": false}
	return {"cd": player.cd.duplicate(), "ult": player.ult,
		"kunai": player.kunai_stock, "marked": combat.kunai_anchors.has(id)}

func emit_effect(kind: String, id: int, target: int, spell: int, a: Vector3, b: Vector3, value: float = 0.0, msg: String = "") -> void:
	fx.emit({"kind": kind, "id": id, "target": target, "spell": spell, "a": a, "b": b, "value": value, "msg": msg})

func alive(body: Fighter) -> bool:
	return is_instance_valid(body) and body.hp > 0.0 and body.respawn <= 0.0

func allies(a: int, b: int) -> bool:
	if a == b or teams.is_empty():
		return false
	var team: int = teams.get(a, 0)
	return team != 0 and team == teams.get(b, 0)

func damage(target: Fighter, amount: float, source: int, spell: int, msg: String = "") -> bool:
	if not alive(target) or target.spawn_guard > 0.0 or amount <= 0.0 or allies(source, target.id):
		return false
	var credit: Fighter = players.get(source)
	var dealt := minf(target.hp, amount)
	target.hp -= dealt
	if credit != null and credit != target:
		target.last_attacker = source
		target.attacker_time = 5.0
		credit.ult = minf(100.0, credit.ult + dealt * (0.25 if target.id == -1 else 1.10))
		target.ult = minf(100.0, target.ult + dealt * 0.66)
	var origin := credit.eye() if alive(credit) else target.center()
	var effect_end := target.center() if credit != target else target.position
	emit_effect("hit", source, target.id, spell, origin, effect_end, dealt, msg)
	if target.hp <= 0.0:
		kill(target, source, spell, msg)
	return true

func kill(target: Fighter, source: int, spell: int, msg: String) -> void:
	if target.respawn > 0.0:
		return
	if allies(source, target.id):
		source = 0
	var credit: Fighter = players.get(source)
	target.hp = 0.0
	target.deaths += 1
	target.respawn = 5.0 if one_life else (1.55 if target.id == -1 else RESPAWN_TIME)
	target.velocity = Vector3.ZERO
	target.collision_layer = 0
	target.collision_mask = 0
	target.charging = false
	target.charge = 0.0
	target.clear_tusk()
	target.rasengan = 0.0
	target.rasengan_impact_protected = false
	target.cancel_traversal()
	target.gravity_pending = false
	target.pin = 0.0
	target.pin_normal = Vector3.ZERO
	target.repel_impulse = Vector3.ZERO
	target.landing_protected = false
	target.barrage_locked = false
	target.astre_locked = false
	combat.drop_kunai(target.id)
	combat.cancel_barrage(target.id)
	combat.cancel_rika(target.id)
	combat.cancel_astre_for(target.id)
	if credit != null and credit != target:
		if target.id != -1:
			credit.kills += 1
			var team: int = teams.get(source, 0)
			if team in [1, 2] and teams.get(target.id, 0) == 3 - team:
				team_scores[team - 1] += 1
		credit.ult = minf(100.0, credit.ult + (6.0 if target.id == -1 else 17.0))
	emit_effect("kill", source, target.id, spell, credit.center() if alive(credit) else target.center(), target.position, 0.0, msg)

func control(target: Fighter, duration: float, own_push := false) -> float:
	# La poussée accorde elle-même 0,58 s de protection. Elle ne doit pas
	# raccourcir son propre plaquage en l'absence de résistance initiale.
	var resisted := target.shield > 0.0 and not own_push
	var adjusted := duration * (0.34 if resisted else 1.0)
	target.shield = maxf(target.shield, adjusted + (0.34 if resisted else 0.85))
	return adjusted

func repel(target: Fighter, direction: Vector3, source: int, spell := 2) -> void:
	var resisted := target.shield > 0.0
	if push(target, direction, source, spell):
		target.repel_impulse = direction
		target.repel_resisted = resisted

func push(target: Fighter, direction: Vector3, source: int, spell: int, hard: bool = true) -> bool:
	if not alive(target) or target.spawn_guard > 0.0 or target.anchor > 0.0 \
		or target.gravity_pending or target.pin > 0.0 or target.astre_locked or allies(source, target.id):
		return false
	if hard:
		target.cancel_traversal()
	var resistance := 0.58 if hard and target.shield > 0.0 else 1.0
	target.velocity = (target.velocity + direction * resistance).limit_length(35.0)
	target.stagger = maxf(target.stagger, 0.27 if hard else 0.09)
	if hard:
		# Une voiture soulevée par la même onde peut heurter la cible en vol.
		# Elle ne crée ni ne prolonge le droit au plaquage.
		var same_wave := target.repel_impulse != Vector3.ZERO and target.impact_spell == spell and target.impact_owner == source
		if not same_wave:
			target.repel_impulse = Vector3.ZERO
			target.impact_owner = source
			target.impact_spell = spell
			target.impact_time = 0.95
			target.rasengan_impact_protected = spell == Spells.RASENGAN
		if direction.length_squared() >= 90.0:
			target.shield = maxf(target.shield, 0.58)
	if source != 0 and source != target.id:
		target.last_attacker = source
		target.attacker_time = 5.0
	return true

func ray(from: Vector3, to: Vector3, mask: int = 1, excludes: Array = [], hit_inside: bool = false) -> Dictionary:
	var excluded_rids: Array[RID] = []
	excluded_rids.assign(excludes)
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, excluded_rids)
	query.hit_from_inside = hit_inside
	return get_world_3d().direct_space_state.intersect_ray(query)

func visible_to(from: Vector3, to: Vector3) -> bool:
	return from.distance_squared_to(to) < 0.0001 or ray(from, to).is_empty()

func can_place(player: Fighter, feet: Vector3, extra_exclude: Array = [], strict: bool = false) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var center_offset := player.height() * 0.5
	if strict:
		query.shape = player.capsule
	else:
		var open_shape := CapsuleShape3D.new()
		open_shape.radius = Fighter.RADIUS - 0.025
		open_shape.height = player.height() - 0.06
		query.shape = open_shape
		center_offset += 0.025
	var world_center := to_global(feet + player.up_direction * center_offset)
	query.transform = Transform3D(Basis.IDENTITY, world_center)
	query.collision_mask = 1 | 2 | 4
	var excluded_rids: Array[RID] = [player.get_rid()]
	excluded_rids.append_array(extra_exclude)
	query.exclude = excluded_rids
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func place(player: Fighter, feet: Vector3, speed: Vector3) -> void:
	player.cancel_traversal()
	player.position = feet
	player.repel_impulse = Vector3.ZERO
	player.velocity = speed
	player.stagger = maxf(player.stagger, 0.16)
	player.coyote = 0.0
	player.jump_buffer = 0.0
	player.hop_window = 0.0
	player.suppress_floor = true
	player.force_update_transform()

func nearest_walkable(player: Fighter, point: Vector3) -> Vector3:
	const OFFSETS := [Vector3.ZERO, Vector3(0, 0.26, 0), Vector3(0.38, 0.15, 0), Vector3(-0.38, 0.15, 0), Vector3(0, 0.15, 0.38), Vector3(0, 0.15, -0.38), Vector3(0, 0.62, 0)]
	for offset: Vector3 in OFFSETS:
		if can_place(player, point + offset):
			return point + offset
	return Vector3.INF

func add_clone(source: Fighter) -> bool:
	if source.history.size() < 5:
		return false
	for index in range(clones.size() - 1, -1, -1):
		if clones[index].id == source.id:
			clones.remove_at(index)
	var samples: Array[Dictionary] = []
	var now := source.history.back().t as float
	for sample in source.history:
		if sample.t >= now - 2.5:
			samples.append(sample)
	var first: Dictionary = samples.front()
	clones.append({"id": source.id, "pos": first.pos, "yaw": first.yaw,
		"index": 0, "age": 0.0, "samples": samples})
	return true

func _add_player(id: int, kit: Array, slot: int) -> void:
	var player := Fighter.new()
	player.id = id
	player.kit = kit.duplicate()
	player.position = spawns[slot % spawns.size()]
	add_child(player)
	players[id] = player
	spawn_slots[id] = slot % spawns.size()
	player.reset_to(spawns[spawn_slots[id]])
	player.spawn_guard = 0.0
	if player.kit.has(Spells.HIRAISHIN) or (training and id == 1):
		player.kunai_stock = 1
		player.cd[Spells.HIRAISHIN] = Spells.CD[Spells.HIRAISHIN]
	if id == -1: player.yaw = PI

func _add_prop(at: Vector3, kind: Prop.Kind = Prop.Kind.CRATE) -> void:
	var cube := Prop.new()
	cube.initialize(at, kind)
	add_child(cube)
	cube.force_update_transform()
	props.append(cube)

func _respawn(player: Fighter) -> void:
	var slot: int = spawn_slots.get(player.id, 0)
	var point: Vector3 = spawns[slot]
	if player.id != -1:
		var greatest_distance := -1.0
		for candidate: Vector3 in spawns:
			if not can_place(player, candidate):
				continue
			var nearest := INF
			for enemy: Fighter in players.values():
				if enemy != player and alive(enemy) and not allies(player.id, enemy.id):
					nearest = minf(nearest, candidate.distance_squared_to(enemy.position))
			if nearest > greatest_distance:
				greatest_distance = nearest
				point = candidate
	player.reset_to(point)
	emit_effect("cast", player.id, player.id, -1, point, point, 0.0, "Réapparition")

func _record(player: Fighter, dt: float) -> void:
	if player.rewind > 0.0:
		return
	player.history_interval -= dt
	if player.history_interval > 0.0:
		return
	player.history_interval += 0.05
	player.history.append({"t": clock, "pos": player.position, "center": player.center(),
		"vel": player.velocity, "yaw": player.yaw, "crouch": player.crouch})
	while not player.history.is_empty() and clock - player.history.front().t > HISTORY_TIME:
		player.history.pop_front()

func _update_clones(dt: float) -> void:
	for index in range(clones.size() - 1, -1, -1):
		var clone := clones[index]
		clone.age += dt
		var samples: Array[Dictionary] = clone.samples
		var target_t: float = samples[0].t + clone.age
		if target_t >= samples.back().t:
			clones.remove_at(index)
			continue
		while samples[clone.index + 1].t < target_t:
			clone.index += 1
		var a: Dictionary = samples[clone.index]
		var b: Dictionary = samples[clone.index + 1]
		var fraction := inverse_lerp(float(a.t), float(b.t), target_t)
		clone.pos = a.pos.lerp(b.pos, fraction)
		clone.yaw = lerp_angle(a.yaw, b.yaw, fraction)

func _check_impact(player: Fighter) -> void:
	if not alive(player):
		return
	if player.pin_normal != Vector3.ZERO:
		# Une cloison destructible peut disparaître avant la fin de la prise.
		var probe := player.pin_normal * 0.10
		if ray(player.wall_contact + probe, player.wall_contact - probe).is_empty():
			player.pin = 0.0
			player.pin_normal = Vector3.ZERO
		return
	var protected_landing := player.landing_protected
	var protected_rasengan := player.rasengan_impact_protected
	if player.is_on_floor() and not player.suppress_floor:
		player.landing_protected = false
		player.rasengan_impact_protected = false
	if player.gravity_pending:
		if player.is_on_floor():
			player.gravity_pending = false
			player.velocity = Vector3.ZERO
			var drop := maxf(0.0, player.gravity_origin.y - player.position.y)
			var amount := 24.0 + (minf(26.0, drop * 3.2) if drop >= 0.08 else 0.0)
			damage(player, amount, player.gravity_source, 5, "Gravité")
			if alive(player):
				player.pin = maxf(player.pin, control(player, 1.0))
			emit_effect("impact", player.gravity_source, player.id, 5,
				player.gravity_origin, player.position, player.pin, "Plaqué au sol")
		return
	var wall_hit := player.wall_impact_normal != Vector3.ZERO and player.repel_impulse != Vector3.ZERO
	if player.impact_speed < 8.25 and not wall_hit:
		return
	if player.impact_time > 0.0:
		if player.impact_speed >= 8.25 and not protected_rasengan and player.impact_spell != Spells.RASENGAN:
			var impact_damage := clampf((player.impact_speed - 7.1) * 2.15, 3.0, 39.0)
			damage(player, impact_damage, player.impact_owner, player.impact_spell, "Impact")
		player.impact_time = 0.0
		player.repel_impulse = Vector3.ZERO
		if wall_hit and alive(player) and player.anchor <= 0.0 and not allies(player.id, player.impact_owner):
			var own_push := not player.repel_resisted and player.shield <= 0.58
			player.pin_to_wall(control(player, 1.0, own_push))
			var point := player.wall_contact + player.pin_normal * 0.04
			emit_effect("impact", player.impact_owner, player.id, player.impact_spell,
				point + player.pin_normal, point, player.pin, "Plaqué au mur")
	else:
		var fall_speed := player.non_floor_impact_speed if protected_landing else player.impact_speed
		if fall_speed > 13.4 and not protected_rasengan:
			var attacker := player.last_attacker if player.attacker_time > 0.0 else 0
			damage(player, minf(42.0, (fall_speed - 13.4) * 2.5), attacker, -1, "Chute")

func _check_prop_impact(cube: Prop) -> void:
	var speed := maxf(cube.last_velocity.length(), cube.linear_velocity.length())
	cube.last_velocity = cube.linear_velocity
	if speed < 6.7 or cube.impact_cd > 0.0:
		return
	for collider in cube.get_colliding_bodies():
		if collider is Fighter:
			var source := cube.last_attacker if cube.attack_time > 0.0 else 0
			var spell := cube.attack_spell if cube.attack_time > 0.0 else -1
			if source == collider.id:
				continue
			var force: Vector3 = collider.center() - cube.position
			var cause: String = ["Impact d’un cube", "Ballon", "Fût", "Impact d’une voiture"][cube.kind]
			var ceiling := 14.0 if cube.kind==Prop.Kind.BALL else 29.0
			if damage(collider, clampf((speed - 5.0) * 2.45, 4.0, ceiling), source, spell, cause):
				push(collider, force.normalized() * minf(12.0, speed * 0.6), source, spell)
				cube.impact_cd = 0.32
				break

func _bot_inputs(bot: Fighter, dt: float) -> Dictionary:
	bot.bot_think -= dt
	bot.bot_punch_cd = maxf(0.0, bot.bot_punch_cd - dt)
	bot.bot_charge = maxf(0.0, bot.bot_charge - dt)
	bot.bot_stuck = bot.bot_stuck + dt if bot.velocity.slide(Vector3.UP).length_squared() < 1.0 else 0.0
	var input := bot.bot_input.duplicate()
	input["cast"] = -1
	input["dash"] = false
	input["jump"] = false
	input["punch"] = bot.bot_charge > 0.0
	if bot.bot_think > 0.0:
		return input
	bot.bot_think = 0.11
	if one_life:
		var toward_safety := safe_center - Vector2(bot.position.x, bot.position.z)
		if toward_safety.length() > maxf(0.1, safe_radius - 2.0):
			bot.bot_charge = 0.0
			bot.bot_input = {"yaw": atan2(-toward_safety.x, -toward_safety.y), "pitch": 0.0,
				"move": Vector2(0, -1), "run": true}
			return bot.bot_input.duplicate()
	var target: Fighter
	var nearest := INF
	for candidate: Fighter in players.values():
		if candidate == bot or candidate.id == -1 or not alive(candidate) or allies(bot.id, candidate.id):
			continue
		var distance := bot.position.distance_squared_to(candidate.position)
		if candidate.id < 0:
			distance *= 1.65
		if distance < nearest:
			nearest = distance
			target = candidate
	if target == null:
		bot.bot_input.clear()
		return {}
	var to_target := target.center() - bot.eye()
	var distance := to_target.length()
	var target_yaw := atan2(-to_target.x, -to_target.z)
	var target_pitch := atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	var visible := visible_to(bot.eye(), target.center())
	var strafe := signf(sin(clock * 1.32 + bot.id)) * (0.8 if visible else 0.55)
	var forward := -1.0 if distance > 4.7 else 0.23 if distance < 1.3 else -0.33
	var edge := maxf(absf(bot.position.x), absf(bot.position.z))
	if edge > 31.0:
		var safe := (-bot.position).rotated(Vector3.UP, -target_yaw).normalized()
		strafe = safe.x
		forward = safe.z
	if bot.bot_stuck > 0.42:
		strafe = signf(cos(clock * 2.1 + bot.id))
		input["jump"] = true
	input["move"] = Vector2(strafe, forward).limit_length()
	input["yaw"] = lerp_angle(bot.yaw, target_yaw, 0.71)
	input["pitch"] = lerpf(bot.pitch, target_pitch, 0.69)
	input["run"] = distance > 6.0
	if clock >= 8.0 and visible and distance < 2.55 and bot.bot_punch_cd <= 0.0:
		bot.bot_charge = 0.31 + 0.27 * absf(sin(clock + bot.id))
		bot.bot_punch_cd = 0.82
		input["punch"] = true
	var aim_ready := absf(angle_difference(bot.yaw, target_yaw)) < 0.20 and absf(target_pitch - bot.pitch) < 0.24
	if visible and aim_ready and clock >= 8.0 and edge < 30.0 and bot.stun <= 0.0 and bot.silence <= 0.0:
		input["cast"] = _bot_spell(bot, distance)
	bot.bot_input = input.duplicate()
	return input

func _bot_spell(bot: Fighter, distance: float) -> int:
	if bot.ult >= 100.0 and distance < 14.0:
		return bot.kit.back()
	if bot.cd[2] <= 0.0 and distance < 6.5:
		return 2
	if bot.cd[4] <= 0.0 and bot.kit.has(4) and bot.hp < 32.0 and not bot.history.is_empty() and clock - bot.history.front().t > 2.7:
		return 4
	if bot.cd[1] <= 0.0 and bot.kit.has(1) and distance < 13.0:
		return 1
	if bot.cd[8] <= 0.0 and bot.kit.has(8) and distance < 12.0:
		return 8
	if bot.cd[0] <= 0.0 and bot.kit.has(0) and distance >= 3.0 and distance < Spells.RANGE[0]:
		return 0
	return -1
