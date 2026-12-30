extends SceneTree

const Rika := preload("res://art/rika_model.gd")

var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var rika := Rika.new()
	root.add_child(rika)
	if "--bake" in OS.get_cmdline_user_args():
		var result := ResourceSaver.save(rika.bake_mesh(), "res://art/rika_model_mesh.res", ResourceSaver.FLAG_COMPRESS)
		print("Génération du maillage de Rika. ", error_string(result))
		quit(int(result != OK))
		return
	var rig := rika.skeleton
	var instance := rika.get_node("Rika") as MeshInstance3D
	_check(rig.get_bone_count() == 56 and instance.skin.get_bind_count() == 56,
		"56 os et autant de liaisons au maillage")
	_check(instance.mesh.get_surface_count() == 1, "un seul lot de rendu pour l’ensemble du modèle")
	var triangles := 0
	var deformed := {}
	for surface in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		triangles += roundi(arrays[Mesh.ARRAY_INDEX].size() / 3.0)
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for index in weights.size():
			if weights[index] > 0.0:
				deformed[ids[index]] = true
	_check(deformed.size() == 55, "chaque os hors de la racine déforme directement des sommets")
	_check(triangles >= 20300 and triangles <= 23000, "budget de triangles voisin des combattants")
	var height := instance.mesh.get_aabb().size.y
	_check(height > 2.75 and height < 3.25, "silhouette haute d’environ trois mètres au repos")
	var left := rig.find_bone("hand_L")
	var right := rig.find_bone("hand_R")
	var tail := rig.find_bone("fork1_L")
	rika.pose(0.10, 0.0, 1, 2.7, 1.0)
	rig.force_update_all_bone_transforms()
	var tail_start := rig.get_bone_global_pose(tail).origin
	rika.pose(0.65, 1.0, -1, 2.7, 0.45)
	rig.force_update_all_bone_transforms()
	_check(rig.get_bone_global_pose(left).origin.distance_to(Vector3(0, 0.45, -2.7)) < 0.002,
		"la paume gauche atteint la cible à 2,7 m devant le pivot")
	_check(rig.get_bone_global_pose(right).origin.z > -1.5, "la main libre reste près du corps")
	_check(tail_start.distance_to(rig.get_bone_global_pose(tail).origin) > 0.02, "la queue ondule avec le temps")
	_check(is_equal_approx(instance.material_override.albedo_color.a, 0.45), "le fondu passe à la matière du modèle")
	rika.pose(0.8, 1.0, 1, 1.7, 0.0)
	rig.force_update_all_bone_transforms()
	_check(rig.get_bone_global_pose(right).origin.distance_to(Vector3(0, 0.45, -1.7)) < 0.002,
		"la main droite atteint la cible à 1,7 m devant le pivot")
	_check(not instance.visible, "un modèle à opacité nulle est masqué")
	print("Rika. %d os, %d triangles, %d surface, %.2f m. %s" % [
		rig.get_bone_count(), triangles, instance.mesh.get_surface_count(), height, "OK" if _failures == 0 else "ÉCHEC"])
	quit(int(_failures > 0))

func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr(label)
