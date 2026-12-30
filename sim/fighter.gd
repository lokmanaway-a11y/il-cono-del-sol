extends CharacterBody3D

const Spells = preload("res://sim/spells.gd")
const RADIUS := 0.34
const STAND := 1.78
const CROUCH := 1.08
const WALK_SPEED := 6.2
const RUN_SPEED := 9.7
const CROUCH_SPEED := 3.35
const BACKWARD_STEERING := 0.8
const JUMP_SPEED := 8.45
const AIR_JUMP_SPEED := 7.55
const HOP_WINDOW := 0.11
const HOP_BONUS := 0.75
const HOP_SPEED_LIMIT := 1.14
const GRAVITY := 22.0
const STEP_HEIGHT := 0.36
const MANTLE_HEIGHT := 2.5
const WALL_REACH := 0.62
const WALL_RUN_TIME := 0.96
const WALL_CLIMB_HEIGHT := 3.0
const WALL_CLIMB_SPEED := 4.6
const WALL_JUMP_GRACE := 0.20
const REWIND_DURATION := 0.75
const GRAVITY_SPEED := 21.0
const PUNCH_CHARGE_TIME := 0.65
const PUNCH_MIN_DELAY := 0.15
const PUNCH_MAX_DELAY := 0.32

enum WallMode { NONE, RUN, CLIMB }
enum MantleResult { NO_LEDGE, BLOCKED, STARTED }

var id := 0
var kit: Array = []
var shape := CollisionShape3D.new()
var capsule := CapsuleShape3D.new()
var hp := 100.0
var kills := 0
var deaths := 0
var respawn := 0.0
var yaw := 0.0
var pitch := 0.0
var crouch := false
var stun := 0.0
var anchor := 0.0
var silence := 0.0
var reflect := 0.0
var inv := 0.0
var shield := 0.0
var spawn_guard := 0.0
var charge := 0.0
var charging := false
var punch_delay := 0.0
var release_charge := -1.0
var primary_held := false
var primary_pressed := false
var primary_used_armament := false
var tusk := 0
var tusk_time := 0.0
var tusk_delay := 0.0
var rasengan := 0.0
var rasengan_impact_protected := false
var ult := 0.0
var cd: Array[float] = []
var kunai_stock := 0
var history: Array[Dictionary] = []
var history_interval := 0.0
var last_attacker := 0
var attacker_time := 0.0
var impact_time := 0.0
var impact_spell := -1
var impact_owner := 0
var impact_speed := 0.0
# Seule la projection directe de Répulsion peut accrocher une paroi.
var repel_impulse := Vector3.ZERO
var repel_resisted := false
var wall_impact_normal := Vector3.ZERO
var wall_contact := Vector3.ZERO
var pin_normal := Vector3.ZERO
var non_floor_impact_speed := 0.0
var landing_protected := false
var barrage_locked := false
var astre_locked := false
var stagger := 0.0
var slide := 0.0
var dash_timer := 0.0
var jump_buffer := 0.0
var coyote := 0.0
var air_jump_used := false
var hop_window := 0.0
var inverted := false
var suppress_floor := false
var mantle := 0.0
var mantle_path: PackedVector3Array = []
var mantle_duration := 0.0
var mantle_vault := false
var high_ledge := false
var mantle_exit_velocity := Vector3.ZERO
var wall_mode := WallMode.NONE
var wall_normal := Vector3.ZERO
var wall_used := false
var last_wall_jump := Vector3.ZERO
var wall_run_remaining := 0.0
var wall_run_direction := Vector3.ZERO
var wall_run_speed := 0.0
var wall_run_lift := 0.0
var wall_climb_top := 0.0
var wall_jump_time := 0.0
var wall_jump_normal := Vector3.ZERO
var rewind := 0.0
var rewind_path: Array[Dictionary] = []
var rewind_index := 0
var gravity_pending := false
var gravity_source := 0
var gravity_origin := Vector3.ZERO
var pin := 0.0
var bot_think := 0.0
var bot_input: Dictionary = {}
var bot_charge := 0.0
var bot_punch_cd := 0.0
var bot_stuck := 0.0

