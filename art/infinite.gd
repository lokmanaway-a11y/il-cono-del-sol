extends Node3D
# Tous les volumes ont le même centre physique. Aucun panneau orienté vers la caméra.
const CORE=preload("res://art/horizon.gdshader")
const LENS=preload("res://art/infinite.gdshader")
const DISK=preload("res://art/accretion.gdshader")
const SPARKS=preload("res://art/particules_infini.gdshader")
const S=preload("res://sim/spells.gd")
const EJECT=1.22
const END=1.58
static var sphere:SphereMesh
static var annulus:ArrayMesh
static var dust:MultiMesh
var core:MeshInstance3D
var shell:MeshInstance3D
var rings:Array[MeshInstance3D]=[]
var grains:MultiMeshInstance3D
var age:=0.
var field:=6.5
var lens:ShaderMaterial

static func prepare():
	if sphere:return
	sphere=SphereMesh.new()
	sphere.radius=1.
	sphere.height=2.
	sphere.radial_segments=72
	sphere.rings=36
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 145:
		var u=i/144.
		var dir=Vector3(cos(TAU*u),0.,sin(TAU*u))
		for j in 2:
			mesh.set_uv(Vector2(u,j))
			mesh.add_vertex(dir*(1.04+j*1.04))
		if i==0:continue
		for k in [0,1,2,2,1,3]:mesh.add_index((i-1)*2+k)
	annulus=mesh.commit()
	dust=MultiMesh.new()
	dust.transform_format=MultiMesh.TRANSFORM_3D
	dust.use_custom_data=true
	dust.mesh=BoxMesh.new()
	dust.instance_count=96
	dust.custom_aabb=AABB(Vector3.ONE*-8.,Vector3.ONE*16.)
	for i in dust.instance_count:
		dust.set_instance_transform(i,Transform3D.IDENTITY)
		dust.set_instance_custom_data(i,Color(fposmod(.377*i,1.),fposmod(.526*i,1.),fposmod(.618*i,1.),fposmod(.749*i,1.)))

func _mesh(surface:Mesh,shader:Shader,priority:int)->MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=surface
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override=_material(shader,priority)
	add_child(part)
	return part

func _material(shader:Shader,priority:int)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=priority
	return mat

func open(point:Vector3,radius:float,distortion:float):
	prepare()
	position=point
	field=radius
	core=_mesh(sphere,CORE,0)
	shell=_mesh(sphere,LENS,-5)
	lens=shell.material_override
	lens.set_shader_parameter("strength",distortion)
	lens.set_shader_parameter("field_radius",field)
	for i in 2:
		var disc=_mesh(annulus,DISK,1)
		disc.rotation=Vector3(.28+i*.19,-.37,.32+.14*i)
		disc.material_override.set_shader_parameter("turn",i*2.83)
		rings.append(disc)
	grains=MultiMeshInstance3D.new()
	grains.multimesh=dust
	grains.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grains.material_override=_material(SPARKS,2)
	grains.material_override.set_shader_parameter("field_radius",field)
	add_child(grains)
	pose(0.)

func _process(dt):
	age+=dt
	if age>=END:
		queue_free()
	else:pose(age)

func pose(t:float):
	var born=smoothstep(0.,.20,t)
	var collapse=smoothstep(1.01,EJECT,t)
	var release=smoothstep(EJECT,1.56,t)
	var power=born*(1.-smoothstep(EJECT,1.47,t))
	var r=field*S.CORE_RATIO*(.08+.92*born)*(1.-.19*collapse)*(1.-smoothstep(EJECT,1.38,t))
	r=maxf(.001,r)
	core.scale=Vector3.ONE*r
	core.visible=r>.01
	shell.scale=Vector3.ONE*maxf(r*2.67,field*release*1.3)
	lens.set_shader_parameter("core_radius",r)
	lens.set_shader_parameter("age",t)
	lens.set_shader_parameter("release",release)
	for i in rings.size():
		var ring=rings[i]
		ring.scale=Vector3.ONE*(r*(1.+.18*i)+release*field*.93)
		ring.rotation.y=-.37+t*.61
		ring.material_override.set_shader_parameter("age",t)
		ring.material_override.set_shader_parameter("light",(.91 if i==0 else .44)*born*(1.-smoothstep(1.26,1.54,t)))
	grains.material_override.set_shader_parameter("age",t)
	grains.material_override.set_shader_parameter("light",power)
	grains.material_override.set_shader_parameter("core_radius",r)
