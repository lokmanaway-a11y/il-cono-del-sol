shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
uniform sampler2D atlas:source_color,filter_linear_mipmap;
#include "res://art/raiden/teinture.gdshaderinc"
uniform bool textured=false;
uniform bool glove=false;
uniform float opacity=1.;
void fragment() {
	vec3 base = COLOR.rgb;
	if(!glove && OUTPUT_IS_SRGB) base = pow(max(base,vec3(.0)),vec3(.45455));
	if(textured) base = texture(atlas, UV).rgb;
	else if(!glove) base=costume_color(COLOR.rgb,base);
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.1);
	vec3 sun=normalize(vec3(-.4,.85,.25));
	float light=.8+.23*dot(NORMAL,sun);
	vec3 ash=mix(base*light,vec3(.43,.58,.94),.21);
	vec3 edge=glove ? vec3(1.,.72,.42):vec3(.68,.90,1.);
	ALBEDO=mix(ash,edge,.10+rim*.88);
	ALPHA=opacity*(.74+.24*rim);
}