func _init() -> void:
	capsule.radius = RADIUS
	capsule.height = STAND
	shape.shape = capsule
	shape.position.y = STAND * 0.5
	add_child(shape)
	collision_layer = 2
	platform_floor_layers = 1
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.21
	floor_stop_on_slope = true
	floor_constant_speed = true
	safe_margin = 0.025
	cd.resize(Spells.CD.size())
	cd.fill(0.0)

func height() -> float:
	return CROUCH if crouch else STAND

func center() -> Vector3:
	return position + up_direction * (height() * 0.5)

func eye() -> Vector3:
	return position + up_direction * (height() - 0.16)

func aim() -> Vector3:
	return aim_direction(Vector2(yaw, pitch))

static func aim_direction(angles: Vector2) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, clampf(angles.y, -1.54, 1.54)).rotated(Vector3.UP, angles.x)

func move_direction(move: Vector2) -> Vector3:
	return Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, yaw).limit_length()

func update_timers(dt: float) -> void:
	for index in cd.size():
		if index != Spells.HIRAISHIN:
			cd[index] = maxf(0.0, cd[index] - dt)
	if cd[Spells.HIRAISHIN] > 0.0:
		cd[Spells.HIRAISHIN] -= dt
		while cd[Spells.HIRAISHIN] <= 0.00001:
			kunai_stock += 1
			if kunai_stock >= Spells.KUNAI_MAX:
				cd[Spells.HIRAISHIN] = 0.0
				break
			cd[Spells.HIRAISHIN] += Spells.CD[Spells.HIRAISHIN]
	stun = maxf(0.0, stun - dt)
	anchor = maxf(0.0, anchor - dt)
	silence = maxf(0.0, silence - dt)
	reflect = maxf(0.0, reflect - dt)
	inv = maxf(0.0, inv - dt)
	shield = maxf(0.0, shield - dt)
	spawn_guard = maxf(0.0, spawn_guard - dt)
	attacker_time = maxf(0.0, attacker_time - dt)
	impact_time = maxf(0.0, impact_time - dt)
	dash_timer = maxf(0.0, dash_timer - dt)
	stagger = maxf(0.0, stagger - dt)
	slide = maxf(0.0, slide - dt)
	punch_delay = maxf(0.0, punch_delay - dt)
	if tusk > 0:
		tusk_time -= dt
		tusk_delay = maxf(0.0, tusk_delay - dt)
		if tusk_time <= 0.00001:
			clear_tusk()
	rasengan = maxf(0.0, rasengan - dt)
	if rasengan < 0.00001:
		rasengan = 0.0
	jump_buffer = maxf(0.0, jump_buffer - dt)
	coyote = maxf(0.0, coyote - dt)
	hop_window = maxf(0.0, hop_window - dt)
	wall_jump_time = maxf(0.0, wall_jump_time - dt)
	pin = maxf(0.0, pin - dt)
	if pin <= 0.0:
		pin_normal = Vector3.ZERO
	if impact_time <= 0.0:
		repel_impulse = Vector3.ZERO
	if inverted and inv <= 0.0:
		set_inverted(false)

func set_inverted(enabled: bool) -> void:
	if inverted == enabled:
		return
	mantle = 0.0
	_leave_wall(false)
	position += up_direction * height()
	inverted = enabled
	up_direction = Vector3.DOWN if enabled else Vector3.UP
	shape.position = up_direction * (height() * 0.5)
	suppress_floor = true
	jump_buffer = 0.0
	coyote = 0.0
	hop_window = 0.0
	force_update_transform()

func cancel_traversal() -> void:
	mantle = 0.0
	_leave_wall(false)
	rewind = 0.0
	rewind_path.clear()

func equip_tusk() -> void:
	rasengan = 0.0
	tusk = Spells.TUSK_MAX
	tusk_time = Spells.TUSK_TIME
	tusk_delay = 0.0
	_cancel_melee_for_armament()

func equip_rasengan() -> void:
	clear_tusk()
	rasengan = Spells.RASENGAN_TIME
	_cancel_melee_for_armament()

func _cancel_melee_for_armament() -> void:
	primary_used_armament = primary_held
	charging = false
	charge = 0.0
	release_charge = -1.0

func clear_tusk() -> void:
	tusk = 0
	tusk_time = 0.0
	tusk_delay = 0.0

