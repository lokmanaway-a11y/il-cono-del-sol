extends RefCounted

const FACADES=preload("res://world/kasumi.gdshader")
const GRAIN=preload("res://world/matiere.res")
const OCCLUSION=preload("res://world/ombre.res")
static var materials:Dictionary={}

static func surface(kind:int)->ShaderMaterial:
	if not materials.has(kind):
		var mat=ShaderMaterial.new()
		mat.shader=FACADES
		mat.set_shader_parameter("finish_map",GRAIN)
		mat.set_shader_parameter("contact",OCCLUSION)
		mat.set_shader_parameter("surface_kind",kind)
		materials[kind]=mat
	return materials[kind]

static func city(root:Node3D):
	# Le décor est fusionné à l'export. Conserver les néons et le feuillage animés.
	for child in root.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D:
			if child.material_override.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED:
				child.material_override=surface(0)
