extends RigidBody3D

const SIZE := 0.75
const BALL_RADIUS := .21
const BARREL_RADIUS := .34
const BARREL_HEIGHT := .93
const CAR_SIZE := Vector3(1.86, 1.36, 4.0)
enum Kind { CRATE, BALL, BARREL, CAR }
var kind := Kind.CRATE

var collider := CollisionShape3D.new()
var home := Vector3.ZERO
var inv := 0.0
var anchor := 0.0
var last_attacker := 0
var attack_time := 0.0
var attack_spell := -1
var last_velocity := Vector3.ZERO
var impact_cd := 0.0

func _init() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * SIZE
	collider.shape = box
	add_child(collider)
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	mass = 1.65
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 6
	linear_damp = 0.16
	angular_damp = 0.37
	var material := PhysicsMaterial.new()
	material.friction = 0.55
	material.bounce = 0.17
	physics_material_override = material

func initialize(start: Vector3, model:Kind = Kind.CRATE) -> void:
	kind = model
	if kind == Kind.BALL:
		var sphere := SphereShape3D.new()
		sphere.radius = BALL_RADIUS
		collider.shape = sphere
		mass = .55
		physics_material_override.bounce = .80
		angular_damp = .16
	elif kind == Kind.BARREL:
		var drum := CylinderShape3D.new()
		drum.radius = BARREL_RADIUS
		drum.height = BARREL_HEIGHT
		collider.shape = drum
		mass = 3.3
		physics_material_override.bounce = .21
	elif kind == Kind.CAR:
		var box := BoxShape3D.new()
		box.size = CAR_SIZE
		collider.shape = box
		mass = 115.0
		center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = Vector3.DOWN * 0.30
		physics_material_override.bounce = 0.09
		angular_damp = 0.64
	home = start
	position = start

func tick(dt: float) -> void:
	if inv > 0.0:
		if linear_velocity.y > 13.0:
			linear_velocity.y = 13.0
		inv = maxf(0.0, inv - dt)
		if inv == 0.0:
			gravity_scale = 1.0
			sleeping = false
	if anchor > 0.0:
		anchor = maxf(0.0, anchor - dt)
		if anchor == 0.0:
			freeze = false
			sleeping = false
	attack_time = maxf(0.0, attack_time - dt)
	impact_cd = maxf(0.0, impact_cd - dt)
	if position.y < -10.0 or position.y > 68.0 or absf(position.x) > 85.0 or absf(position.z) > 85.0:
		reset_at(home)

func reset_at(destination: Vector3) -> void:
	freeze = false
	gravity_scale = 1.0
	inv = 0.0
	anchor = 0.0
	attack_time = 0.0
	impact_cd = 0.0
	place_at(destination, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

func place_at(destination: Vector3, euler: Vector3, speed: Vector3, spin: Vector3) -> void:
	transform = Transform3D(Basis.from_euler(euler), destination)
	linear_velocity = speed
	angular_velocity = spin
	last_velocity = speed
	force_update_transform()
	sleeping = false

func lock(duration: float) -> void:
	anchor = maxf(anchor, duration)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true

func apply_push(velocity_delta: Vector3, source: int, spell: int) -> void:
	if anchor > 0.0:
		return
	sleeping = false
	apply_central_impulse(velocity_delta * mass)
	last_attacker = source
	attack_spell = spell
	attack_time = 4.0

func extent_along(direction: Vector3) -> float:
	var axis := basis.transposed() * direction
	match kind:
		Kind.BALL:
			return BALL_RADIUS
		Kind.BARREL:
			return absf(axis.y) * BARREL_HEIGHT * 0.5 + Vector2(axis.x, axis.z).length() * BARREL_RADIUS
		_:
			return local_box_size(kind).dot(axis.abs()) * 0.5

static func local_box_size(model: int) -> Vector3:
	match model:
		Kind.CAR:
			return CAR_SIZE
		Kind.BALL:
			return Vector3.ONE * BALL_RADIUS * 2.0
		Kind.BARREL:
			return Vector3(BARREL_RADIUS * 2.0, BARREL_HEIGHT, BARREL_RADIUS * 2.0)
		_:
			return Vector3.ONE * SIZE

# Pour les projectiles rapides et la caméra, même volume que la physique.
static func intersect_local(model:int, start:Vector3, end:Vector3, padding:float=0.) -> Variant:
	if model == Kind.CRATE or model == Kind.CAR:
		var size := local_box_size(model)
		return AABB(-size * 0.5, size).grow(padding).intersects_segment(start, end)
	var result:PackedVector3Array
	if model==Kind.BALL:
		result=Geometry3D.segment_intersects_sphere(start,end,Vector3.ZERO,BALL_RADIUS+padding)
	else:
		# Geometry3D travaille selon Z, CylinderShape3D selon Y.
		var turn:=Basis(Vector3.RIGHT,PI*.5)
		result=Geometry3D.segment_intersects_cylinder(turn*start,turn*end,BARREL_HEIGHT+2.*padding,BARREL_RADIUS+padding)
		if not result.is_empty():return turn.transposed()*result[0]
	return result[0] if not result.is_empty() else null
