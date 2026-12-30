extends SceneTree
# Construire hors ligne sans figer la partie animée, les murs destructibles
# ou l'éclairage. Les formes restent propriétaires des mêmes collisions.
func own(parent:Node,scene:Node):
	for child in parent.get_children():
		child.owner=scene
		own(child,scene)
func _initialize():
	var source=preload("res://world/kasumi.gd").new()
	source.construct()
	var scene=Node3D.new()
	scene.name="Kasumi"
	for child in source.get_children():
		source.remove_child(child)
		scene.add_child(child,true)
	own(scene,scene)
	print(source.ground.get_child_count()," formes, ",scene.get_child_count()," groupes")
	source.sun.free()
	source.wind.free()
	source.free()
	var result=PackedScene.new()
	var status=result.pack(scene)
	if status==OK:status=ResourceSaver.save(result,"res://world/kasumi_static.scn",ResourceSaver.FLAG_COMPRESS)
	scene.free()
	quit(status)
