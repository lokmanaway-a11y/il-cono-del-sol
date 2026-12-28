shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength=0.;
void fragment() {
	vec2 p=SCREEN_UV-.5;
	float r=length(p);
	float side=sign(p.x+p.y*.47+sin(p.y*44.)*.009);
	vec2 uv=SCREEN_UV-p*strength*(.9-r)+vec2(.024,-.01)*side*strength;
	vec3 col=texture(screen,uv).rgb;
	col.r=texture(screen,uv+.032*p*strength).r;
	col.b=texture(screen,uv-.032*p*strength).b;
	col+=vec3(.35,1.,.96)*strength*(.12+smoothstep(.021,.0,abs(p.x+p.y*.47+sin(p.y*44.)*.009)));
	COLOR=vec4(col,1.);
}
