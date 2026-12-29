extends SceneTree

const Sim := preload("res://sim/sim.gd")
const Shutters := preload("res://world/shutters.gd")
const City := preload("res://world/kasumi.gd")
const STEP := 1.0 / 60.0
const KIT := [0, 2, 5, 12, 13]
const OPENING := (3 << 2) | (3 << 8) | (3 << 14)

var arena := Node3D.new()
var sim := Sim.new()
var shutters := Shutters.new()
var shatters: Array[Vector3] = []
var events: Array[Dictionary] = []
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(arena)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	arena.add_child(shutters)
	arena.add_child(sim)
	sim.shutters = shutters
	shutters.shatter.connect(func(point: Vector3): shatters.append(point))
	sim.fx.connect(func(event: Dictionary): events.append(event))
	await _setup(Vector3(13, 0.03, -3.8))
	_check_geometry()
	await _punch()
	await _repulsion()
	await _ultimate(12)
	await _ultimate(13)
	await _apply_snapshot()
	await _city_passages()
	print("Il Cono del Sol · Maçonnerie : %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _check_geometry() -> void:
	var native := ClassDB.class_exists(&"VoxelMesherCubes") and ClassDB.can_instantiate(&"VoxelMesherCubes")
	for center in Shutters.CENTERS:
		var hit := _cross(center, Vector3(0, 1.3, 0))
		_expect(shutters.owns(hit.get("collider")), "La grille intacte bloque le trajet à %s" % center)
		if hit.is_empty():
			continue
		var mesh: MeshInstance3D = hit.collider.surface
		var bounds := mesh.mesh.get_aabb().size * mesh.scale
		_expect(bounds.is_equal_approx(Vector3(3.84, 2.56, 0.32)), "Dimensions de la maçonnerie à %s" % center)
		if native:
			_expect(mesh.mesh.surface_get_array_len(0) < Shutters.CELLS * 36,
				"Le mailleur Voxel Tools supprime les faces intérieures à %s" % center)
	if "--require-voxel" in OS.get_cmdline_user_args():
		_expect(native, "Voxel Tools doit être chargé pour cette exécution")
	if "--require-fallback" in OS.get_cmdline_user_args():
		_expect(not native, "Le mailleur de secours doit être utilisé pour cette exécution")

func _punch() -> void:
	var center: Vector3 = Shutters.CENTERS[0]
	_aim_at(center + Vector3.UP * 1.35)
	await _frames(1, {"punch": true})
	await _frames(1)
	_expect(shutters.masks[0] == 0 and shatters.is_empty(), "Un direct léger ne perce pas la maçonnerie")
	await _setup(Vector3(13, 0.03, -2.6))
	_aim_at(center + Vector3.UP * 1.35)
	await _charged_punch()
	_expect(shutters.masks[0] == 0, "Un direct chargé ne perce pas au-delà de sa portée")
	await _setup(Vector3(13, 0.03, -3.8))
	_aim_at(center + Vector3.UP * 1.35)
	var barrier := _box(Vector3(13, 1.0, -4.85), Vector3(1.6, 2, 0.08))
	await _charged_punch()
	_expect(shutters.masks[0] == 0, "Un obstacle devant la grille arrête le poing")
	barrier.queue_free()
	await _frames(15)
	await _charged_punch()
	_expect(shutters.masks[0] == OPENING and shatters.size() == 1, "Un seul direct chargé ouvre le passage")
	_expect(shatters.size() == 1 and absf(shatters[0].z - center.z) <= 0.17, "L’effet part du point d’impact")
	_expect(_cross(center, Vector3(0, 1.25, 0)).is_empty()
		and shutters.owns(_cross(center, Vector3(1.25, 1.25, 0)).get("collider"))
		and shutters.owns(_cross(center, Vector3(0, 2.24, 0)).get("collider")),
		"Le passage libère le centre et conserve les montants et le linteau")
	var fragments := shutters.get_children().filter(func(node): return node is RigidBody3D)
	_expect(not fragments.is_empty() and fragments.all(func(body): return body.collision_layer == 0),
		"Les fragments physiques n’interceptent ni joueurs ni tirs")
	await _frames(45, {"move": Vector2(0, -1), "run": true})
	_expect(sim.players[1].position.z < center.z - 1.0 and sim.players[1].is_on_floor(),
		"La capsule debout traverse le passage sous Jolt")

func _repulsion() -> void:
	var center: Vector3 = Shutters.CENTERS[0]
	await _setup(Vector3(13, 0.03, 0), Vector3(13, 0.03, -7.5))
	var target = sim.players[2]
	target.spawn_guard = 0.0
	_aim_at(center + Vector3.UP * 1.4)
	var cover := _box(Vector3(13, 1.0, -4.45), Vector3(1.6, 2, 0.1))
	await _frames(1, {"cast": 2})
	_expect(shutters.masks[0] == 0, "Répulsion ne traverse pas un obstacle devant la grille")
	cover.queue_free()
	await _frames(2)
	sim.players[1].cd[2] = 0.0
	await _frames(1, {"cast": 2})
	_expect(shutters.masks[0] == OPENING and _has_cast(2), "Répulsion ouvre le passage à portée et se recharge")
	_expect(target.hp == 100.0 and target.velocity.length_squared() < 0.01,
		"La même impulsion laisse à couvert le joueur derrière la paroi")

	await _setup(Vector3(13, 0.03, -18.4))
	_aim_at(Shutters.CENTERS[1] + Vector3.UP * 1.37)
	await _frames(1, {"cast": 2})
	_expect(shutters.masks[1] == OPENING and shutters.masks[0] == 0,
		"La seconde façade se brise aussi lorsque le coup vient de l’arrière")

func _ultimate(spell: int) -> void:
	var center: Vector3 = Shutters.CENTERS[2]
	await _setup(Vector3(13.5, 0.03, 5.2))
	_aim_at(center + Vector3.UP * 1.29)
	sim.players[1].ult = 100.0
	await _frames(1, {"cast": spell})
	_expect(shutters.masks[2] == 0, "L’ultime %d respecte la canalisation avant de briser le mur" % spell)
	await _frames(148 if spell == 13 else 56)
	_expect(shutters.masks[2] & OPENING == OPENING and _has_cast(spell),
		"L’ultime %d ouvre la maçonnerie exposée" % spell)

func _apply_snapshot() -> void:
	var center: Vector3 = Shutters.CENTERS[3]
	await _setup(Vector3(18.5, 0.03, 20))
	shutters.apply_masks([0, 0, 0, OPENING | (1 << 29)])
	await _frames(1)
	_expect(shutters.masks[3] == OPENING and _cross(center, Vector3(0, 1.25, 0)).is_empty(),
		"Le masque réseau ne conserve que les 24 bits et ouvre la collision locale")
	var decoded: Array = sim.snapshot().walls
	decoded[3] = 0
	_expect(shutters.masks[3] == OPENING, "L’instantané ne modifie pas les masques de l’hôte par alias")
	shutters.apply_masks([0, 0, 0, OPENING])
	_expect(shatters.size() == 1, "Un état reçu deux fois ne rejoue pas le bris")
	shutters.apply_masks([0, 0, 0, Shutters.ALL])
	await _frames(1)
	_expect(_cross(center, Vector3(1.25, 1.25, 0)).is_empty(), "Un masque plein retire le panneau restant")
	shutters.apply_masks([0, 0, 0, 0])
	await _frames(1)
	_expect(shutters.owns(_cross(center, Vector3(0, 1.25, 0)).get("collider")) and shatters.size() == 2,
		"Le retour à zéro rétablit la collision sans effet de bris")
	await _frames(70)
	_expect(not shutters.get_children().any(func(node): return node is RigidBody3D),
		"Les fragments temporaires sont libérés")

func _city_passages() -> void:
	arena.queue_free()
	await process_frame
	var city := City.new()
	root.add_child(city)
	# Les animations d’arrière-plan ne participent pas aux collisions de ce parcours.
	for decoration in city.get_children():
		decoration.set_process(false)
	sim = Sim.new()
	root.add_child(sim)
	sim.shutters = city.shutters
	for index in Shutters.CENTERS.size():
		var center: Vector3 = Shutters.CENTERS[index]
		# La face arrière de la supérette se teste en entrant depuis la rue.
		var side := -1.0 if index == 1 else 1.0
		sim.start({1: {}}, {1: KIT}, [center + Vector3(0, 0.03, side * 1.9)], [], false)
		await _frames(3)
		_aim_at(center + Vector3.UP * 1.38)
		await _charged_punch()
		_expect(city.shutters.masks[index] == OPENING, "Percée du panneau %d dans Kasumi" % (index + 1))
		await _frames(38, {"move": Vector2(0, -1), "run": true})
		var feet: Vector3 = sim.players[1].position
		_expect((feet.z - center.z) * side < -0.75 and sim.players[1].is_on_floor(),
			"Franchissement du panneau %d dans Kasumi" % (index + 1))
	city.queue_free()
	sim.queue_free()
	await process_frame
	await process_frame

func _setup(from: Vector3, target := Vector3(28, 0.03, 4)) -> void:
	shutters.apply_masks([0, 0, 0, 0])
	sim.start({1: {}, 2: {}}, {1: KIT, 2: KIT}, [from, target], [], false)
	shatters.clear()
	events.clear()
	await _frames(3)

func _aim_at(point: Vector3) -> void:
	var player = sim.players[1]
	var delta: Vector3 = point - player.eye()
	player.yaw = atan2(-delta.x, -delta.z)
	player.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())

func _charged_punch() -> void:
	await _frames(39, {"punch": true})
	await _frames(1)

func _has_cast(spell: int) -> bool:
	return events.any(func(event): return event.kind == "cast" and event.spell == spell)

func _cross(center: Vector3, offset: Vector3) -> Dictionary:
	var at := center + offset
	return sim.ray(at + Vector3.BACK, at + Vector3.FORWARD)

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	arena.add_child(body)
	return body

func _frames(count: int, inputs: Dictionary = {}) -> void:
	for tick in count:
		await physics_frame
		sim.step(STEP, {1: inputs})

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : ", label)
