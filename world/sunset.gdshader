shader_type sky;
float hash(vec2 p){return fract(sin(dot(p,vec2(12.29,78.233)))*43758.54);}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void sky(){
	vec3 d=EYEDIR;
	float h=max(0.,d.y);
	vec3 sky=mix(vec3(1.,.73,.46),vec3(.99,.33,.23),smoothstep(.0,.36,h));
	sky=mix(sky,vec3(.22,.19,.39),smoothstep(.24,.87,h));
	vec2 p=d.xz/(h+.025)*vec2(1.6,4.);
	float n=noise(p)+.36*noise(p*3.)+.16*noise(p*8.);
	float l=distance(d,normalize(vec3(.26,.205,-1.)));
	sky+=vec3(.49,.36,.15)*exp(-l*5.);
	sky=mix(sky,mix(vec3(1.,.74,.44),vec3(.61,.20,.27),h*1.35),smoothstep(.73,.79,n)*.76);
	sky=mix(sky,vec3(1.,.97,.78),1.-smoothstep(.079,.081,l));
	COLOR=sky;
}
