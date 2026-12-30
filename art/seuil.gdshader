shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age;
uniform vec3 ink : source_color;
const float TAU_ = 6.2831853;
float thread(float d,float w){
	return 1.-smoothstep(w,w+.012,abs(d));
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float t=age;
	float u=fract((a-t*.57)/TAU_*12.);
	float teeth=.5+.5*cos(30.*a+t*5.);
	float edge=r-.63+.012*sin(6.*a+9.*t)+.018*cos(4.*a-5.*t);
	float arcs=thread(edge,.028)+thread(r-.744,.009)*step(.12,u);
	arcs+=thread(r-.84,.003)*smoothstep(.0,.32,sin(a*3.+t*3.));
	arcs+=thread(r-.78,.042)*smoothstep(.91,.98,teeth);
	float spin=.5+.5*sin(a*4.+r*25.-t*8.);
	float whirl=pow(spin,5.)*r;
	float halo=exp(-abs(edge)*11.);
	float core=1.-smoothstep(.57,.63,r);
	float flare=exp(-24.*abs(t-1.6));
	vec3 shade=mix(vec3(.029,.022,.078),ink,whirl*1.14+halo*.62);
	ALBEDO=mix(shade,vec3(1.,.96,.79),clamp(arcs+halo*.32+flare,0.,1.));
	ALPHA=clamp(.93*core+arcs+.93*halo+whirl*.29,0.,1.)*(1.-smoothstep(.84,.98,r));
}
