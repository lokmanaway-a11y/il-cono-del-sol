extends SceneTree
# Conversion hors ligne du GLB « Polly - Low Poly Anime Character » de noisychain.
# CC BY-NC-SA 4.0, même licence pour cette adaptation.
# godot --headless --script art/polly_bake.gd -- /chemin/vers/polly.glb
# Les poids interpolés du modèle d'origine assurent le raccord des 12 pivots
# de parkour. Les verres, les yeux et les cheveux restent solidaires du crâne.

func pivot(bind:int)->int:
	# La peau GLTF commence au nœud 15. Les articulations auxiliaires du
	# coude et du genou portent une partie importante des poids de la manche.
	var node=bind+15
	if node>=21 and node<=64:return 1
	if node in [89,109,110]:return 2
	if node in [66,86,87]:return 3
	if node in [124,131,132]:return 4
	if node in [115,122,123]:return 5
	if node>=95 and node<=106:return 12 if (node-95)%3==0 else 14
	if node>=72 and node<=83:return 13 if (node-72)%3==0 else 15
	if node in [92,93,94]:return 16
	if node in [69,70,71]:return 17
	if node>=90 and node<=108:return 6
	if node>=67 and node<=85:return 7
	if node in [125,128,129,130]:return 8
	if node in [116,119,120,121]:return 9
	if node in [126,127]:return 10
	if node in [117,118]:return 11
	return 0

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("Précisez le chemin du GLB après --")
		quit(1)
		return
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	state.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if doc.append_from_file(args[0],state)!=OK:
		quit(1)
		return
	var scene=doc.generate_scene(state)
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=10 or meshes[0].skin.get_bind_count()!=118:
		printerr("Ce fichier ne correspond pas au squelette de Polly.")
		scene.free()
		quit(1)
		return
	var mesh=ArrayMesh.new()
	var materials={}
	for i in meshes.size():
		var part=meshes[i]
		var arrays=part.mesh.surface_get_arrays(0)
		# L'atlas de cet export Sketchfab part du bord inférieur. Le remettre
		# dans le sens des UV Godot évite d'appliquer la bouche au menton.
		if arrays[Mesh.ARRAY_TEX_UV]!=null:
			var uv=arrays[Mesh.ARRAY_TEX_UV]
			for j in uv.size():uv[j].y=1.-uv[j].y
			arrays[Mesh.ARRAY_TEX_UV]=uv
		var joints=arrays[Mesh.ARRAY_BONES]
		for j in joints.size():joints[j]=pivot(joints[j]) if i==0 else 1
		arrays[Mesh.ARRAY_BONES]=joints
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat=part.get_active_material(0)
		if not materials.has(mat):
			var final_mat:Material=mat.duplicate()
			final_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			if mat.albedo_texture:
				var image=mat.albedo_texture.get_image()
				var resolution=1024 if i==0 else 512 if i==1 else 256
				image.resize(resolution,resolution,Image.INTERPOLATE_LANCZOS)
				image.generate_mipmaps()
				var tex=PortableCompressedTexture2D.new()
				tex.keep_compressed_buffer=true
				tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
				final_mat.albedo_texture=tex
				if i in [0,1,5]:
					final_mat=ShaderMaterial.new()
					final_mat.shader=preload("res://art/polly.gdshader")
					final_mat.set_shader_parameter("atlas",tex)
					final_mat.set_shader_parameter("relief",.34 if i==1 else 1.)
			materials[mat]=final_mat
		mesh.surface_set_material(i,materials[mat])
	mesh.resource_name="Polly · noisychain · CC BY-NC-SA 4.0"
	var error=ResourceSaver.save(mesh,"res://art/polly.res",ResourceSaver.FLAG_COMPRESS)
	scene.free()
	print("Polly, ",mesh.get_surface_count()," surfaces · ",error_string(error))
	quit(int(error!=OK))