func hold_barrage() -> void:
	barrage_locked = true
	cancel_traversal()
	if not gravity_pending and pin <= 0.0:
		velocity = Vector3.ZERO
	slide = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	hop_window = 0.0
	charging = false
	charge = 0.0
	release_charge = -1.0

func hold_astre() -> void:
	astre_locked = true
	cancel_traversal()
	velocity = Vector3.ZERO
	suppress_floor = true
	impact_time = 0.0
	repel_impulse = Vector3.ZERO
	slide = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	hop_window = 0.0
	charging = false
	charge = 0.0
	release_charge = -1.0

func pin_to_wall(duration: float) -> void:
	cancel_traversal()
	pin = duration
	pin_normal = wall_impact_normal.slide(Vector3.UP).normalized()
	velocity = Vector3.ZERO
	slide = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	hop_window = 0.0
	charging = false
	charge = 0.0
	release_charge = -1.0

func start_gravity(source: int) -> void:
	if pin_normal != Vector3.ZERO:
		pin_normal = Vector3.ZERO
		pin = 0.0
	cancel_traversal()
	inv = 0.0
	set_inverted(false)
	gravity_pending = true
	gravity_source = source
	gravity_origin = position
	velocity = Vector3.DOWN * maxf(GRAVITY_SPEED, -velocity.y)
	slide = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	impact_time = 0.0
	impact_spell = 5
	last_attacker = source
	attacker_time = 5.0
	charging = false
	charge = 0.0
	release_charge = -1.0

func start_rewind(path: Array[Dictionary]) -> void:
	cancel_traversal()
	rewind_path = path
	rewind = REWIND_DURATION
	rewind_index = 0
	velocity = Vector3.ZERO
	slide = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	impact_time = 0.0
	charging = false
	charge = 0.0

func reset_to(spawn: Vector3) -> void:
	cancel_traversal()
	wall_used = false
	last_wall_jump = Vector3.ZERO
	air_jump_used = false
	hop_window = 0.0
	gravity_pending = false
	pin = 0.0
	pin_normal = Vector3.ZERO
	repel_impulse = Vector3.ZERO
	wall_impact_normal = Vector3.ZERO
	set_inverted(false)
	_set_crouch(false)
	position = spawn
	suppress_floor = true
	force_update_transform()
	velocity = Vector3.ZERO
	hp = 100.0
	respawn = 0.0
	spawn_guard = 1.0
	shield = 0.0
	stun = 0.0
	anchor = 0.0
	silence = 0.0
	reflect = 0.0
	inv = 0.0
	slide = 0.0
	stagger = 0.0
	dash_timer = 0.0
	impact_time = 0.0
	impact_speed = 0.0
	non_floor_impact_speed = 0.0
	landing_protected = false
	barrage_locked = false
	astre_locked = false
	attacker_time = 0.0
	last_attacker = 0
	jump_buffer = 0.0
	coyote = 0.0
	charging = false
	punch_delay = 0.0
	charge = 0.0
	release_charge = -1.0
	primary_held = false
	primary_pressed = false
	primary_used_armament = false
	clear_tusk()
	rasengan = 0.0
	rasengan_impact_protected = false
	bot_charge = 0.0
	bot_punch_cd = 0.0
	bot_think = 0.0
	bot_stuck = 0.0
	bot_input.clear()
	history.clear()
	history_interval = 0.0
	collision_layer = 2
	platform_floor_layers = 1
	collision_mask = 1 | 2 | 4

