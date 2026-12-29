extends Node3D

signal shatter(point: Vector3)

const CENTERS := [Vector3(13, 0, -5.95), Vector3(13, 0, -15.95),
	Vector3(13.5, 0, 10), Vector3(18.5, 0, 17)]
const COLS := 6
const ROWS := 4
const CELLS := COLS * ROWS
const CELL := 0.64
const DEPTH := 0.32
const WIDTH := COLS * CELL
const HEIGHT := ROWS * CELL
const ALL := (1 << CELLS) - 1
const CENTER := Vector3(0, HEIGHT * 0.5, 0)
const CELL_SIZE := Vector3(CELL, CELL, DEPTH)
const FONT := preload("res://art/Signs.otf")
const PALETTE := [Color(0, 0, 0, 0), Color("242126"), Color("322b2a"),
	Color("ffd05b"), Color("e9ab3e"), Color("ffc44e"), Color("d49532")]
const PAINT := """
shader_type spatial;

varying vec3 panel;
varying vec3 panel_normal;

void vertex() {
	panel = VERTEX;
	panel_normal = NORMAL;
}

float joint(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

float crack(vec2 p) {
	float d = joint(p, vec2(3.04, 1.87), vec2(2.71, 2.58));
	d = min(d, joint(p, vec2(2.71, 2.58), vec2(2.03, 2.88)));
	d = min(d, joint(p, vec2(2.03, 2.88), vec2(1.77, 3.37)));
	d = min(d, joint(p, vec2(2.71, 2.58), vec2(2.91, 3.11)));
	d = min(d, joint(p, vec2(3.04, 1.87), vec2(3.62, 2.04)));
	d = min(d, joint(p, vec2(3.62, 2.04), vec2(4.22, 2.56)));
	d = min(d, joint(p, vec2(4.22, 2.56), vec2(5.03, 2.47)));
	d = min(d, joint(p, vec2(4.04, 2.40), vec2(4.16, 2.93)));
	d = min(d, joint(p, vec2(3.04, 1.87), vec2(2.53, 1.54)));
	d = min(d, joint(p, vec2(2.53, 1.54), vec2(1.85, 1.73)));
	d = min(d, joint(p, vec2(1.85, 1.73), vec2(1.20, 1.22)));
	d = min(d, joint(p, vec2(1.85, 1.73), vec2(1.66, 2.16)));
	d = min(d, joint(p, vec2(3.04, 1.87), vec2(3.22, 1.21)));
	d = min(d, joint(p, vec2(3.22, 1.21), vec2(3.69, 0.99)));
	d = min(d, joint(p, vec2(3.69, 0.99), vec2(3.58, 0.35)));
	return min(d, joint(p, vec2(3.69, 0.99), vec2(4.29, 0.73)));
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (abs(panel_normal.z) > 0.5) {
		vec2 p = panel.xy;
		float frame = step(min(p.x, 6.0 - p.x), 0.75);
		float bars = step(0.52, fract(p.y * 1.63 + min(p.x, 6.0 - p.x) * 1.2));
		paint = mix(paint, vec3(0.94, 0.57, 0.13), frame * bars * 0.92);
		float stripe = smoothstep(0.0, 0.025, min(p.y - 3.25, 3.90 - p.y));
		paint = mix(paint, vec3(1.0, 0.72, 0.26), stripe * (1.0 - frame));

		float split = crack(p);
		paint = mix(paint, vec3(1.0, 0.79, 0.45), 1.0 - smoothstep(0.06, 0.10, split));
		paint = mix(paint, vec3(0.055, 0.035, 0.03), 1.0 - smoothstep(0.035, 0.054, split));

		vec2 grid = min(fract(p), 1.0 - fract(p));
		paint *= mix(0.57, 1.0, smoothstep(0.015, 0.045, min(grid.x, grid.y)));
	}
	float grain = fract(sin(dot(floor(panel * 68.0), vec3(12.99, 78.23, 31.7))) * 43758.54);
	ALBEDO = paint * mix(0.88, 1.07, grain);
	EMISSION = paint * 0.065;
	ROUGHNESS = 0.92;
}
"""

class WallSection extends StaticBody3D:
	var surface := MeshInstance3D.new()
	var blocks: Array[CollisionShape3D] = []
	var letters: Array[Label3D] = []

