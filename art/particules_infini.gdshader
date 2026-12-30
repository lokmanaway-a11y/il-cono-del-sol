shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float age;
uniform float field_radius;
uniform float core_radius;
uniform float light;
void vertex() {
	// Une instance par éclat, positions et tangentes animées sur le GPU.
	vec4 p=INSTANCE_CUSTOM;
	float phase=fract(p.x-age*(.77+.29*p.y));
	float angle=p.z*6.283185-age*4.8+1.57*phase;
	float tilt=(p.w-.5)*2.65;
	vec3 up=vec3(0.,cos(tilt),sin(tilt));
	vec3 outwards=vec3(cos(angle),0.,0.)+sin(angle)*up;
	vec3 side=vec3(-sin(angle),0.,0.)+cos(angle)*up;
	vec3 normal=cross(outwards,side);
	float radius=mix(core_radius*.94,field_radius,phase*phase);
	float scale=sin(phase*3.14159);
	vec3 head=normalize(side+outwards*.66);
	VERTEX=outwards*radius + (normal*VERTEX.x*.012 + cross(head,normal)*VERTEX.y*.017+head*VERTEX.z*(.08+p.y*.34))*scale;
}
void fragment() {
	ALBEDO=vec3(.58,.8,1.);
	ALPHA=light;
}
