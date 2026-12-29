extends Node3D

const LANDSCAPE = preload("res://world/fuji_mesh.res")
var last_cloud_step := -1

func _ready():
	var mountain := MeshInstance3D.new()
	mountain.name = "Mont Fuji"
	mountain.mesh = LANDSCAPE
	mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.vertex_color_use_as_albedo = true
	surface.vertex_color_is_srgb = true
	# La lumière et la brume de l’arrière-plan sont calculées par fuji_bake.gd.
	surface.disable_fog = true
	mountain.material_override = surface
	add_child(mountain)

func _process(_dt: float):
	# Un uniforme global anime le fond, sans mettre à jour le cubemap du ciel.
	var cloud_step := floori(float(Time.get_ticks_msec() % 3_600_000) / 75.)
	if cloud_step != last_cloud_step:
		last_cloud_step = cloud_step
		RenderingServer.global_shader_parameter_set(&"kasumi_cloud_clock", cloud_step * .075)
