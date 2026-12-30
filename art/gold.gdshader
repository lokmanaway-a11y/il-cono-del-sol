shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() {
	vec3 n=normalize(NORMAL);
	float f=abs(dot(n,VIEW));
	float rim=1.-smoothstep(.0,.32,f);
	float sun=dot(n,normalize(vec3(-.25,.78,.62)));
	float shine=pow(max(0.,dot(reflect(-VIEW,n),normalize(vec3(.32,.68,.617)))),8.);
	float band=smoothstep(.72,.76,abs(reflect(-VIEW,n).y));
	vec3 tint=COLOR.rgb*mix(vec3(.54,.26,.065),vec3(1.,.98,.65),smoothstep(-.62,.45,sun));
	ALBEDO=tint+vec3(1.,.82,.31)*(rim*.67+shine*.62+band*.33)+vec3(.11,.058,.006);
}