func move_tick(dt: float, input: Dictionary) -> void:
	yaw = input.get("yaw", yaw)
	pitch = clampf(input.get("pitch", pitch), -1.54, 1.54)
	impact_speed = 0.0
	non_floor_impact_speed = 0.0
	wall_impact_normal = Vector3.ZERO
	release_charge = -1.0
	var holding_primary: bool = input.get("punch", false)
	primary_pressed = holding_primary and not primary_held
	primary_held = holding_primary
	primary_used_armament = primary_held and (tusk > 0 or rasengan > 0.0 or primary_used_armament)
	if astre_locked:
		velocity = Vector3.ZERO
		return
	if gravity_pending or pin > 0.0:
		_leave_wall(false)
		charging = false
		charge = 0.0
		suppress_floor = false
		if pin_normal != Vector3.ZERO:
			velocity = Vector3.ZERO
			return
		if gravity_pending:
			velocity = Vector3.DOWN * minf(36.0, maxf(GRAVITY_SPEED, -velocity.y) + GRAVITY * dt)
		else:
			velocity = Vector3.DOWN * maxf(0.5, -velocity.y + GRAVITY * dt)
		move_and_slide()
		return
	if barrage_locked:
		velocity = Vector3.ZERO
		return
	if rewind > 0.0:
		_move_rewind(dt)
		return
	if mantle > 0.0:
		_move_mantle(dt)
		return
	_track_punch(dt)
	var grounded := is_on_floor() and not suppress_floor
	suppress_floor = false
	var up := up_direction
	var jumping: bool = input.get("jump", false)
	var holding_wall: bool = input.get("climb", false) or jumping
	var wants_dash: bool = input.get("dash", false) and dash_timer <= 0.0 and stun <= 0.0 and anchor <= 0.0
	if grounded:
		coyote = 0.11
		wall_jump_time = 0.0
		air_jump_used = false
		last_wall_jump = Vector3.ZERO
		if not holding_wall or jumping:
			wall_used = false
	if jumping and stun <= 0.0:
		jump_buffer = 0.13
	var movement: Vector2 = input.get("move", Vector2.ZERO)
	movement = movement.limit_length()
	var direction := move_direction(movement)
	var vertical := velocity.dot(up)
	var flat := velocity.slide(up)
	var holding_crouch: bool = input.get("crouch", false)
	if holding_crouch and not crouch and grounded and flat.length() >= 7.15 and stun <= 0.0 and anchor <= 0.0:
		slide = 0.66
		flat *= 1.21
	if stun > 0.0:
		direction = Vector3.ZERO
	if holding_crouch or slide > 0.0:
		_set_crouch(true)
	elif crouch and _can_stand():
		_set_crouch(false)
	var can_traverse := not crouch and not inverted and stun <= 0.0 and anchor <= 0.0 \
		and stagger <= 0.0 and not wants_dash
	if not can_traverse:
		_leave_wall(false)
	elif jumping and wall_jump_time > 0.0:
		_jump_from_wall(flat, wall_jump_normal)
		return
	elif jumping and coyote <= 0.0:
		var wish := direction if direction.length_squared() > 0.04 else flat
		if wish.length_squared() <= 0.04:
			wish = aim().slide(up)
		var normal := _find_wall(wish.normalized(), true)
		if normal != Vector3.ZERO:
			_jump_from_wall(flat, normal)
			return
	elif wall_mode != WallMode.NONE:
		if holding_wall and _move_wall(dt, direction):
			return
		_leave_wall()
	elif holding_wall and (not wall_used or last_wall_jump != Vector3.ZERO) and direction.length_squared() > 0.04:
		if _try_enter_wall(dt, direction, grounded, movement.y < -0.15 and absf(movement.x) < 0.35):
			return
	var drive := direction
	if movement.y > 0.0 and stun <= 0.0:
		drive = move_direction(Vector2(movement.x, movement.y * BACKWARD_STEERING))
	var speed := CROUCH_SPEED if crouch else RUN_SPEED if input.get("run", false) else WALK_SPEED
	if anchor > 0.0:
		speed *= 0.64
		flat = flat.move_toward(Vector3.ZERO, 34.0 * dt)
	var can_jump := anchor <= 0.0 and stun <= 0.0
	var ground_jump := jump_buffer > 0.0 and coyote > 0.0 and can_jump
	var hop := ground_jump and grounded and hop_window > 0.0 and slide <= 0.0 \
		and not crouch and not inverted and stagger <= 0.0 and flat.dot(direction) >= speed * 0.8
	if slide > 0.0 and grounded:
		flat = flat.move_toward(Vector3.ZERO, 5.7 * dt)
		if direction.length_squared() > 0.0:
			flat = flat.move_toward(direction * flat.length(), dt * 5.0)
		if flat.length() < 4.2:
			slide = 0.0
	elif hop:
		var limit := speed * HOP_SPEED_LIMIT
		flat = flat.move_toward(direction * flat.length(), dt * 12.0).limit_length(limit)
		flat = (flat + direction * HOP_BONUS).limit_length(limit)
	elif grounded:
		var accel := 38.0 if direction.length_squared() > 0.0 else 31.0
		if stagger > 0.0:
			accel *= 0.24
		flat = flat.move_toward(drive * speed, accel * dt)
	elif direction.length_squared() > 0.0:
		flat = _air_control(flat, drive, speed, dt)
	elif stagger <= 0.0:
		flat = flat.move_toward(Vector3.ZERO, 0.35 * dt)
	if grounded and vertical <= 0.0:
		vertical = -0.5
	else:
		vertical -= GRAVITY * dt
	if inverted:
		vertical = maxf(vertical, -13.5)
	if ground_jump:
		vertical = JUMP_SPEED
		jump_buffer = 0.0
		coyote = 0.0
		hop_window = 0.0
		grounded = false
	elif jump_buffer > 0.0 and can_jump and not air_jump_used and not inverted \
		and not _landing_within_jump_buffer(vertical):
		vertical = maxf(vertical, AIR_JUMP_SPEED)
		jump_buffer = 0.0
		air_jump_used = true
		flat = flat.move_toward(drive * speed, 1.15) if direction.length_squared() > 0.04 else flat
	if wants_dash:
		repel_impulse = Vector3.ZERO
		var dash_direction := direction.normalized() if direction.length_squared() > 0.01 else aim().slide(up).normalized()
		flat = dash_direction * maxf(16.5, flat.length())
		vertical = maxf(vertical, 0.55)
		dash_timer = 1.20
		stagger = maxf(stagger, 0.25)
	velocity = (flat + up * vertical).limit_length(36.0)
	var incoming := velocity
	if grounded and vertical <= 0.0 and flat.length_squared() > 3.0 and stagger <= 0.0:
		_try_step(flat * dt)
	move_and_slide()
	if is_on_floor() and not grounded:
		hop_window = HOP_WINDOW
		air_jump_used = false
	# Un effleurement, une pente ou un plafond ne plaquent pas le joueur.
	var best_wall_speed := 3.5
	for index in range(get_slide_collision_count()):
		var contact := get_slide_collision(index)
		var collider := contact.get_collider()
		if collider is RigidBody3D and incoming.slide(up).length() > 1.2:
			var push := -contact.get_normal().slide(up)
			collider.apply_central_impulse(push * minf(1.0, incoming.slide(up).length() * 0.105))
		if collider is StaticBody3D:
			var normal := contact.get_normal()
			var speed_into_contact := -incoming.dot(normal)
			impact_speed = maxf(impact_speed, speed_into_contact)
			if speed_into_contact > best_wall_speed and absf(normal.y) < 0.25 \
				and -repel_impulse.dot(normal) > 3.5 and impact_time > 0.0 and not collider.is_in_group("limites"):
				best_wall_speed = speed_into_contact
				wall_impact_normal = normal
				wall_contact = contact.get_position()
			if normal.dot(up) < cos(floor_max_angle):
				non_floor_impact_speed = maxf(non_floor_impact_speed, speed_into_contact)

