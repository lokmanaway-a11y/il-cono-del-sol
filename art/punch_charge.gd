extends Node3D

const G = preload("res://art/geometry.gd")
const SOLAR_SHADER = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform bool first_person;
uniform float opacity;
uniform float heat;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (first_person) {
		POSITION.z = mix(POSITION.z, POSITION.w, 0.88);
	}
}

void fragment() {
	vec3 tint = mix(COLOR.rgb, vec3(1.0, 0.94, 0.63), heat * 0.28);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	ALPHA = COLOR.a * opacity;
}
"""

static var solar_shader: Shader
static var arc_mesh: Mesh
static var corona_mesh: Mesh

var arcs: MeshInstance3D
var corona: MeshInstance3D

func build(first_person: bool):
	if solar_shader == null:
		solar_shader = Shader.new()
		solar_shader.code = SOLAR_SHADER
	if arc_mesh == null:
		var g = G.new()
		arc(g, .248, .050, -.45, 2.66, Color("fa372b"), Color("ffe2a0"))
		arc(g, .268, .039, 3.02, 2.12, Color("fa342c"), Color("ff9648"))
		arc(g, .195, .023, .08, 2.06, Color("ff8c35"), Color("ffebac"))
		arc_mesh = g.st.commit()
		g = G.new()
		arc(g, .302, .018, -.30, 2.10, Color("ff8d38"), Color("fff3b6"))
		arc(g, .320, .015, 2.50, 2.30, Color("f2522d"), Color("ffd96e"))
		for i in 6:
			var angle := TAU * float(i) / 6.
			var radial := Vector3(cos(angle), 0., sin(angle))
			var radius := .34 + .043 * (i % 3)
			var center := radial * radius + Vector3.UP * (.036 if i % 2 == 0 else -.031)
			var rise := radial * (.052 if i % 3 == 0 else .028)
			var edge := radial.cross(Vector3.UP) * .013
			var shade := Color("ffae4d" if i % 3 == 0 else "fff0b4")
			g.triangle(center - rise, center + edge, center + rise, shade)
			g.triangle(center - rise, center + rise, center - edge, shade)
			g.triangle(center - rise, center + Vector3.UP * .013, center + rise, shade)
			g.triangle(center - rise, center + rise, center - Vector3.UP * .013, shade)
		corona_mesh = g.st.commit()
	arcs = ornament(arc_mesh, first_person)
	corona = ornament(corona_mesh, first_person)
	visible = false

static func arc(g, radius: float, width: float, from: float, sweep: float, tail: Color, head: Color):
	for i in 18:
		var start := float(i) / 18.
		var end := float(i + 1) / 18.
		var a := Vector3(cos(from + start * sweep), 0., sin(from + start * sweep))
		var b := Vector3(cos(from + end * sweep), 0., sin(from + end * sweep))
		var w := width * (.08 + .92 * sin(PI * pow(start, .82)))
		var next_w := width * (.08 + .92 * sin(PI * pow(end, .82)))
		var color := tail.lerp(head, smoothstep(.16, .92, start))
		g.triangle(a * radius, b * radius, a * (radius - w), color)
		g.triangle(a * (radius - w), b * radius, b * (radius - next_w), color)

func ornament(mesh: Mesh, first_person: bool) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = solar_shader
	material.set_shader_parameter("first_person", first_person)
	part.material_override = material
	add_child(part)
	return part

func show_charge(amount: float, burst: float, clock: float):
	visible = amount > .025 or burst > 0.
	if not visible:
		return
	var full := smoothstep(.71, .98, amount)
	var pulse := 1. + full * .045 * sin(clock * 21.)
	var radius := (lerpf(.95, 1.57, burst) if burst > 0. else lerpf(.61, 1., amount)) * pulse
	arcs.scale = Vector3.ONE * radius
	corona.scale = Vector3.ONE * radius
	arcs.rotation = Vector3(.73, clock * 5.2, -.41)
	corona.rotation = Vector3(1.14, -.68, clock * -4.1 + .21)
	arcs.material_override.set_shader_parameter("opacity", maxf(smoothstep(.02, .38, amount), 1. - burst if burst > 0. else 0.))
	arcs.material_override.set_shader_parameter("heat", full)
	corona.visible = amount > .38 or burst > 0.
	if corona.visible:
		corona.material_override.set_shader_parameter("opacity", maxf(smoothstep(.38, .91, amount), 1. - burst if burst > 0. else 0.))
		corona.material_override.set_shader_parameter("heat", full)
