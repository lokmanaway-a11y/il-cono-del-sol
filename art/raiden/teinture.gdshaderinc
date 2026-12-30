// Les couleurs de sommet du costume sont linéaires. Les surfaces texturées
// du visage restent intactes, comme les teintes de peau des autres modèles.
uniform vec4 team_dye : source_color = vec4(0.);
vec3 costume_color(vec3 raw,vec3 base) {
	if(team_dye.a<.5) return base;
	float peak=max(max(raw.r,raw.g),raw.b);
	bool dyeable=(raw.r>raw.g*4.8 || raw.g>raw.r*1.6 || raw.b>raw.r*1.26 ||
		(raw.g>.53*raw.r && raw.b<.24*raw.g));
	if(dyeable && peak>.043) {
		return team_dye.rgb*max(max(base.r,base.g),base.b);
	}
	float fabric=1.-smoothstep(.017,.048,peak);
	return mix(base,team_dye.rgb*(.14+max(max(base.r,base.g),base.b)*.6),.74*fabric);
}