func _try_enter_wall(dt: float, direction: Vector3, grounded: bool, forward: bool) -> bool:
	var wish := direction.normalized()
	# Le franchissement existant garde la priorité pour les rebords bas.
	var mantle_result := _start_mantle(wish, velocity) if forward and not wall_used else MantleResult.NO_LEDGE
	if mantle_result == MantleResult.STARTED:
		return true
	var normal := _find_wall(wish)
	if normal == Vector3.ZERO:
		return false
	var mode := WallMode.CLIMB if forward and wish.dot(-normal) >= 0.93 else WallMode.RUN
	if mode == WallMode.CLIMB:
		if mantle_result == MantleResult.NO_LEDGE:
			mantle_result = _start_mantle(-normal, velocity)
		if mantle_result != MantleResult.NO_LEDGE:
			return mantle_result == MantleResult.STARTED
	else:
		var tangent := direction.slide(normal).normalized()
		if grounded or tangent.dot(direction) < 0.35:
			return false
		wall_run_direction = tangent
		wall_run_speed = clampf(velocity.dot(tangent), 6.7, RUN_SPEED * HOP_SPEED_LIMIT)
		wall_run_lift = clampf(velocity.y - 0.92, 0.0, 3.2)
	_enter_wall(mode, normal)
	if _move_wall(dt, direction):
		return true
	_leave_wall()
	return false

