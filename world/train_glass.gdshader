shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

varying vec2 carriage;

void vertex() {
	carriage = VERTEX.xy;
}

void fragment() {
	float scroll = fract(carriage.x * 0.154 + carriage.y * 0.36 - TIME * 0.61);
	float reflected = smoothstep(0.06, 0.18, scroll) * (1.0 - smoothstep(0.22, 0.56, scroll));
	vec3 tint = mix(COLOR.rgb, vec3(1.0, 0.89, 0.73), reflected * 0.44);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
}