var masks: Array[int] = [0, 0, 0, 0]
var _panels: Array[WallSection] = []
var _mesher: Object
var _color_channel := 0
var _material := ShaderMaterial.new()
var _chip_materials: Array[StandardMaterial3D] = []
var _cube := BoxMesh.new()

func _ready() -> void:
	_cube.size = Vector3.ONE
	var shader := Shader.new()
	shader.code = PAINT
	_material.shader = shader
	for color: Color in PALETTE:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_chip_materials.append(material)
	_prepare_mesher()
	var shape := BoxShape3D.new()
	shape.size = CELL_SIZE
	for index in CENTERS.size():
		var panel := WallSection.new()
		panel.collision_mask = 0
		add_child(panel)
		panel.global_position = CENTERS[index]
		_panels.append(panel)
		panel.surface.scale = CELL_SIZE
		panel.surface.position = Vector3(-WIDTH * 0.5, 0, -DEPTH * 0.5)
		panel.add_child(panel.surface)
		for cell in CELLS:
			var block := CollisionShape3D.new()
			block.shape = shape
			block.position = _cell_center(cell)
			panel.blocks.append(block)
			panel.add_child(block)
		for side in [1, -1]:
			for letter in 2:
				var sign := Label3D.new()
				sign.font = FONT
				sign.font_size = 64
				sign.pixel_size = 0.0058
				sign.outline_size = 0
				sign.modulate = Color("33232a")
				sign.text = "注意".substr(letter, 1)
				sign.position = Vector3((letter - 0.5) * CELL * side, 3.56 * CELL, side * (DEPTH * 0.5 + 0.005))
				sign.rotation.y = PI if side < 0 else 0.0
				panel.letters.append(sign)
				panel.add_child(sign)
		_rebuild(index)

func apply_masks(values: Array) -> void:
	if values.size() != CENTERS.size():
		return
	for index in values.size():
		if values[index] is int:
			_apply_mask(index, values[index] & ALL)

func owns(collider: Object) -> bool:
	return collider is WallSection and _panels.has(collider)

func break_at(collider: Object, point: Vector3, direction := Vector3.ZERO) -> bool:
	if not owns(collider):
		return false
	var index := _panels.find(collider)
	var panel := _panels[index]
	var at := panel.to_local(point)
	if direction != Vector3.ZERO:
		# Sur un joint, le rayon de Jolt peut renvoyer la normale du côté d’une brique.
		var into := direction.dot(panel.global_basis.z.normalized()) * signf(at.z)
		if absf(absf(at.z) - DEPTH * 0.5) > 0.015 or into >= -0.34:
			return false
	var column := clampi(floori((at.x + WIDTH * 0.5) / CELL), 0, COLS - 1)
	var row := clampi(floori(at.y / CELL), 0, ROWS - 1)
	var first := clampi(floori(at.x / CELL + COLS * 0.5 - 0.5), 0, COLS - 2)
	var opening := 1 << (row * COLS + column)
	for y in 3:
		opening |= 3 << (y * COLS + first)
	return _apply_mask(index, masks[index] | opening, point)

func break_in_radius(point: Vector3, radius: float) -> void:
	var contacts: Array[Dictionary] = []
	for panel: WallSection in _panels:
		var at := panel.to_local(point)
		var closest := Vector3(clampf(at.x, -WIDTH * 0.5 + 0.04, WIDTH * 0.5 - 0.04),
			clampf(at.y, 0.13, HEIGHT - 0.13), 0)
		for sample in [closest, CENTER]:
			var destination := panel.to_global(sample)
			if point.distance_squared_to(destination) > radius * radius:
				continue
			var query := PhysicsRayQueryParameters3D.create(point, destination, 1)
			query.hit_from_inside = true
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.collider == panel:
				contacts.append(hit)
				break
	for hit in contacts:
		break_at(hit.collider, hit.position)

