shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float phase;
uniform float energy;
uniform float ghost;
varying float distance_scale;

void vertex() {
	// Le front reste vertical dans le champ de la caméra, ancré au point du monde.
	// Près des yeux, limiter son angle apparent puis le faire disparaître.
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	float depth = max(-center.z, 0.);
	distance_scale = smoothstep(.5, 1.65, depth);
	float size = min(1., depth * .34 / PROJECTION_MATRIX[1][1]);
	MODELVIEW_MATRIX = mat4(vec4(size,0.,0.,0.), vec4(0.,size,0.,0.), vec4(0.,0.,1.,0.),center);
}
void fragment() {
	vec2 p = UV * 2. - 1.;
	float fade = energy * distance_scale;
	float y = abs(p.y);
	float taper = pow(max(1. - y*y, 0.), .64);
	float spine = .123*sin(p.y*4.+phase*6.)+.023*sin(14.*p.y+phase*18.)-.135*p.y;
	float x = p.x-spine;
	float width = max(.022, (.43+.05*sin(phase*8.)) * taper * (.5+.5*energy));
	float u = abs(x)/width;
	float glass = 1.-smoothstep(.72,1.42,u);
	float line = exp(-abs(u-.95)*42.)+exp(-abs(u-.73)*90.)*.8;
	float streak = glass*(.275+.125*sin(19.*u+p.y*5.+phase*9.));
	float edge = 1.-smoothstep(.78,.994,y);
	float cut = exp(-abs(x)*101.) * (1.-ghost);
	vec2 offset = vec2(x*1.65,-p.y*.48) * glass;
	vec2 step_uv = vec2(length(dFdx(UV)),length(dFdy(UV)));
	vec2 span = min(vec2(.26,.65),1./max(step_uv*VIEWPORT_SIZE,vec2(.1)));
	vec2 uv = SCREEN_UV + fade*span*offset*.55;
	vec2 chroma = span*vec2(.052*x,.021*p.y)*fade;
	vec3 col = texture(screen,uv).rgb;
	col.r = texture(screen,uv+chroma).r;
	col.b = texture(screen,uv-chroma).b;
	col = mix(col,vec3(.01,.8,.56),streak);
	col += vec3(.45,1.55,1.26)*(.031+line+streak*.24)+vec3(.46,1.,.98)*cut;
	ALBEDO = col;
	ALPHA = clamp(fade*edge*(glass+line+cut),0.,1.);
}
