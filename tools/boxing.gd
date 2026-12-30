extends "res://tools/import_parkour.gd"
# Même conversion que le parkour. Argument unique après -- : ual1.glb (CC0).
func bake():
	var file=OS.get_cmdline_user_args()[0]
	if FileAccess.get_sha256(file)!=HASHES[0]:
		quit(1)
		return
	var data=FileAccess.get_file_as_bytes(file)
	var library=AnimationLibrary.new()
	for id in ["Punch_Jab","Punch_Cross","Hit_Chest","Hit_Shoulder_L","Hit_Shoulder_R","Hit_Head","Hit_Stomach"]:
		library.add_animation(id,cook(data,id))
	quit(ResourceSaver.save(library,"res://art/boxing.res",ResourceSaver.FLAG_COMPRESS))
