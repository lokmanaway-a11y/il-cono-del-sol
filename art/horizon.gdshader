shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;

// Surface opaque, écrite dans la profondeur. Les objets passent réellement devant ou derrière.
void fragment() {
	float edge = clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0);
	float cold = .38 + .62 * smoothstep(-.85,.85, NORMAL.y - .35 * NORMAL.x);
	vec3 black = vec3(.001,.001,.005);
	vec3 bounce = vec3(.052,.073,.15)*pow(edge,3.8) + vec3(.24,.45,.84)*pow(edge,12.0);
	ALBEDO = black + bounce * cold;
}
