shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

// Le masque fait partie du maillage animé, les yeux et la peau sont
// exclus par leur position dans le repère du crâne et leur couleur.
#include "res://art/raiden/teinture.gdshaderinc"
uniform mat4 skull;
uniform vec3 pull = vec3(0.);
void vertex(){
	if (dot(pull,pull) > .000001) {
		vec3 p = (inverse(skull) * vec4(VERTEX, 1.)).xyz;
		float front = smoothstep(.052,.15,p.z);
		float cloth = smoothstep(-.044,-.016,p.y) * (1.-smoothstep(.059,.069,p.y));
		float skin = step(.24,COLOR.r) * step(COLOR.b*1.65,COLOR.r) * step(.06,COLOR.g);
		float grip = 1.-smoothstep(.055,.175,abs(p.x+sign(pull.x)*.046));
		VERTEX += mat3(skull)*vec3(-pull.x,pull.y,-pull.z)*front*cloth*grip*(1.-skin);
	}
}

void fragment(){
	vec3 dye=COLOR.rgb;
	if(OUTPUT_IS_SRGB) dye=pow(dye,vec3(.45455));
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	dye=costume_color(COLOR.rgb,dye);
	// Liseré chaud sur le côté éclairé, rebond froid dans les plis.
	vec3 world_normal=mat3(INV_VIEW_MATRIX)*NORMAL;
	float warmth=smoothstep(-.1,.64,dot(world_normal,normalize(vec3(.31,.56,-.92))));
	vec3 reflected=mix(vec3(.28,.39,.66),vec3(1.,.66,.35),warmth);
	ALBEDO=dye*.68;
	ROUGHNESS=.9;
	EMISSION=dye*vec3(.365,.371,.4)+edge*(.09*dye+.16*reflected);
}
