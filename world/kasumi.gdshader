shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;

uniform sampler2D finish_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D contact : filter_linear_mipmap,repeat_disable;
uniform int surface_kind = 0; // 0 ville, 1 caisse, 2 balle, 3 métal, 4 carrosserie

varying vec3 site;
varying vec2 tile;
varying vec3 face;
varying float pane;
varying float paving;

float match_color(vec3 rgb,vec3 key){
	return 1.0-step(.012,length(rgb-key/255.));
}

void vertex(){
	site=VERTEX;
	face=abs(NORMAL);
	// Projection en espace objet pour que le grain suive les objets projetés.
	tile=face.y>.66?VERTEX.xz:vec2(face.z>.66?VERTEX.x:VERTEX.z,VERTEX.y);
	pane=0.;
	paving=0.;
	if (surface_kind==0) {
		pane=max(max(match_color(COLOR.rgb,vec3(66.,57.,80.)),match_color(COLOR.rgb,vec3(100.,82.,100.))),match_color(COLOR.rgb,vec3(69.,70.,100.)));
		paving=match_color(COLOR.rgb,vec3(134.,116.,122.))+match_color(COLOR.rgb,vec3(133.,116.,122.));
	}
	if(surface_kind==4)pane=match_color(COLOR.rgb,vec3(54.,52.,81.));
}

void fragment(){
	vec3 base=COLOR.rgb;
	vec4 grain=texture(finish_map,tile*.27)-.5;
	float stain=texture(finish_map,tile*.071).r-.5;
	float rim=1.-abs(dot(NORMAL,VIEW));
	vec3 glow=vec3(0.);
	if(surface_kind==0){
		float street=face.y*step(-.02,site.y)*(1.-step(.10,site.y));
		float ao=texture(contact,site.xz/52.+.5).r;
		float wear=grain.r*.097+grain.g*.143+stain*.065;
		float floor_ao=mix(1.,ao,street);
		float shadow=exp(-max(0.,site.y)*2.)*(1.-face.y)*.27;
		float weather=sin(tile.x*3.+grain.x*.5)*.009;
		base*=vec3(1.+wear+weather*(1.-face.y))+street*(grain.a*.55+grain.g*.17);
		base*=mix(vec3(.82,.87,.97),vec3(1.),smoothstep(.0,3.8,site.y)+street*.42);
		base*=floor_ao*(1.-shadow);
		if(paving>.5){
			vec2 joint=abs(fract(tile*1.6+.5)-.5);
			vec2 w=fwidth(tile)*1.6;
			vec2 lines=1.-smoothstep(vec2(.003),w+.009,joint);
			base*=1.-.23*max(lines.x,lines.y)*(1.-smoothstep(.04,.18,max(w.x,w.y)));
		}
		if(street>.5)glow+=vec3(.11,.055,.036)*pow(rim,5.)*max(0.,.61+stain)*floor_ao;
	} else if(surface_kind==1){
		vec2 timber=vec2(tile.x*.73,tile.y*2.7+.05*grain.r);
		float rings=texture(finish_map,timber).b-.5;
		base*=1.+.33*rings+.22*grain.r+.2*grain.g;
	} else {
		float sheen=smoothstep(.57,.89,rim);
		base*=.91+grain.g*.135+smoothstep(-.54,.56,site.y)*.13;
		glow=vec3(.1,.085,.076)*(sheen+smoothstep(.76,1.,face.y)*.3);
	}
	if (pane>.5) {
		// Réflexion stylisée en deux tons avec une bande de ciel et des reflets obliques.
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float offset=ray.x+ray.z;
		float skyline=.07+.17*sin(floor(offset*12.)*7.);
		float sky=smoothstep(skyline-.01,skyline+.01,ray.y);
		float band=fract((tile.x-.58*tile.y)*.39+.31*offset);
		float gleam=(smoothstep(.14,.155,band)-smoothstep(.21,.225,band))+.55*(smoothstep(.245,.26,band)-smoothstep(.27,.285,band));
		base*=.59;
		glow+=mix(vec3(.062,.063,.129),vec3(.224,.155,.191),sky)+vec3(1.,.79,.65)*(.16*gleam+.22*rim*rim);
	}
	ALBEDO=OUTPUT_IS_SRGB?base:pow(max(base,vec3(0.)),vec3(2.2));
	EMISSION=OUTPUT_IS_SRGB?glow:pow(glow,vec3(2.2));
	ROUGHNESS=1.;
}
