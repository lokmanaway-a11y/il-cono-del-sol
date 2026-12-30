shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float age;
uniform float light;
uniform float turn;
void vertex() {
	float theta = UV.x * 6.2831853;
	float a = theta * 3. - age*6. + turn;
	VERTEX.y += (.046*sin(a)+.03*cos(theta*5.+age*4.))*UV.y;
}
void fragment() {
	float a = UV.x*6.2831853 + turn;
	float v = UV.y;
	float q = a-age*(3.7-v*2.3)+v*1.9;
	float flow=.52+.28*sin(q*3.)+.15*cos(q*7.+2.*v)+.05*sin(q*21.);
	float thread=.5+.5*sin(v*132.+sin(4.*q)*4.+cos(q*7.-v*15.));
	float strip=abs(v-.29-.073*cos(q*2.)-.035*sin(q*5.));
	float wisps=(.5+.5*sin(v*48.+q*5.+sin(q*6.)))*thread;
	float mask=exp(-strip*6.)*(.23+flow+wisps*.76)+1.55*exp(-strip*98.);
	mask*=smoothstep(.0,.12,v)*(1.-smoothstep(.54,1.,v));
	vec3 ice=mix(vec3(.2,.41,1.),vec3(.74,.97,1.),thread);
	ALBEDO=mix(ice,vec3(1.,.91,.73),smoothstep(.0,.15,.15-strip)*flow);
	ALPHA=light*mask*(.24+.76*flow);
}
