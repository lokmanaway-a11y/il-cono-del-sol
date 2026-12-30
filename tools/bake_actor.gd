extends SceneTree
# Conserve les maillages et les poses locales du mannequin et des deux poings.
func _initialize():
	var bank=load("res://art/accessoires.gd").new()
	var actor=load("res://art/actor.gd").new()
	actor.skin=4
	actor.sculpt_dummy()
	for part in actor.limbs+actor.elbows+actor.knees+actor.shoes:
		part.mesh.surface_set_material(0,part.material_override)
		bank.meshes.append(part.mesh)
		bank.rest.append(part.transform)
	for skin in 6:
		for side in [-1,1]:
			bank.meshes.append(actor.sculpt_hand(actor,side,skin).mesh)
	actor.free()
	print(bank.meshes.size()," accessoires")
	quit(ResourceSaver.save(bank,"res://art/accessoires.res",ResourceSaver.FLAG_COMPRESS))
