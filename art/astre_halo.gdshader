shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform float strength;
uniform float fire;
void fragment() {
	float facing = abs(dot(VIEW,NORMAL));
	float edge = pow(facing,4.);
	float angle = atan(NORMAL.y,NORMAL.x);
	float rays = .9+.07*sin(55.*angle)+.1*sin(19.*angle);
	ALBEDO = mix(vec3(.63,.78,1.),vec3(1.,.55,.16),fire)*rays;
	ALPHA = strength*edge*1.37;
}
