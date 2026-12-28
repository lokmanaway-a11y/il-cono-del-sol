extends CharacterBody3D

const RADIUS := 0.34
const STAND := 1.78
const CROUCH := 1.08
const WALK_SPEED := 6.2
const RUN_SPEED := 9.7
const CROUCH_SPEED := 3.35
const JUMP_SPEED := 7.5
const GRAVITY := 22.0
const STEP_HEIGHT := 0.36
const PUNCH_CHARGE_TIME := 0.65
const PUNCH_MIN_DELAY := 0.15
const PUNCH_MAX_DELAY := 0.32

var id := 0
var kit: Array = []
var pact := 0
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
var ult := 0.0
var cd: Array[float] = []
var windup: Dictionary = {}
var history: Array[Dictionary] = []
var history_interval := 0.0
var last_attacker := 0
var attacker_time := 0.0
var impact_time := 0.0
var impact_spell := -1
var impact_owner := 0
var impact_speed := 0.0
var stagger := 0.0
var slide := 0.0
var dash_timer := 0.0
var jump_buffer := 0.0
var coyote := 0.0
var inverted := false
var suppress_floor := false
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
	cd.resize(15)
	cd.fill(0.0)

func height() -> float:
	return CROUCH if crouch else STAND

func center() -> Vector3:
	return position + up_direction * (height() * 0.5)

func eye() -> Vector3:
	return position + up_direction * (height() - 0.16)

func aim() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)

func move_direction(move: Vector2) -> Vector3:
	return Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, yaw).limit_length()

func update_timers(dt: float) -> void:
	for index in range(15):
		cd[index] = maxf(0.0, cd[index] - dt)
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
	jump_buffer = maxf(0.0, jump_buffer - dt)
	coyote = maxf(0.0, coyote - dt)
	if inverted and inv <= 0.0:
		set_inverted(false)

func set_inverted(enabled: bool) -> void:
	if inverted == enabled:
		return
	position += up_direction * height()
	inverted = enabled
	up_direction = Vector3.DOWN if enabled else Vector3.UP
	shape.position = up_direction * (height() * 0.5)
	suppress_floor = true
	jump_buffer = 0.0
	coyote = 0.0
	force_update_transform()

func reset_to(spawn: Vector3) -> void:
	set_inverted(false)
	_set_crouch(false)
	position = spawn
	force_update_transform()
	velocity = Vector3.ZERO
	hp = 80.0 if pact == 1 else 100.0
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
	attacker_time = 0.0
	last_attacker = 0
	jump_buffer = 0.0
	coyote = 0.0
	charging = false
	punch_delay = 0.0
	charge = 0.0
	release_charge = -1.0
	bot_charge = 0.0
	bot_punch_cd = 0.0
	bot_think = 0.0
	bot_stuck = 0.0
	bot_input.clear()
	windup.clear()
	history.clear()
	history_interval = 0.0
	collision_layer = 2
	platform_floor_layers = 1
	collision_mask = 1 | 2 | 4

func move_tick(dt: float, input: Dictionary) -> void:
	yaw = input.get("yaw", yaw)
	pitch = clampf(input.get("pitch", pitch), -1.54, 1.54)
	impact_speed = 0.0
	release_charge = -1.0
	_track_punch(dt, input)
	var grounded := is_on_floor() and not suppress_floor
	suppress_floor = false
	var up := up_direction
	if grounded:
		coyote = 0.11
	if input.get("jump", false) and stun <= 0.0:
		jump_buffer = 0.13
	var movement: Vector2 = input.get("move", Vector2.ZERO)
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
	var speed := CROUCH_SPEED if crouch else RUN_SPEED if input.get("run", false) else WALK_SPEED
	if pact == 3:
		speed *= 0.85
	if anchor > 0.0:
		speed *= 0.64
		flat = flat.move_toward(Vector3.ZERO, 34.0 * dt)
	if slide > 0.0 and grounded:
		flat = flat.move_toward(Vector3.ZERO, 5.7 * dt)
		if direction.length_squared() > 0.0:
			flat = flat.move_toward(direction * flat.length(), dt * 5.0)
		if flat.length() < 4.2:
			slide = 0.0
	elif grounded:
		var accel := 38.0 if direction.length_squared() > 0.0 else 31.0
		if stagger > 0.0:
			accel *= 0.24
		flat = flat.move_toward(direction * speed, accel * dt)
	elif direction.length_squared() > 0.0:
		flat = _air_control(flat, direction, speed, dt)
	elif stagger <= 0.0:
		flat = flat.move_toward(Vector3.ZERO, 0.35 * dt)
	if grounded and vertical <= 0.0:
		vertical = -0.5
	else:
		vertical -= GRAVITY * dt
	if inverted:
		vertical = maxf(vertical, -13.5)
	if jump_buffer > 0.0 and coyote > 0.0 and anchor <= 0.0 and stun <= 0.0:
		vertical = JUMP_SPEED
		jump_buffer = 0.0
		coyote = 0.0
		grounded = false
	if input.get("dash", false) and dash_timer <= 0.0 and stun <= 0.0 and anchor <= 0.0:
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
	for index in range(get_slide_collision_count()):
		var contact := get_slide_collision(index)
		var collider := contact.get_collider()
		if collider is RigidBody3D and incoming.slide(up).length() > 1.2:
			var push := -contact.get_normal().slide(up)
			collider.apply_central_impulse(push * minf(1.0, incoming.slide(up).length() * 0.105))
		if collider is StaticBody3D:
			impact_speed = maxf(impact_speed, -incoming.dot(contact.get_normal()))

func _air_control(flat: Vector3, direction: Vector3, speed: float, dt: float) -> Vector3:
	var magnitude := direction.length()
	var wish := direction / magnitude
	var acceleration := 13.0 if stagger <= 0.0 else 3.0
	var gain := minf(acceleration * dt * magnitude, speed * magnitude - flat.dot(wish))
	if gain <= 0.0:
		return flat
	return (flat + wish * gain).limit_length(maxf(speed * 1.18, flat.length()))

func _track_punch(dt: float, input: Dictionary) -> void:
	if stun > 0.0:
		charging = false
		charge = 0.0
		return
	if input.get("punch", false) and punch_delay <= 0.0:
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
	if absf(wall.get_normal().dot(up_direction)) > 0.32 or not wall.get_collider() is StaticBody3D:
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
