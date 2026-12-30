shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 focus;
uniform int spell;
uniform float age;
uniform float strength;

float ink(float i){return fract(sin(i)*438.331);}
float band(float x, float w){return 1.-smoothstep(w,w+.003,abs(x));}
void fragment(){
	vec2 p=(SCREEN_UV-focus)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float h=ink(floor((a+3.142)*103.));
	float t=age;
	// Les noirs suivent les personnages, les façades et les débris en mouvement.
	vec3 tex=textureLod(scene,SCREEN_UV,0.).rgb;
	float l=dot(tex,vec3(.27,.58,.15));
	float dots=sin((p.x+p.y)*440.)*sin((p.x-p.y)*440.);
	float value=smoothstep(.35,.41,l+dots*.04);
	float start=.19+.12*h;
	float radius=.083+.08*t;
	float stroke=0.;
	float cut=0.;
	vec3 paper=vec3(1.,.98,.93);
	if(spell==12){
		// Grande cassure oblique, dents de la dernière contraction.
		float fissure=p.y+.33*p.x+.056*sin(p.x*24.+sin(p.x*45.));
		stroke=band(fissure,.02+.025*h)+band(fissure-.083,.003);
		cut=band(fissure,.006);
		paper=vec3(1.,.86,.79);
	}else if(spell==13){
		value=1.-value;
		float orbit=length(vec2(p.x,p.y*1.15));
		cut=1.-smoothstep(radius-.01,radius,orbit);
		stroke=band(orbit-radius,.008)+band(p.y+.17*p.x,.004);
		paper=vec3(.85,.96,1.);
	}else if(spell==14){
		// Cadran cassé du dernier retour.
		float hand=step(.73,fract(a*9.5493));
		stroke=band(r-.187,.004)+band(r-.22,.002)+hand*band(r-.206,.009);
		cut=band(p.x*.8-p.y,.009)*step(r,.2);
		paper=vec3(.78,1.,.96);
	}else if(spell==15){
		// Les deux paumes se rejoignent sur un trait vertical.
		float b=abs(p.x)-.05*abs(sin(p.y*18.));
		stroke=band(b,.033)+band(p.y,.008)+band(length(p*vec2(.88,1.8))-.18,.006);
		cut=band(b-.055,.008);
		paper=vec3(1.,.94,.67);
	}else if(spell==18){
		float scratch=p.x+p.y*.8+p.y*p.y*.46;
		float stripe=abs(fract(scratch*14.+.5)-.5);
		cut=step(abs(scratch),.12)*step(stripe,.33);
		stroke=step(abs(scratch),.12)*step(stripe,.13);
		paper=vec3(1.,.86,1.);
	}else{
		// Des arêtes radiales conservent les silhouettes des fragments.
		float q=ink(floor((a+3.142)*5.));
		radius=.12+.077*q+t*.113;
		stroke=band(r-radius,.013)+band(p.y,.006);
		cut=step(.70,q)*band(r-radius*.72,.023);
	}
	float fine=ink(floor((a+3.142)*293.));
	float rays=step(.55,h+fine*.38)*smoothstep(start+.12*fine,start+.22,r);
	float blast=(1.-smoothstep(.012,.111+h*.06,r))*(1.-t);
	float v=mix(value,1.-value,rays);
	v=mix(v,1.,clamp(stroke+blast,0.,1.));
	v=mix(v,0.,clamp(cut,0.,1.));
	COLOR=vec4(mix(vec3(.022,.016,.045),paper,v),strength*(1.-smoothstep(.39,1.,t)));
}