func _find_wall(wish: Vector3, for_jump: bool = false) -> Vector3:
	var side := wish.cross(Vector3.UP)
	var normal := Vector3.ZERO
	var nearest := WALL_REACH + 0.12
	var probes := [wish, side, -side, (wish + side).normalized(), (wish - side).normalized()]
	if for_jump:
		probes.append_array([-wish, (-wish + side).normalized(), (-wish - side).normalized()])
	for probe in probes:
		var wall := _probe_wall(probe)
		if wall.is_empty():
			continue
		var candidate: Vector3 = wall.normal
		if last_wall_jump.dot(candidate) >= 0.25:
			continue
		var score := float(wall.distance) + candidate.dot(wish) * 0.12
		if (for_jump or candidate.dot(wish) <= 0.34) and score < nearest:
			normal = candidate
			nearest = score
	return normal

func _probe_wall(direction: Vector3) -> Dictionary:
	var from := global_position + Vector3.UP * 0.87
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * WALL_REACH, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	if wall.is_empty() or wall.collider.is_in_group("limites") or not wall.collider is StaticBody3D or absf(wall.normal.y) > 0.22:
		return {}
	var normal: Vector3 = wall.normal
	# Valider la largeur de la façade. Un poteau ne suffit pas.
	var lateral := normal.cross(Vector3.UP).normalized() * .28
	for offset in [lateral,-lateral]:
		query.from=from+offset
		query.to=query.from-normal*WALL_REACH
		var contact=get_world_3d().direct_space_state.intersect_ray(query)
		if contact.is_empty() or contact.collider!=wall.collider or normal.dot(contact.normal)<.94:
			return {}
	return {"normal": normal.slide(Vector3.UP).normalized(), "distance": from.distance_to(wall.position)}

func _enter_wall(mode: WallMode, normal: Vector3) -> void:
	repel_impulse = Vector3.ZERO
	wall_mode = mode
	wall_normal = normal
	wall_used = true
	wall_run_remaining = WALL_RUN_TIME
	wall_climb_top = global_position.y + WALL_CLIMB_HEIGHT
	slide = 0.0
	coyote = 0.0
	jump_buffer = 0.0

func _leave_wall(keep_jump: bool = true) -> void:
	wall_mode = WallMode.NONE
	wall_normal = Vector3.ZERO
	if not keep_jump:
		wall_jump_time = 0.0
		wall_jump_normal = Vector3.ZERO

func _move_wall(dt: float, direction: Vector3) -> bool:
	var climbing := wall_mode == WallMode.CLIMB
	var into := -wall_normal.dot(direction)
	if (climbing and into < 0.54) or (not climbing and
			(wall_run_direction.dot(direction) < 0.35 or into < -0.34)):
		return false
	# Attraper le rebord tant que les pieds restent sous la hauteur maximale.
	if climbing:
		var result := _start_mantle(-wall_normal, Vector3.ZERO)
		if result == MantleResult.STARTED:
			_leave_wall(false)
			return true
	if climbing and global_position.y >= wall_climb_top - 0.002:
		velocity.y = minf(0.0, velocity.y)
		return false
	if not climbing and wall_run_remaining <= 0.0:
		return false
	var wall := _probe_wall(-wall_normal)
	if wall.is_empty() or wall_normal.dot(wall.normal) < 0.84:
		return false
	wall_normal = wall.normal
	wall_jump_normal = wall_normal
	wall_jump_time = WALL_JUMP_GRACE
	var inward := -wall_normal * 5.2
	if climbing:
		var upward := minf(WALL_CLIMB_SPEED, (wall_climb_top - global_position.y) / dt)
		var lateral := velocity.slide(Vector3.UP).slide(wall_normal).move_toward(Vector3.ZERO, 22.0 * dt)
		velocity = inward + Vector3.UP * upward + lateral
	else:
		var remaining := wall_run_remaining / WALL_RUN_TIME
		var upward := lerpf(-1.10, 0.92, remaining) + wall_run_lift * pow(remaining, 5)
		var tangent := wall_run_direction.slide(wall_normal).normalized()
		velocity = inward + Vector3.UP * upward + tangent * wall_run_speed
		wall_run_remaining = maxf(0.0, wall_run_remaining - dt)
	move_and_slide()
	if is_on_ceiling() or is_on_floor():
		_leave_wall(false)
	elif not climbing and velocity.dot(wall_run_direction) < wall_run_speed * 0.45:
		_leave_wall()
	return true

