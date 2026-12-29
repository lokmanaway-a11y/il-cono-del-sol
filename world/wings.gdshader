shader_type spatial;
render_mode cull_disabled, unshaded;
void vertex(){
	float lift=sin(TIME*11.+float(INSTANCE_ID)*1.32);
	float span=max(0.,abs(VERTEX.x)-.058);
	if(MODEL_MATRIX[3].y>9.6){
		VERTEX.y+=span*(lift+.22);
		VERTEX.x*=1.-.33*lift*lift;
	}else{
		VERTEX.x*=.35;
		VERTEX.z+=span*.35;
	}
}
void fragment(){ ALBEDO=vec3(.12,.10,.18); }
