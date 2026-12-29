shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform float opacity : hint_range(0.,1.) = 0.62;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),2.0);
	float scan = 0.91+0.09*sin(FRAGCOORD.y*1.7+TIME*32.0);
	ALBEDO = mix(vec3(0.13,0.52,1.0),vec3(0.76,0.98,1.0),rim);
	ALPHA = opacity * (0.53+rim*0.47)*scan;
}
