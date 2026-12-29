shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float age = 0.0;

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
float wisps(vec2 p){
	return .55*noise(p)+.25*noise(p*2.7)+.13*noise(p*5.7)+.07*noise(p*13.8);
}
mat2 spin(float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
void vertex() {
	// Le disque fait face à l'observateur. Il reste occulté par les murs.
	MODELVIEW_MATRIX=VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 local=(UV-.5)*2.;
	float shock=smoothstep(1.20,1.49,age);
	float growth=.28+.72*smoothstep(0.,.26,age)-.16*smoothstep(.86,1.2,age)+.63*shock;
	vec2 p=local/growth;
	float r=max(length(p),.001);
	vec2 d=p/r;
	float a=age*1.6;
	vec2 curl=spin(3.1*log(.3+r)+a)*d;
	float dust=wisps(curl*vec2(6.,4.)+r*4.-a);
	float streak=wisps(curl*vec2(17.,8.)-r*2.+dust+a*.8);
	float ribbon=wisps(spin(-a*.73-r*1.4)*p*vec2(3.5,4.)+dust*1.4);
	float fire=clamp(.24+dust*.49+streak*.56,0.,1.);
	float horizon=.237+.008*streak-.13*shock;
	float halo=.55+.018*(dust-.5)+.013*sin(d.x*3.+age*4.);
	float glare=abs(r-halo);
	float arc=exp(-glare*180.)*1.5+exp(-glare*40.)*.62+exp(-glare*11.)*.34;
	vec3 ice=mix(vec3(.23,.39,.79),vec3(.91,.97,1.),fire);
	vec3 color=vec3(.012,.017,.065);
	color+=vec3(.15,.23,.58)*exp(-abs(r-.4)*6.)*fire;
	color+=ice*pow(fire,4.)*(.46+.76*dust)*(1.-smoothstep(.32,.85,r));
	color+=ice*.62*exp(-abs(r-horizon-.03)*25.)*fire;
	color+=mix(vec3(.53,.71,1.),vec3(1.,.98,.70),smoothstep(-.8,.56,d.y+dust*.34))*arc;
	color+=vec3(.33,.69,.88)*exp(-abs(r-halo-.085)*270.)*streak;
	float dark=1.-smoothstep(horizon-.025,horizon+.006,r);
	color=mix(color,vec3(.004,.002,.013)+vec3(.12,.15,.25)*pow(min(1.,r/horizon),14.),dark);
	// Encre blanche découpée sur le pourtour du vortex.
	float cloud=ribbon+.19*streak+.11*dust+smoothstep(.37,.86,r)*.095;
	float ink=smoothstep(.77,.816,cloud)*smoothstep(.22,.37,r);
	color=mix(color,vec3(1.12,1.16,1.21),ink);
	color+=vec3(.87,.97,1.)*exp(-abs(r-(.29+shock*.48))*60.)*sin(shock*3.14159);
	float alpha=1.-smoothstep(.57,.98,r);
	alpha=max(alpha,ink*(1.-smoothstep(.82,.98,r)));
	alpha*=smoothstep(0.,.075,age)*(1.-smoothstep(1.21,1.53,age));
	ALBEDO=color;
	ALPHA=alpha*(1.-smoothstep(.91,1.,length(local)));
}
