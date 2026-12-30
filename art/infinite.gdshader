shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float age;
uniform float strength = 1.0;
uniform float core_radius;
uniform float field_radius;
uniform float release;
varying vec3 centre;

void vertex() {
	centre=MODELVIEW_MATRIX[3].xyz;
}

// Le rayon passant par le fragment rencontre l'enveloppe sur sa face proche.
// Sa distance minimale au centre donne la largeur physique du mirage, quelle
// que soit l'orientation de la caméra ou la résolution du jeu.
void fragment() {
	float radius = length(VERTEX-centre);
	float eye = length(centre);
	if (FRONT_FACING == (eye < radius)) discard;
	vec3 ray=normalize(VERTEX);
	float axial=dot(centre,ray);
	if(axial<=.01) discard;
	vec3 offset=ray*axial-centre;
	float b=length(offset);
	float edge=b-core_radius;
	if(edge < -.009) discard;
	vec2 radial=normalize(offset.xy+vec2(.00001));
	vec2 tangent=vec2(-radial.y,radial.x);
	// Exclure les surfaces entre l'observateur et le point de tangence.
	float depth=textureLod(scene_depth,SCREEN_UV,0.).x;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth = depth*2.-1.;
	#endif
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float wall=-view.z/max(view.w,.00001);
	float visible=smoothstep(-.35,.20,wall+ray.z*axial);
	float outer=1.-smoothstep(.64,1.,b/radius);
	float life=smoothstep(.0,.075,age)*(1.-smoothstep(1.30,1.58,age));
	float close_fade=smoothstep(core_radius+.04,core_radius+1.23,eye);
	float opacity=visible*outer*life*close_fade;
	if (opacity < .002) discard;
	vec3 world_offset=mat3(INV_VIEW_MATRIX)*offset;
	// Deux couches de chaleur ascendante, suivies d'une onde au relâchement.
	float x=world_offset.x+.54*world_offset.z;
	float y=world_offset.y;
	float t=age;
	float curl=sin(x*6.4+sin(y*6.7-t*14.)+t*2.7);
	float haze=sin(y*15.-t*23.+x*3.1+curl*2.2)*.62+sin(y*27.-t*32.+x*8.2)*.38;
	float flicker=sin(y*7.+t*9.+cos(x*9.+t*4.)+world_offset.z*6.);
	float heat=exp(-max(edge,0.)*1.03);
	float wave=b-field_radius*release;
	float front=exp(-abs(wave)*4.3)*sin(release*3.14159);
	vec2 pixel_scale=vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])*.5/max(axial,1.);
	vec2 bend=radial*((.47+.042*curl)*heat-.22*front);
	bend+=vec2(.070*haze,.036*flicker)*(.18+.82*heat);
	bend+=tangent*(.068+.029*flicker)*heat;
	vec2 uv=SCREEN_UV+pixel_scale*bend*strength;
	vec2 fringe=radial*pixel_scale*(.021*heat+.008*haze)*strength;
	vec3 col=textureLod(scene,uv,0.).rgb;
	col.r=textureLod(scene,uv+fringe,0.).r;
	col.b=textureLod(scene,uv-fringe,0.).b;
	vec3 ice=mix(vec3(.32,.54,1.),vec3(.94,.97,1.),.5+.5*radial.y);
	float glow=exp(-abs(edge)*7.);
	float crown=exp(-abs(edge-.018)*38.);
	float fine=exp(-abs(edge-.11-.013*flicker)*64.);
	col=mix(col,vec3(.026,.028,.098),.64*heat);
	col+=ice*(1.12*crown+.27*fine+.72*glow+.12*heat*(1.+flicker));
	col+=vec3(.68,.89,1.)*front;
	ALBEDO=col;
	ALPHA=opacity;
}
