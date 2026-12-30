shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float relief : hint_range(0.,1.) = 1.;

void fragment() {
	vec3 dye = texture(atlas, UV).rgb;
	float edge = pow(1. - abs(dot(VIEW, NORMAL)), 3.);
	ALBEDO = dye * .65 * relief;
	ROUGHNESS = .87;
	EMISSION = dye * (1. - (.79 - edge * .22) * relief);
}
