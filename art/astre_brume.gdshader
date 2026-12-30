shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock;
uniform float burst;
uniform float radius;
uniform vec3 origin;
varying float alpha;
varying vec3 tone;

void vertex() {
	vec4 p = INSTANCE_CUSTOM;
	float th = p.x*TAU;
	float size;
	vec3 center;
	tone = mix(vec3(.51,.43,.38),vec3(.99,.88,.69),p.w);
	if (burst<0.) {
		if(p.y<.46) {
			// Poussière arrachée au sol.
			float f = smoothstep(.13+.57*p.y,1.52+.45*p.w,clock);
			float d = 2.4+3.1*p.z+.82*f;
			center = origin+vec3(d*cos(th),.1+f*(.36+p.w),d*sin(th));
			alpha = .63*sin(f*PI);
			size = .56+2.1*f;
		} else {
			// Deux filaments de poussière en orbite inclinée.
			float f = smoothstep(.57,1.77,clock);
			float tilt = p.y<.83 ? -.09 : .21;
			th += clock*1.93;
			float d = (radius+.42+.61*p.w)*(.33+.67*f);
			center = vec3(d*cos(th),tilt*d*cos(th)+.25*p.z-.45,d*sin(th));
			alpha = f*(.11+.45*p.w);
			size = .35+.82*p.z;
		}
	} else {
		float f = smoothstep(.05,1.,burst);
		float y = p.y<.72 ? .18*(p.w-.5) : (p.w-.5)*1.6;
		float d = radius+.11+burst*(4.+6.*p.z)*(1.-.32*f);
		center = vec3(d*cos(th),d*y+.71*burst,d*sin(th));
		alpha = .38*(1.-f);
		size = .82+burst*(1.71+2.3*p.w);
	}
	vec2 card = VERTEX.xy*size;
	card.x *= 1.49;
	VERTEX = center + INV_VIEW_MATRIX[0].xyz*card.x + INV_VIEW_MATRIX[1].xyz*card.y;
}

void fragment() {
	float r = length(UV*2.-1.);
	float grains = sin(UV.x*33.)*.031+sin(UV.y*26.)*.036;
	ALBEDO = tone;
	ALPHA = alpha*(1.-smoothstep(.13,.96,r+grains));
}
