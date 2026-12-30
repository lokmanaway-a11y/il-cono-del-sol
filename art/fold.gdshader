shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength=0.;
uniform float phase=0.;
uniform bool erase=false;
void fragment() {
	vec2 p=SCREEN_UV-.5;
	float r=length(p);
	float side=sign(p.x+p.y*.47+sin(p.y*44.)*.009);
	vec2 uv=SCREEN_UV-p*strength*(.9-r)+vec2(.024,-.01)*side*strength;
	float line=1.-smoothstep(.0,.021,abs(p.x+p.y*.47+sin(p.y*44.)*.009));
	float streak=.0;
	if (erase) {
		// Un front vertical de verre liquide replie l'image, puis s'effile.
		float x=p.x-mix(.68,-.46,smoothstep(0.,1.,phase))+.068*sin(p.y*4.+phase*6.)+.012*sin(14.*p.y+phase*18.);
		float width=.17*(1.-.55*phase);
		float u=abs(x)/width;
		float glass=1.-smoothstep(.75,1.48,u);
		uv=SCREEN_UV+strength*(vec2(x*1.75,p.y*-.5)*glass-p*(.65-r)*.43);
		line=exp(-abs(u-.95)*42.)+exp(-abs(u-.73)*90.)*.8;
		streak=glass*(.43+.23*sin(19.*u+p.y*5.+phase*9.));
	}
	vec3 col=texture(screen,uv).rgb;
	col.r=texture(screen,uv+.032*p*strength).r;
	col.b=texture(screen,uv-.032*p*strength).b;
	col=mix(col,vec3(.01,.8,.56),streak*strength);
	col+=vec3(.45,1.55,1.26)*strength*(.08+line+streak*.32);
	COLOR=vec4(col,1.);
}