func _jump_from_wall(flat: Vector3, normal: Vector3) -> void:
	repel_impulse = Vector3.ZERO
	_leave_wall(false)
	wall_used = true
	last_wall_jump = normal
	jump_buffer = 0.0
	coyote = 0.0
	hop_window = 0.0
	velocity = flat.slide(normal).limit_length(8.5) + normal * 8.7 + Vector3.UP * maxf(8.75, velocity.y)
	move_and_slide()

func _landing_within_jump_buffer(vertical: float) -> bool:
	if vertical >= 0.0:
		return false
	var contact := KinematicCollision3D.new()
	var travel := up_direction * (vertical * jump_buffer - 0.08)
	return test_move(global_transform, travel, contact, safe_margin) \
		and contact.get_normal().dot(up_direction) >= cos(floor_max_angle)

func _start_mantle(direction: Vector3, flat: Vector3) -> MantleResult:
	var start := global_transform
	var wall := KinematicCollision3D.new()
	if not test_move(start, direction * 0.29, wall, safe_margin):
		return MantleResult.NO_LEDGE
	if wall.get_collider().is_in_group("limites") or not wall.get_collider() is StaticBody3D or absf(wall.get_normal().y) > 0.28 \
		or direction.dot(-wall.get_normal()) < 0.90:
		return MantleResult.NO_LEDGE
	var beyond_wall := maxf(0.0, (wall.get_position() - start.origin).dot(direction)) + RADIUS + 0.17
	var across := direction * beyond_wall
	var ledge_top := start.origin + across + Vector3.UP * (MANTLE_HEIGHT + 0.04)
	var query := PhysicsRayQueryParameters3D.create(ledge_top,
		start.origin + across + Vector3.UP * STEP_HEIGHT, 1)
	var ledge := get_world_3d().direct_space_state.intersect_ray(query)
	if ledge.is_empty() or ledge.normal.y < 0.72:
		return MantleResult.NO_LEDGE
	var rise := Vector3.UP * (float(ledge.position.y) - start.origin.y + 0.09)
	if test_move(start, rise, null, safe_margin):
		return MantleResult.BLOCKED
	var lifted := start.translated(rise)
	if test_move(lifted, across, null, safe_margin):
		return MantleResult.BLOCKED
	var landing := KinematicCollision3D.new()
	if not test_move(lifted.translated(across), Vector3.DOWN * 0.16, landing, safe_margin) \
		or landing.get_normal().y < 0.72:
		return MantleResult.BLOCKED
	mantle_path = [start.origin, lifted.origin, lifted.origin + across,
		lifted.origin + across + landing.get_travel()]
	high_ledge = rise.y > 1.48
	mantle_vault = not high_ledge and flat.dot(direction) > 4.5
	mantle_duration = 0.29 + rise.y * 0.07
	mantle_exit_velocity = direction * clampf(flat.dot(direction) * 0.65, 2.2, 6.0)
	mantle = 0.001
	velocity = Vector3.ZERO
	slide = 0.0
	coyote = 0.0
	jump_buffer = 0.0
	return MantleResult.STARTED

func _move_mantle(dt: float) -> void:
	const STAGES := [0.0, 0.62, 0.90, 1.0]
	var next := minf(1.0, mantle + dt / mantle_duration)
	for index in range(3):
		if mantle >= STAGES[index + 1] or next <= STAGES[index]:
			continue
		var phase := smoothstep(STAGES[index], STAGES[index + 1], next)
		var goal := mantle_path[index].lerp(mantle_path[index + 1], phase)
		var contact := move_and_collide(goal - global_position, false, safe_margin)
		if contact != null and contact.get_remainder().length() > 0.035:
			mantle = 0.0
			suppress_floor = true
			return
	mantle = next
	if next >= 1.0:
		mantle = 0.0
		velocity = mantle_exit_velocity
		suppress_floor = true
		landing_protected = false

