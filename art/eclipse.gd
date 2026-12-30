extends MeshInstance3D

# Une seule surface continue, ouverte au-dessus et dessous, sans collider.
var shader=ShaderMaterial.new()
func _ready():
	var cylinder=CylinderMesh.new()
	cylinder.height=38.
	cylinder.top_radius=1.
	cylinder.bottom_radius=1.
	cylinder.radial_segments=144
	cylinder.rings=1
	cylinder.cap_bottom=false
	cylinder.cap_top=false
	mesh=cylinder
	shader.shader=preload("res://art/eclipse.gdshader")
	material_override=shader
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func display(circle,left:float):
	var r=circle.radius(left)
	position=Vector3(circle.center.x,16.,circle.center.y)
	scale=Vector3(maxf(.04,r),1.,maxf(.04,r))
	shader.set_shader_parameter("radius",r)
	shader.set_shader_parameter("time",circle.DURATION-left)
	shader.set_shader_parameter("heat",1.-minf(1.,r/24.))
