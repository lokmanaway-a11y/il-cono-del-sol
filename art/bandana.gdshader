shader_type spatial;
render_mode cull_disabled;
uniform vec3 pull;
void vertex(){
	float w = smoothstep(0.01,0.135,-VERTEX.z);
	VERTEX += pull * w * (0.82 + 0.18 * smoothstep(-0.15,-0.05,VERTEX.y));
}
void fragment(){
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
