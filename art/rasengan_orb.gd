extends Node3D

const RADIUS = .128
const G = preload("res://art/geometry.gd")
static var _core: SphereMesh
static var _halo: QuadMesh
static var _threads: ArrayMesh
static var _mats: Array[ShaderMaterial] = []
var swirls: Array[MeshInstance3D] = []

static func prepare() -> void:
	if _core != null:
		return
	_core = SphereMesh.new()
	_core.radius = RADIUS
	_core.height = RADIUS*2.
	_core.radial_segments = 24
	_core.rings = 12
	_halo = QuadMesh.new()
	_halo.size = Vector2.ONE*.475
	_threads = make_threads()
	for view in [false,true]:
		_mats.append(core_material(view))
		_mats.append(thread_material(view))
		_mats.append(halo_material(view))

func build(view: bool) -> void:
	prepare()
	var bank := 3 if view else 0
	piece(_halo,_mats[bank+2])
	piece(_core,_mats[bank])
	for i in 2:
		swirls.append(piece(_threads,_mats[bank+1]))
	hide()

func animate(time: float, amount: float) -> void:
	visible = amount>.018
	if not visible:
		return
	var breathing := 1.+.037*sin(time*12.)+.014*sin(time*31.)
	scale = Vector3.ONE*amount*breathing
	var convergence := 1.+(1.-sqrt(amount))*.69
	swirls[0].rotation = Vector3(.42+sin(time*2.7)*.34,.40+time*8.6,.30+time*2.4)
	swirls[1].rotation = Vector3(1.05-time*3.1,-.63-time*6.8,-.25+time*1.8)
	swirls[0].scale = Vector3.ONE * convergence
	swirls[1].scale = Vector3.ONE*(.93+.055*sin(time*18.))*convergence

func piece(mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var geometry := MeshInstance3D.new()
	geometry.mesh = mesh
	geometry.material_override = material
	geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(geometry)
	return geometry

static func make_threads() -> ArrayMesh:
	var mesh := G.new()
	for strand in 7:
		for step in 24:
			var a := float(step)/24.
			var b := float(step+1)/24.
			var t := (a+b)*.5
			var tip := sin(PI*t)
			var color := Color(.19,.62,1.,tip*.75) if strand%3==0 else Color(.66,.93,1.,tip*.94)
			var width := (.0011+.0025*tip)*(1. if strand<5 else .70)
			for plane in 2:
				var a0 := thread_point(strand,a,-width,plane)
				var a1 := thread_point(strand,a,width,plane)
				var b0 := thread_point(strand,b,-width,plane)
				var b1 := thread_point(strand,b,width,plane)
				mesh.triangle(a0,a1,b1,color)
				mesh.triangle(a0,b1,b0,color)
	return mesh.st.commit()

static func thread_point(strand: int, t: float, width: float, plane: int) -> Vector3:
	var arc := t*(2.5+.25*strand)+strand*2.399963+.078*sin(t*13.+strand)
	var latitude := lerpf(-.82,.77,(strand+.5)/7.)+.22*sin(t*4.8+strand*.67)+.062*cos(t*12.+strand*1.6)
	var radius := RADIUS+.009+.022*sin(PI*t)+.004*cos(arc*4.)+.003*sin(t*16.+strand)
	if plane==0:
		latitude += width/radius
	else:
		radius += width
	return Vector3(cos(arc)*cos(latitude),sin(latitude),sin(arc)*cos(latitude))*radius

static func spatial(source: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = source
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

static func clipped(view: bool) -> String:
	return "POSITION.z = mix(POSITION.z, POSITION.w, .88);" if view else ""

static func core_material(view: bool) -> ShaderMaterial:
	return spatial("""shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
varying vec3 sphere;
void vertex(){
	sphere = normalize(VERTEX);
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	%s
}
void fragment(){
	vec3 p = normalize(sphere);
	float time = TIME;
	float flow = sin(15.0*p.y + 5.0*p.z + 3.6*sin(4.0*p.x - time*4.2) + time*8.1);
	float curl = sin(14.0*p.x - 7.0*p.z + 4.0*sin(4.0*p.y + time*3.0) - time*6.3);
	float strands = pow(.5+.5*flow,13.0)*.62+pow(.5+.5*curl,19.0)*.44;
	float lightning = pow(max(0.0,flow*curl),20.0)*(.36+.24*sin(time*23.0+27.0*p.x));
	float rim = pow(1.0-max(0.0,dot(normalize(NORMAL),normalize(VIEW))),2.1);
	float cloud = .44+.25*sin(8.0*p.y+9.0*p.z+time*2.4)+.14*cos(8.0*p.x-time*3.3);
	vec3 color = mix(vec3(.025,.143,.50),vec3(.17,.61,.99),clamp(cloud,0.0,1.0));
	color = mix(color,vec3(.84,.99,1.0),clamp(strands+lightning+rim*.56,0.0,1.0));
	ALBEDO = OUTPUT_IS_SRGB? color : pow(color,vec3(2.2));
	EMISSION = ALBEDO*.37;
}
""" % clipped(view))

static func thread_material(view: bool) -> ShaderMaterial:
	return spatial("""shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
void vertex(){
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	%s
}
void fragment(){
	ALBEDO = OUTPUT_IS_SRGB? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	EMISSION = ALBEDO*.53;
	ALPHA = COLOR.a*(.78+.22*sin(TIME*19.0+UV.x*6.283));
}
""" % clipped(view))

static func halo_material(view: bool) -> ShaderMaterial:
	return spatial("""shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
void vertex(){
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	center.xy += VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	POSITION = PROJECTION_MATRIX * center;
	%s
}
void fragment(){
	vec2 uv = UV*2.0-1.0;
	float angle = atan(uv.y,uv.x);
	float r = length(uv);
	float uneven = .020*sin(9.0*angle+TIME*6.1)+.012*sin(17.0*angle-TIME*9.5);
	float skirt = (1.0-smoothstep(.55,1.0,r+uneven))*smoothstep(.38,.57,r);
	float ripple = exp(-85.0*pow(r-.65-uneven,2.0))*(.48+.12*sin(6.0*angle+TIME*4.3));
	vec3 color = mix(vec3(.02,.29,1.0),vec3(.34,.85,1.0),skirt*.85);
	ALBEDO = OUTPUT_IS_SRGB? color : pow(color,vec3(2.2));
	EMISSION = ALBEDO*.25;
	ALPHA = skirt*.47+ripple*.29;
}
""" % clipped(view))