func _move_rewind(dt: float) -> void:
	var remaining := maxf(0.0, rewind - dt)
	var target_time := lerpf(rewind_path.back().t, rewind_path.front().t, remaining / REWIND_DURATION)
	while rewind_index + 1 < rewind_path.size() and rewind_path[rewind_index + 1].t >= target_time:
		rewind_index += 1
		var sample := rewind_path[rewind_index]
		if not _rewind_to(sample.center, sample.crouch):
			cancel_traversal()
			return
	if rewind_index + 1 < rewind_path.size():
		var a := rewind_path[rewind_index]
		var b := rewind_path[rewind_index + 1]
		var between: Vector3 = a.center.lerp(b.center, inverse_lerp(a.t, b.t, target_time))
		if not _rewind_to(between, a.crouch or b.crouch):
			cancel_traversal()
			return
	rewind = remaining
	if rewind <= 0.0:
		velocity = rewind_path.back().vel
		rewind_path.clear()

func _rewind_to(body_center: Vector3, low: bool) -> bool:
	suppress_floor = true
	if low or (crouch and _can_stand()):
		_set_crouch(low)
	var travel := body_center - center()
	if travel.length_squared() < 0.000001:
		return true
	var contact := move_and_collide(travel, false, safe_margin)
	if contact == null or contact.get_remainder().length() <= 0.035:
		return true
	# The sampled path can approach the floor diagonally between frames.
	if contact.get_normal().dot(up_direction) > 0.72:
		var slide_travel := contact.get_remainder().slide(contact.get_normal())
		contact = move_and_collide(slide_travel, false, safe_margin)
		return contact == null or contact.get_remainder().length() <= 0.035
	return false

func _air_control(flat: Vector3, direction: Vector3, speed: float, dt: float) -> Vector3:
	var magnitude := direction.length()
	var wish := direction / magnitude
	var acceleration := 13.0 if stagger <= 0.0 else 3.0
	var gain := minf(acceleration * dt * magnitude, speed * magnitude - flat.dot(wish))
	if gain <= 0.0:
		return flat
	return (flat + wish * gain).limit_length(maxf(speed * 1.18, flat.length()))

func _track_punch(dt: float) -> void:
	if stun > 0.0 or tusk > 0 or rasengan > 0.0 or primary_used_armament:
		charging = false
		charge = 0.0
		return
	if primary_held and punch_delay <= 0.0:
		charging = true
		charge = minf(1.0, charge + dt / PUNCH_CHARGE_TIME)
	elif charging:
		release_charge = charge
		punch_delay = lerpf(PUNCH_MIN_DELAY, PUNCH_MAX_DELAY, charge)
		charge = 0.0
		charging = false

func _set_crouch(value: bool) -> void:
	if crouch == value:
		return
	crouch = value
	capsule.height = height()
	shape.position = up_direction * (height() * 0.5)

func _can_stand() -> bool:
	var standing := CapsuleShape3D.new()
	standing.radius = RADIUS - 0.03
	standing.height = STAND - 0.08
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing
	query.transform = Transform3D(Basis.IDENTITY, global_position + up_direction * (STAND * 0.5 + 0.025))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _try_step(travel: Vector3) -> void:
	var start := global_transform
	var probe := travel.normalized() * maxf(0.14, travel.length())
	var wall := KinematicCollision3D.new()
	if not test_move(start, probe, wall, safe_margin):
		return
	# Jolt renvoie aussi la normale oblique du bord supérieur de la marche.
	if absf(wall.get_normal().dot(up_direction)) > 0.55 or not wall.get_collider() is StaticBody3D:
		return
	var rise := up_direction * STEP_HEIGHT
	if test_move(start, rise, null, safe_margin):
		return
	var raised := start.translated(rise)
	if test_move(raised, probe, null, safe_margin):
		return
	var landing := KinematicCollision3D.new()
	if not test_move(raised.translated(probe), -rise * 1.22, landing, safe_margin):
		return
	if landing.get_normal().dot(up_direction) < 0.65:
		return
	global_position += rise + probe + landing.get_travel()
	force_update_transform()
	apply_floor_snap()
