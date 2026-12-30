extends SceneTree
# godot --headless --script tools/bake_fx.gd
func _initialize():
	var bank=load("res://art/reserve.gd").new()
	const PATH="res://art/reserve.res"
	if !FileAccess.file_exists(PATH) or FileAccess.get_file_as_bytes(PATH).size()<1000:
		var blank=load("res://art/reserve.gd").new()
		blank.meshes.resize(8)
		blank.voices.resize(21)
		ResourceSaver.save(blank,PATH)
	var guardian=load("res://art/palms.gd").new()
	guardian.sculpt()
	for part in guardian.get_children():
		bank.meshes.append(part.mesh)
	var cloud=load("res://art/geometry.gd").new()
	cloud.cushion(Vector3.ZERO,Vector3(1.7,.45,1.12),Vector3(.74,.21,.53),"e1b481")
	var dust=cloud.finish(guardian)
	dust.mesh.surface_set_material(0,dust.material_override)
	bank.meshes.append(dust.mesh)
	guardian.free()
	var fx=load("res://art/fx.gd").new()
	fx.rng.seed=12135
	for i in 20:bank.voices.append(fx.synthesize(i))
	fx.free()
	bank.voices.append(load("res://world/train.gd").rail_sound())
	print("Effets · ",bank.meshes.size()," maillages · ",bank.voices.size()," sons")
	quit(ResourceSaver.save(bank,PATH,ResourceSaver.FLAG_COMPRESS))
