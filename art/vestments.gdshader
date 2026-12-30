shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;
void fragment() {
	vec3 dye = COLOR.rgb;
	if(!OUTPUT_IS_SRGB) dye = pow(dye,vec3(2.2));
	ALBEDO=dye*.87;
	ROUGHNESS=.78;
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	EMISSION=dye*mix(.082,.25,edge);
	if(COLOR.a<.5) {
		ALBEDO=vec3(0.);
		EMISSION=dye*1.09;
	}
}
