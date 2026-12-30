extends SceneTree
# Compte les triangles des surfaces visibles au repos, sans kunai ni effet.
const Actor=preload("res://art/actor.gd")

func _initialize():
	run.call_deferred()

func run():
	for skin in [0,1,2,3,5]:
		var avatar=Actor.new()
		root.add_child(avatar)
		avatar.build(skin)
		var total=0
		var bones=0
		var surfaces=0
		var materials={}
		for sk in avatar.find_children("*","Skeleton3D",true,false):
			bones+=sk.get_bone_count()
		for piece in avatar.find_children("*","MeshInstance3D",true,false):
			if not piece.mesh or not piece.is_visible_in_tree():continue
			for i in piece.mesh.get_surface_count():
				var data=piece.mesh.surface_get_arrays(i)
				var indices=data[Mesh.ARRAY_INDEX]
				var count=indices.size() if indices!=null and indices.size()>0 else data[Mesh.ARRAY_VERTEX].size()
				assert(piece.mesh.surface_get_primitive_type(i)==Mesh.PRIMITIVE_TRIANGLES and count%3==0)
				total+=int(count/3.)
				surfaces+=1
				materials[piece.get_active_material(i)]=true
		var pivots=(avatar.limbs+avatar.elbows+avatar.knees+avatar.shoes).size()
		print(["Rei","Sora","Kai","Mika","","Polly"][skin]," · ",total," triangles · ",surfaces ," surfaces · ",materials.size()," matériaux · ",bones," os Skeleton3D · ",pivots," pivots corporels · ",avatar.ribbons.size()," rubans")
		avatar.free()
	quit()
