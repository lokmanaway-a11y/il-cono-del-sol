shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float coverage : hint_range(0.,1.) = 1.;
void fragment() {
	// Un même pixel disparaît sur toutes les couches, y compris au niveau
	// d'une articulation. La trame reste fixe entre les images.
	float grain=fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	if (grain>=coverage) { discard; }
	vec3 n=normalize(NORMAL);
	float f=abs(dot(n,VIEW));
	float rim=1.-smoothstep(.0,.32,f);
	float sun=dot(n,normalize(vec3(-.25,.78,.62)));
	float shine=pow(max(0.,dot(reflect(-VIEW,n),normalize(vec3(.32,.68,.617)))),8.);
	float band=smoothstep(.72,.76,abs(reflect(-VIEW,n).y));
	vec3 tint=COLOR.rgb*mix(vec3(.54,.26,.065),vec3(1.,.98,.65),smoothstep(-.62,.45,sun));
	ALBEDO=tint+vec3(1.,.82,.31)*(rim*.67+shine*.62+band*.33)+vec3(.11,.058,.006);
}
