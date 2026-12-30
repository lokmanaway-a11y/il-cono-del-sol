shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 p=abs(UV*2.-1.);
	float d=dot(p*p,p*p);
	ALBEDO=vec3(.057,.041,.107);
	ALPHA=COLOR.a*(1.-smoothstep(.012,.93,d))*(1.-.53*sqrt(d));
}
