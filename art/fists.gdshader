shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
void vertex(){
	// Resserre la profondeur des bras pour ne pas disparaître dans les murs.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	POSITION.z = mix(POSITION.z, POSITION.w, .88);
}
void fragment(){
	vec3 n=FRONT_FACING? NORMAL:-NORMAL;
	float shade=dot(n,normalize(vec3(-.4,.85,-.35)));
	vec3 col=COLOR.rgb;
	if(!OUTPUT_IS_SRGB)col=pow(col,vec3(2.2));
	float edge=pow(1.-abs(dot(n,VIEW)),3.);
	ALBEDO=col*(shade>.38? vec3(1.09,.95,.79) : shade>-.08? vec3(.82,.77,.85) : vec3(.54,.51,.7))+edge*vec3(.11,.086,.055);
}
