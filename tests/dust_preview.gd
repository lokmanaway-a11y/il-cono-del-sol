extends SceneTree

const Effects = preload("res://art/effekseer.gd")


func _initialize() -> void:
	call_deferred("_preview")


func _preview() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	if DisplayServer.get_name() == "headless":
		if Effects.scatter(stage, Vector3.ZERO, 1.0) != null:
			quit(1)
			return
		quit()
		return

	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("101b25")
	stage.add_child(environment)
	_box(stage, Vector3(0, -0.19, 0), Vector3(18, 0.36, 12), Color("283540"))
	for x in [-3.5, 0.0, 3.5]:
		_box(stage, Vector3(x, 0.0, 0), Vector3(2.9, 0.08, 2.85), Color("374751"))

	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0.0, 5.2, 10.3)
	camera.look_at(Vector3(0.0, 0.86, 0.0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.3
	camera.make_current()
	await process_frame

	var dust := Effects.scatter(stage, Vector3(-3.5, 0.27, 0), 0.95)
	var punch := Effects.shockwave(stage, Vector3(0.0, 1.23, 0), Vector3(-0.15, 0.14, 1), 0.93,
			Color("ffd1a0"))
	var repulsion := Effects.shockwave(stage, Vector3(3.5, 1.31, 0), Vector3(0.25, 0.20, 1), 1.18,
			Color("94e6ff"))
	if dust == null or punch == null or repulsion == null:
		push_error("Échec du démarrage des effets Effekseer")
		quit(1)
		return

	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		var error := root.get_texture().get_image().save_png(arguments[0])
		if error != OK:
			push_error("Échec de la capture des effets Effekseer")
			quit(1)
			return

	await create_timer(1.55).timeout
	if is_instance_valid(dust) or is_instance_valid(punch) or is_instance_valid(repulsion):
		push_error("Un émetteur Effekseer est resté actif après la fin de l’effet")
		quit(1)
		return
	print("Effekseer : poussière, coup chargé et Répulsion affichés, émetteurs libérés.")
	quit()


func _box(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	instance.material_override = material
	parent.add_child(instance)
	instance.position = position
