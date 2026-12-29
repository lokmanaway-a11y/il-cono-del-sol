extends RefCounted

const DEMOLITION := "res://art/effekseer/debris.res"
const SHOCKWAVE := "res://art/effekseer/shockwave.res"


static func scatter(parent: Node3D, position: Vector3, scale_factor: float) -> Node3D:
	return _spawn(parent, DEMOLITION, position, Basis(), scale_factor, Color.WHITE)


static func shockwave(parent: Node3D, position: Vector3, axis: Vector3, scale_factor: float,
		tint: Color = Color.WHITE) -> Node3D:
	var rotation := Basis()
	if axis.length_squared() > 0.0001:
		rotation = Basis(Quaternion(Vector3.FORWARD, axis.normalized()))
	return _spawn(parent, SHOCKWAVE, position, rotation, scale_factor, tint)


static func _spawn(parent: Node3D, path: String, position: Vector3, rotation: Basis,
		scale_factor: float, tint: Color) -> Node3D:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or scale_factor <= 0.0:
		return null
	if DisplayServer.get_name() == "headless" or not ClassDB.class_exists(&"EffekseerEmitter3D"):
		return null
	if not ResourceLoader.exists(path):
		return null

	var effect := ResourceLoader.load(path)
	if not is_instance_valid(effect):
		return null
	var emitter := ClassDB.instantiate(&"EffekseerEmitter3D") as Node3D
	emitter.set(&"autoplay", false)
	emitter.set(&"autofree", true)
	emitter.set(&"effect", effect)
	emitter.set(&"color", tint)
	emitter.top_level = true
	parent.add_child(emitter)
	emitter.global_transform = Transform3D(rotation.scaled(Vector3.ONE * scale_factor), position)
	emitter.call(&"play")
	if not emitter.call(&"is_playing"):
		emitter.queue_free()
		return null
	# Reclaim the emitter if playback is interrupted.
	parent.get_tree().create_timer(2.0).timeout.connect(emitter.queue_free)
	return emitter
