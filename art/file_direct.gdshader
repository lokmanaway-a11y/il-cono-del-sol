shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform float surge = 0.8;
uniform float power = 0.7;
uniform vec3 accent : source_color = vec3(1.,.34,.08);
varying vec2 travel;
void vertex() {
	// Le quad suit le bras en profondeur. Sa direction écran dépend de l'angle de vue.
	vec4 axis=PROJECTION_MATRIX*MODELVIEW_MATRIX[0];
	vec4 center=PROJECTION_MATRIX*MODELVIEW_MATRIX[3];
	travel=(axis.xy*center.w-center.xy*axis.w)/max(.001,center.w*center.w)*.5;
}
void fragment() {
	float t=UV.x;
	float edge=sin(t*PI);
	float y=UV.y*2.-1.+edge*.085;
	float feather=max(.018,fwidth(y));
	float curve=.12*edge;
	float core=1.-smoothstep(.0,feather+.043*edge,abs(y));
	float ink=1.-smoothstep(.0,feather+.125*edge,abs(y+.04*edge));
	float lines=1.-smoothstep(.0,feather+.022,abs(y-.21+curve));
	lines+=1.-smoothstep(.0,feather+.015,abs(y+.16+curve));
	float fall=smoothstep(.0,.44,edge);
	float wake=exp(-6.*y*y)*edge*surge;
	vec2 normal=vec2(-travel.y,travel.x);
	vec2 offset=(travel*(.041+.035*power)-normal*y*.19)*wake;
	vec2 uv=SCREEN_UV-offset;
	vec3 pulled=texture(scene,uv).rgb*.60+texture(scene,uv-offset*.66).rgb*.24+texture(scene,uv+offset*.74).rgb*.16;
	vec3 pearl=vec3(1.,.963,.819);
	vec3 streak=mix(pulled,accent,ink*.86);
	streak=mix(streak,pearl,clamp(core+.72*lines*fall,0.,1.));
	ALBEDO=streak;
	ALPHA=clamp(surge*fall*(ink+.78*lines)+.89*wake,0.,1.);
}
