shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float age=0.;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=length(p);
	float wave=d-(.15+.81*(1.-pow(1.-age,2.6)));
	float fall=1.-smoothstep(.26,1.,age);
	float angle=atan(p.y,p.x);
	float arc=.52+.48*sin(angle*5.+age*4.);
	float edge=exp(-abs(wave)*106.)+exp(-abs(wave+.052)*164.)*arc;
	float lens=exp(-wave*wave*155.)*fall;
	vec3 scene=texture(screen,SCREEN_UV+p*.057*lens).rgb;
	float flash=(1.-smoothstep(.0,.32,age))*exp(-d*4.3);
	vec3 gold=vec3(1.,.81,.31)*(edge*2.+flash*2.3+.23*lens);
	ALBEDO=scene+gold*fall;
	ALPHA=clamp((edge*2.+lens+flash*6.)*fall,0.,1.);
}
