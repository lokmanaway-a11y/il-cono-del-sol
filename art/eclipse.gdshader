shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float time;
uniform float radius;
uniform float heat;
varying vec3 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float h=max(world.y,0.);
	float arc=UV.x*6.283185*radius;
	float v=h-1.6*time;
	float wind=sin(arc*1.1+v*.49)+sin(arc*3.1-v*.57)*.32;
	float band=pow(max(0.,cos(v*2.7+wind*.85)),9.);
	float ray=pow(max(0.,sin(arc*1.7+sin(v)*.23)),12.);
	float fade=1.-smoothstep(15.,31.,h);
	float glow=exp(-h*1.7);
	float rim=exp(-abs(h-.16)*19.);
	float sparks=pow(max(0.,sin(v*3.6+wind*3.)*cos(arc*4.65-v*.37)),9.);
	vec3 base=mix(vec3(.94,.115,.31),vec3(1.,.34,.045),.6+.4*wind);
	ALBEDO=mix(base,vec3(1.,.93,.61),min(1.,glow*.84+rim+sparks));
	ALPHA=min(.94,(.125+.11*heat+.13*band+.17*ray+.49*glow+.44*rim+.55*sparks)*fade);
}
