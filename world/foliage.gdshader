shader_type spatial;
render_mode cull_disabled;
varying float crown;
void vertex() {
	crown=smoothstep(-1.85,1.66,VERTEX.y);
	float t=TIME*1.55+MODEL_MATRIX[3].x;
	float reach=smoothstep(-2.2,1.8,VERTEX.y);
	VERTEX.x+=reach*(.115*sin(t+VERTEX.y*.63)+.04*sin(3.2*t+VERTEX.z));
	VERTEX.z+=.05*reach*sin(t+.6*VERTEX.x);
}
void fragment(){
	// La caméra à l'épaule peut reculer dans le feuillage lors de l'escalade.
	float d=distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz);
	if(d < 4.7) {
		float threshold=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (threshold>smoothstep(3.88,4.7,d)) discard;
	}
	ALBEDO=COLOR.rgb*mix(vec3(.65,.62,.86),vec3(1.09,1.,.88),crown);
	EMISSION=vec3(.17,.072,.036)*crown*pow(1.-abs(dot(NORMAL,VIEW)),2.);
	ROUGHNESS=1.;
}
