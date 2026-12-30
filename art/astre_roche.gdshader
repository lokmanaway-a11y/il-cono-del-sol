shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float clock;
uniform float radius;
uniform float burst;
uniform vec3 origin;
varying vec3 rest_position;
varying float sunlight;
varying float tint;
varying float heat;

vec3 swivel(vec3 v, vec3 axis, float angle) {
	float c = cos(angle);
	return v*c + cross(axis,v)*sin(angle) + axis*dot(v,axis)*(1.-c);
}

void vertex() {
	float seed = UV.x;
	float h = UV2.y;
	float lateral = sqrt(max(0.,1.-h*h));
	vec3 radial = vec3(cos(UV2.x)*lateral,h,sin(UV2.x)*lateral);
	vec3 pivot = .83*radial;
	vec3 spin = normalize(cross(radial,vec3(-.2,.9,.13)));
	vec3 jitter = fract(vec3(seed)*vec3(19.77,83.17,51.25));
	float emerge = .045+.835*jitter.y;
	float phase = clamp((clock-emerge)/(.82+.26*jitter.x),0.,1.);
	float gather = smoothstep(.0,1.,phase);
	float tumble = (seed-.5)*12.*(1.-gather);
	vec3 target;
	float size;
	if(burst<0.) {
		float angle = UV2.x+(1.-gather)*(jitter.z-.5)*3.1;
		float dist = (1.-gather)*(2.2+jitter.x*4.05+sin(phase*PI)*2.1);
		vec3 ground = origin+vec3(cos(angle)*dist,-.34,sin(angle)*dist);
		target = ground*(1.-gather) + pivot*radius*gather;
		target.y += (.38+2.7*max(0.,h))*sin(phase*PI);
		size = radius*smoothstep(.0,.28,phase);
	} else {
		float outward = burst*(4.+8.5*jitter.x);
		size = radius*(1.-smoothstep(.025,.68+.35*jitter.z,burst))*(1.-.55*smoothstep(0.,.26,burst));
		target = pivot*radius+radial*outward+spin*burst*1.65;
		target.y += burst*(jitter.z*3.1-9.2*burst);
		tumble = burst*(4.+14.*jitter.y);
	}
	if (seed<0.) {
		vec4 p = INSTANCE_CUSTOM;
		float t = smoothstep(.18+p.y*1.52,1.3+p.y*1.6,clock);
		float angle = p.x*TAU+2.32*t;
		vec3 azimuth = vec3(cos(angle),0.,sin(angle));
		float width = mix(5.3,1.0,t)*(.44+.68*p.z);
		target = mix(origin,vec3(.0,-radius*.82,.0),t)+azimuth*width;
		tumble = clock*(5.+p.w*4.);
		size = (.035+.215*p.w*p.w)*sin(t*PI);
		if(burst>=.0) {
			float pitch = p.z*2.-1.;
			vec3 outwards = vec3(azimuth.x*sqrt(1.-pitch*pitch),pitch,azimuth.z*sqrt(1.-pitch*pitch));
			target = outwards*(radius+burst*(4.+12.*p.y));
			target.y -= 9.*burst*burst;
			tumble += burst*16.;
			size = (.035+.16*p.w)*(1.-smoothstep(.20,1.0,burst));
		}
		pivot = vec3(0.);
		jitter.z = p.z;
	}
	rest_position = VERTEX*radius;
	VERTEX = target+swivel(VERTEX-pivot,spin,tumble)*size;
	NORMAL = swivel(NORMAL,spin,tumble);
	float n = dot(NORMAL,normalize(vec3(.44,.8,.42)));
	sunlight = clamp(.45+.44*n+.17*h,0.,1.);
	tint = jitter.z;
	heat = smoothstep(2.07,2.4,clock)*(1.-smoothstep(.0,.32,burst));
}

float grit(vec3 p) {
	vec3 i = fract(p*.1031);
	i += dot(i,i.yzx+33.33);
	return fract((i.x+i.y)*i.z);
}

void fragment() {
	// Facettes, veines dans la masse et braises au fond des fractures.
	float mineral = grit(floor(rest_position*22.));
	float shade = .85+.26*tint+.08*mineral;
	vec3 dark = vec3(.108,.105,.139);
	vec3 bright = vec3(.595,.528,.437);
	vec3 stone = mix(dark,bright,sunlight)*shade*UV.y;
	float stripe = sin(dot(rest_position,vec3(12.1,17.1,7.3))+.92*mineral+5.*tint);
	stone *= 1.-.078*smoothstep(.82,.99,stripe);
	vec3 hot = vec3(1.,.51,.19)*heat*(1.-smoothstep(.20,.8,UV.y));
	ALBEDO = stone+hot;
}
