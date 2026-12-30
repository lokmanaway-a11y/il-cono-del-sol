shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength=0.;
// Permutation seule. La déchirure d’Effacement est un volume de la scène.
void fragment() {
	vec2 p=SCREEN_UV-.5;
	float r=length(p);
	float side=sign(p.x+p.y*.47+sin(p.y*44.)*.009);
	vec2 uv=SCREEN_UV-p*strength*(.9-r)+vec2(.024,-.01)*side*strength;
	float line=1.-smoothstep(.0,.021,abs(p.x+p.y*.47+sin(p.y*44.)*.009));
	vec3 col=texture(screen,uv).rgb;
	col.r=texture(screen,uv+.032*p*strength).r;
	col.b=texture(screen,uv-.032*p*strength).b;
	col+=vec3(.45,1.55,1.26)*strength*(.08+line);
	COLOR=vec4(col,1.);
}
