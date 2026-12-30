shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform float fire;
void fragment() {
	float rim = pow(1.-max(0.,dot(NORMAL,VIEW)),4.4);
	vec3 corona = mix(vec3(.72,.86,1.),vec3(1.,.49,.18),fire);
	ALBEDO = vec3(.014,.009,.025)+rim*corona+vec3(1.,.67,.33)*fire;
}