func _apply_mask(index: int, value: int, point: Vector3 = Vector3.INF) -> bool:
	if value == masks[index]:
		return false
	var removed := value & ~masks[index]
	masks[index] = value
	if not is_node_ready():
		return true
	_rebuild(index)
	if removed == 0:
		return true
	var panel := _panels[index]
	var sum := Vector3.ZERO
	var count := 0
	for cell in CELLS:
		if removed & (1 << cell):
			var at := panel.to_global(_cell_center(cell))
			sum += at
			if count < 8:
				_scatter(at, _palette_index(cell))
			count += 1
	shatter.emit(point if point.is_finite() else sum / count)
	return true

func _rebuild(index: int) -> void:
	var panel := _panels[index]
	var mask := masks[index]
	for cell in CELLS:
		panel.blocks[cell].disabled = (mask & (1 << cell)) != 0
	for letter in 4:
		var column := 2 + letter if letter < 2 else 5 - letter
		panel.letters[letter].visible = (mask & (1 << ((ROWS - 1) * COLS + column))) == 0
	panel.surface.mesh = _build_mesh(mask)

func _prepare_mesher() -> void:
	for type in [&"VoxelBuffer", &"VoxelMesherCubes", &"VoxelColorPalette"]:
		if not ClassDB.class_exists(type) or not ClassDB.can_instantiate(type):
			return
	var palette: Object = ClassDB.instantiate(&"VoxelColorPalette")
	for index in PALETTE.size():
		palette.set_color(index, PALETTE[index])
	_mesher = ClassDB.instantiate(&"VoxelMesherCubes")
	_mesher.set_color_mode(ClassDB.class_get_integer_constant(&"VoxelMesherCubes", &"COLOR_MESHER_PALETTE"))
	_mesher.set_palette(palette)
	_color_channel = ClassDB.class_get_integer_constant(&"VoxelBuffer", &"CHANNEL_COLOR")

func _build_mesh(mask: int) -> ArrayMesh:
	if mask == ALL:
		return null
	if _mesher != null:
		var buffer: Object = ClassDB.instantiate(&"VoxelBuffer")
		# La marge d’un voxel laisse au mailleur un voisin vide sur chaque face.
		buffer.create(COLS + 2, ROWS + 2, 3)
		for cell in CELLS:
			if (mask & (1 << cell)) == 0:
				buffer.set_voxel(_palette_index(cell), cell % COLS + 1, cell / COLS + 1, 1, _color_channel)
		var mesh: ArrayMesh = _mesher.build_mesh(buffer, [_material, _material])
		if mesh != null and mesh.get_surface_count() > 0:
			return mesh
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	geometry.set_material(_material)
	var arrays := _cube.get_mesh_arrays()
	for cell in CELLS:
		if mask & (1 << cell):
			continue
		var at := Vector3(cell % COLS + 0.5, cell / COLS + 0.5, 0.5)
		for vertex in arrays[Mesh.ARRAY_INDEX]:
			geometry.set_color(PALETTE[_palette_index(cell)])
			geometry.set_normal(arrays[Mesh.ARRAY_NORMAL][vertex])
			geometry.add_vertex(at + arrays[Mesh.ARRAY_VERTEX][vertex])
	return geometry.commit()

func _cell_center(cell: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3((cell % COLS + 0.5) * CELL - WIDTH * 0.5, (cell / COLS + 0.5) * CELL, 0)

func _palette_index(cell: int) -> int:
	var column := cell % COLS
	return 1 + cell % 2 if column == 0 or column == COLS - 1 else 3 + (cell * 7 + column * 2) % 4

func _scatter(at: Vector3, color: int) -> void:
	for i in 2:
		var body := RigidBody3D.new()
		body.name = "Fragment"
		body.collision_layer = 0
		body.collision_mask = 1
		body.gravity_scale = 1.35
		var size := Vector3(randf_range(0.10, 0.25), randf_range(0.09, 0.22), randf_range(0.08, 0.22))
		var visual := MeshInstance3D.new()
		visual.mesh = _cube
		visual.scale = size
		visual.material_override = _chip_materials[color]
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(visual)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
		body.global_position = at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.15, 0.15), 0)
		body.linear_velocity = Vector3(randf_range(-3.2, 3.2), randf_range(1.4, 4.1),
			randf_range(1.8, 4.6) * (-1 if i == 0 else 1))
		body.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
		var lifetime := body.create_tween()
		lifetime.tween_interval(randf_range(0.75, 1.05))
		lifetime.tween_callback(body.queue_free)
