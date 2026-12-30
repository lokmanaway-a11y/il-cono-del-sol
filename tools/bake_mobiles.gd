extends SceneTree

func bake(node:MeshInstance3D)->Mesh:
	var mesh=node.mesh
	mesh.surface_set_material(0,node.material_override)
	return mesh

func _initialize():
	var bank=preload("res://world/mobiles.gd").new()
	var arena=preload("res://world/arena.gd").new()
	arena.sculpt_models()
	for prop in arena.models:bank.props.append(bake(prop))
	for node in [arena.city.wind,arena.city.sun,arena.city,arena.camera,arena.traces,arena.fx]:node.free()
	arena.free()
	var rail=preload("res://world/train.gd").new()
	rail.make_viaduct()
	bank.rail.append(bake(rail.get_child(0)))
	rail.consist=Node3D.new()
	rail.add_child(rail.consist)
	rail.make_train()
	for part in rail.consist.get_children():bank.rail.append(bake(part))
	rail.free()
	print(bank.props.size()," accessoires et ",bank.rail.size()," surfaces ferroviaires")
	quit(ResourceSaver.save(bank,"res://world/mobiles.res",ResourceSaver.FLAG_COMPRESS))
