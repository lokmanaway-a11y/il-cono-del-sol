extends SceneTree
# Un rayon court et un balayage de capsule doivent rencontrer les panneaux
# eux-mêmes. On identifie le propriétaire de la forme parmi celles du décor.
const City=preload("res://world/kasumi.gd")
const Fighter=preload("res://sim/fighter.gd")
var errors:=0
func _initialize():go.call_deferred()
func go():
	var city=City.new()
	root.add_child(city)
	var runner=Fighter.new()
	root.add_child(runner)
	runner.position=Vector3(0,0,9)
	await physics_frame
	await physics_frame
	var space=city.get_world_3d().direct_space_state
	var signs=get_nodes_in_group("enseignes")
	if signs.size()!=20:
		printerr("Nombre d’enseignes ",signs.size())
		errors+=1
	for board:CollisionShape3D in signs:
		var s=board.shape.size
		var axis=Vector3.RIGHT if s.x<s.z else Vector3.BACK
		var center=board.global_position
		var half=s.dot(axis)*.5
		var seen=false
		var stopped=false
		for side in [axis,-axis]:
			var face=center+side*half
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(face+side*.12,face-side*.12,1))
			if not hit.is_empty() and hit.collider==city.ground:
				var body=hit.collider
				seen=seen or body.shape_owner_get_owner(body.shape_find_owner(hit.shape))==board
			var start=Transform3D(Basis.IDENTITY,face+side*.87-Vector3.UP*.89)
			var col=KinematicCollision3D.new()
			if runner.test_move(start,-side*1.35,col,.001,false,16):
				for index in col.get_collision_count():
					var body=col.get_collider(index)
					if body==city.ground and body.shape_owner_get_owner(body.shape_find_owner(col.get_collider_shape_index(index)))==board:
						stopped=true
		if not seen or not stopped:
			printerr("Enseigne ",center," tir ",seen," capsule ",stopped)
			errors+=1
	print(signs.size()," panneaux contrôlés, erreurs ",errors)
	quit(1 if errors else 0)
