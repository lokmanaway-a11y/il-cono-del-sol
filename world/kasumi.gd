extends Node3D
const Materials=preload("res://world/matieres.gd")
const G=preload("res://art/geometry.gd")
const JP=preload("res://art/Signs.otf")
var shutters
var wind=preload("res://world/wind.gd").new()
var g
var lit
var rng=RandomNumberGenerator.new()
var ground:StaticBody3D
var sun=DirectionalLight3D.new()
const INK="262337"
const TRIM="514458"
const WHITE="ffe2af"
const RED="ed3933"
const GOLD="ffaf42"
const GLASS="363451"
const SPOTS=[Vector3(0,.1,10),Vector3(0,.1,1),Vector3(-11,.1,-7),Vector3(12,.1,1),Vector3(-22,.1,9),Vector3(16,6.6,17),Vector3(15,4.4,-12),Vector3(-11,7.3,17),Vector3(-10,10.9,-22),Vector3(12,7.3,-22),Vector3(0,.1,21),Vector3(-12,3.8,4)]
const CRATES=[Vector3(3,.5,5),Vector3(-4,.5,-5),Vector3(-10,.5,-1),Vector3(15.85,.5,-3),Vector3(5,.5,21),Vector3(-3,.5,-22),Vector3(-21,.5,-12),Vector3(-23,.5,19),Vector3(13,3.8,13),Vector3(19,7,21),Vector3(15,4.8,-13),Vector3(22,.5,-5)]
const Prop = preload("res://sim/prop.gd")
# L’ordre est identique sur chaque client et reste fixe pendant la manche.
const PROPS = CRATES + [
	{"kind":Prop.Kind.BALL,"at":Vector3(-15.3,1.8,-8.)},
	{"kind":Prop.Kind.BALL,"at":Vector3(-6.9,.55,-2.4)},
	{"kind":Prop.Kind.BARREL,"at":Vector3(3.63,.65,2.1)},
	{"kind":Prop.Kind.BARREL,"at":Vector3(12.1,3.8,20.2)},
	{"kind":Prop.Kind.CAR,"at":Vector3(-3.85,.70,16)},
	{"kind":Prop.Kind.CAR,"at":Vector3(3.35,.70,-13.6)},
	{"kind":Prop.Kind.CAR,"at":Vector3(13.45,.70,15.8)},
	{"kind":Prop.Kind.CAR,"at":Vector3(18.5,3.94,14)}]
static func prop_kind(i:int) -> int:
	return PROPS[i].kind if i>=CRATES.size() and i<PROPS.size() else Prop.Kind.CRATE

const EDGE=26
const SIGNAL="ff4b32"

const DECOR="res://world/kasumi_static.scn"

func _ready():
	light()
	if ResourceLoader.exists(DECOR):
		var environment=load(DECOR).instantiate()
		ground=environment.get_node("Sol")
		Materials.city(environment)
		add_child(environment)
	else:
		construct()
		Materials.city(self)
	shutters=preload("res://world/shutters.gd").new()
	add_child(shutters)
	add_child(preload("res://world/fuji.gd").new())
	add_child(wind)
	add_child(preload("res://world/train.gd").new())

# Source du décor statique pour tools/bake_city.gd et secours si le cache manque.
func construct():
	g=G.new()
	lit=G.new()
	ground=StaticBody3D.new()
	ground.name="Sol"
	rng.seed=1804
	add_child(ground)
	block(Vector3(0,-1.5,0),Vector3(EDGE*2,3,EDGE*2),"524c61")
	# Les limites arrêtent aussi les objets, sans fournir de prise de parkour.
	var perimeter=StaticBody3D.new()
	perimeter.add_to_group("limites",true)
	add_child(perimeter)
	for axis in [Vector3.RIGHT,Vector3.BACK]:
		for side in [-1,1]:
			var fence=CollisionShape3D.new()
			fence.shape=BoxShape3D.new()
			fence.shape.size=Vector3(4,240,60) if axis==Vector3.RIGHT else Vector3(60,240,4)
			fence.position=axis*side*(EDGE+2)+Vector3.UP*100
			perimeter.add_child(fence)
	roads()
	building(-12,16,11,12,7.2,0)
	building(-22.4,22,5.6,6,10.8,1)
	building(-13,-22,17,7,10.8,2)
	building(12,-22,14,7,7.2,1)
	building(22.5,-21,5,9,14.4,0)
	building(-14,4.5,10,7,3.6,1)
	stairs(Vector3(-18.65,0,9),7.2,1)
	stairs(Vector3(20.65,0,-8),4.2,-1)
	store()
	court(perimeter)
	parking()
	runways()
	vending(Vector3(-7.3,0,9.3),RED)
	vending(Vector3(-8.65,0,9.3),"3867ac")
	vending(Vector3(18,0,-5.3),RED)
	for p in [Vector3(-23,0,7),Vector3(22,0,4),Vector3(23.6,0,-4.2),Vector3(4,0,24),Vector3(-23,0,-14),Vector3(24.35,0,-11.2)]:
		tree(p)
	for i in range(-24,25,4):
		for dir in [-1,1]:
			for side in [true,false]:
				var p=Vector3(i,0,dir*25) if side else Vector3(dir*25,0,i)
				g.box(p+Vector3.UP*.055,Vector3(3.5,.1,.22) if side else Vector3(.22,.1,3.5),GOLD)
				g.box(p+Vector3.UP*.4,Vector3(.13,.8,.13),INK)
				lit.box(p+Vector3.UP*.7,Vector3(.14,.08,.14),RED)
	for i in 115:
		var a=i*2.4
		var h=rng.randf_range(3,31)
		var p=Vector3(sin(a),0,cos(a))*rng.randf_range(46,102)
		if p.z < -30 and absf(p.x) < -p.z * .68:
			h = minf(h, 6. + absf(p.x) * .27)
		g.box(p+Vector3.UP*(h*.5-5),Vector3(rng.randf_range(6,14),h,rng.randf_range(7,14)),"675976")
		g.box(p+Vector3.UP*(h-5),Vector3(4,4,4),"645b77")
		if i%2==0:
			g.box(p+Vector3.UP*(h-2),Vector3(.12,5,.12),INK)
			lit.box(p+Vector3.UP*(h+.51),Vector3(.19,.21,.19),RED)
		for j in 3:
			g.box(p+Vector3(0,h-6.7-j*2.7,0),Vector3(10,.21,10),"594863")
	tower(Vector3(9,0,-65))
	g.st.index()
	lit.st.index()
	g.finish(self)
	lit.finish(self,false)
	g=null
	lit=null

# Les arêtes vermillon marquent les prises. Les tabliers gardent un passage en dessous.
func landing(x,z,w,d,h,open=false):
	var top=Vector3(x,h,z)
	var thick=.27 if open else h
	block(top-Vector3.UP*thick*.5,Vector3(w,thick,d),"998c91" if open else "998585")
	g.box(top,Vector3(w+.02,.035,d+.02),"ded0b8")
	for side in [-1,1]:
		g.box(top+Vector3(side*(w*.5-.11),-.15,0),Vector3(.23,.27,d+.04),INK)
		var edge=top+Vector3(0,-.074,side*d*.5)
		lit.box(edge,Vector3(w+.08,.18,.18),SIGNAL)
		g.box(edge+Vector3(.34*w,.02,0),Vector3(.2,.19,.19),WHITE)
		if open:
			var foot=top+Vector3(side*(w*.5-.2),0,0)
			# Les trois passerelles du terrain sont ancrées au mur du nord.
			# Des poteaux au sol y condamneraient la ruelle de 1,46 m.
			if x<0 and is_equal_approx(z-d*.5,-18.5):
				var fixing=foot+Vector3(0,-.96,-d*.5+.03)
				g.bar(fixing,foot+Vector3(0,-.23,d*.34),.125,TRIM)
				g.box(fixing,Vector3(.32,.44,.06),INK)
			# Les passerelles de l’avenue portent sur les façades extérieures.
			elif abs(foot.x)<5.2:
				g.bar(foot+Vector3(0,-.25,0),foot+Vector3(sign(x)*w*.67,-1.13,0),.145,TRIM)
			else:
				block(foot-Vector3.UP*h*.5,Vector3(.19,h,.19),TRIM)
				g.bar(foot+Vector3(0,-1.34,0),foot+Vector3(-side*.91,-.22,0),.13,TRIM)
				g.bar(foot+Vector3(0,-1.17,0),foot+Vector3(0,-.2,side*d*.44),.13,TRIM)
				g.box(foot-Vector3.UP*.43,Vector3(.31,.28,.31),"7c6670")
				g.box(foot-Vector3.UP*(h-.88),Vector3(.21,.56,.21),GOLD)
			g.box(edge-Vector3.UP*.26,Vector3(w,.28,.12),INK)
			for k in range(1,ceili(w*3)):
				g.box(edge+Vector3(-w*.5+k*.33,-.25,side*.075),Vector3(.11,.12,.02),"917478")
			lit.box(edge-Vector3.UP*.41,Vector3(w*.58,.04,.12),WHITE)
		else:
			g.box(edge-Vector3.UP*.24,Vector3(w,.11,.08),TRIM)
			for i in 4:g.box(edge+Vector3(-w*.26,-.59-.11*i,0),Vector3(.69,.055,.063),GLASS)
			g.box(edge+Vector3(w*.3,-.74,0),Vector3(.42,.52,.082),"716271")
			g.box(edge+Vector3(w*.3,-.6,0),Vector3(.2,.08,.088),GOLD)
	arrow(top+Vector3.UP*.036,0)

func arrow(p,angle):
	var axis=Vector3.FORWARD.rotated(Vector3.UP,angle)
	var side=axis.cross(Vector3.UP)
	for j in 2:
		var pos=p+axis*(.39*j-.17)
		for s in [-1,1]:lit.bar(pos+side*.53*s-axis*.18,pos+axis*.17,.095,SIGNAL,.025)

func runways():
	# Supérette (est), raccourci de l’avenue aux toits du nord.
	landing(8.4,4.55,3.5,3.1,1.9)
	landing(8.4,.4,3.5,4.4,3.8)
	arrow(Vector3(8.4,.053,7.64),0.)
	arrow(Vector3(13,4.24,-14.5),0.)
	landing(13,-15,4.8,2,6.05,true)
	landing(18.5,-17.5,2.8,2.,9.32,true)
	landing(22.14,-15.7,1.78,1.4,11.4,true)
	landing(24.1,-15.7,2.,1.4,13.4,true)
	# Cour d’école (ouest), bond de la galerie aux appartements.
	landing(-7.65,4.35,2.62,3.45,1.86)
	landing(-12.2,7.05,4.1,1.9,5.48,true)
	landing(-20.2,-14.7,3.4,2.8,1.95)
	landing(-20.2,-16.9,3.4,1.5,3.97,true)
	landing(-17.7,-17.8,3.2,1.4,6.01,true)
	landing(-14.35,-17.8,3.4,1.4,8.35,true)
	# Encorbellements décalés. La route et les tirs restent dégagés en dessous.
	landing(-3.04,15.2,6.95,2.6,7.2,true)
	landing(5.5,14.4,5.1,2.6,6.4,true)
	landing(12.5,6.1,4.4,2.7,5.55,true)
	landing(-3.45,-13.6,7.15,2.6,8.1,true)
	landing(5.5,-13.6,4.3,2.6,6.15,true)
	landing(-6.25,-17.75,3.1,1.5,9.4,true)
	landing(-16.1,20.8,2.,2.,9.2,true)
	for q in [Vector3(-4,7.24,15.2),Vector3(-4.2,8.14,-13.6)]:
		arrow(q,-PI*.5)
	for q in [Vector3(14,6.4,21),Vector3(-16,7.2,14),Vector3(16,7.2,-22),Vector3(-15,10.8,-21)]:
		var r=q+Vector3.UP*.53
		block(r,Vector3(2.2,1.06,1.44),"cec3ad")
		for i in 6:g.box(r+Vector3(0,.115*i-.29,.73),Vector3(1.81,.062,.032),TRIM)
		g.box(r+Vector3.UP*.55,Vector3(2.25,.05,1.49),INK)
	# Marques peintes sur le parking.
	for i in 4:
		g.box(Vector3(12+2*i,6.419,12.7),Vector3(.067,.016,4.8),WHITE)
	for i in range(0,20):
		var a=TAU*i/20
		g.bar(Vector3(15,6.43,17)+Vector3(cos(a),0,sin(a))*2.2,Vector3(15,6.43,17)+Vector3(cos(a+.32),0,sin(a+.32))*2.2,.11,WHITE)
	arrow(Vector3(15,6.5,17),PI*.5)

func light():
	var world=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://world/sunset.gdshader")
	env.sky.sky_material=mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bebdea")
	env.ambient_light_energy=.54
	env.fog_enabled=true
	env.fog_density=.0047
	env.fog_light_color=Color("ffb590")
	env.fog_light_energy=1.0
	env.fog_sky_affect=.07
	world.environment=env
	add_child(world)
	sun.rotation_degrees=Vector3(-29,159,0)
	sun.light_color=Color("ffce93")
	sun.light_energy=1.32
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=58
	sun.shadow_bias=.13
	sun.shadow_normal_bias=2.1
	sun.directional_shadow_split_1=.24
	sun.directional_shadow_blend_splits=true
	sun.shadow_opacity=.93
	add_child(sun)

func collide(p,s,body=ground):
	var cs=CollisionShape3D.new()
	cs.shape=BoxShape3D.new()
	cs.shape.size=s
	cs.position=p
	body.add_child(cs)

func block(p,s,c):
	g.box(p,s,c)
	collide(p,s)

# La même position et les mêmes dimensions pilotent le dessin et la collision.
func signboard(p:Vector3, size:Vector3, color, neon=false):
	(lit if neon else g).box(p,size,color)
	collide(p,size)
	var shape = ground.get_child(-1)
	shape.add_to_group("enseignes",true)

# La face des bandeaux reste tangible pour les tirs, sans auvent sur le trajet
# de la capsule. Les enseignes suspendues conservent leur volume indépendant.
func flush_sign(at:Vector3, normal:Vector3, width:float, height:float, color):
	var size=normal.abs()*.06 + normal.cross(Vector3.UP).abs()*width + Vector3.UP*height
	signboard(at-normal*.026,size,color)

func label(p,txt,scale_f,rot=0,col=WHITE):
	var l=Label3D.new()
	l.font=JP
	l.font_size=64
	l.outline_size=0
	l.modulate=Color(col)
	l.text=txt
	l.line_spacing=-16
	l.pixel_size=scale_f/64.
	l.rotation.y=rot
	l.position=p
	add_child(l)

func roads():
	for side in [1,-1]:
		for piece in [1,-1]:
			g.box(Vector3(side*5.9,.026,piece*16),Vector3(2.6,.05,20),"86747a")
			g.box(Vector3(side*16,.025,piece*5.5),Vector3(20,.05,2),"85747a")
			for j in 8:
				g.box(Vector3(side*5.9,.053,piece*(7+j*2.5)),Vector3(2.6,.008,.035),TRIM)
			for j in 7:
				g.box(Vector3(side*(j*.62+.48),.012,piece*4.5),Vector3(.36,.02,2),WHITE)
				g.box(Vector3(piece*6,.011,side*(j*.53+.37)),Vector3(2,.02,.28),WHITE)
		g.box(Vector3(side*4.38,.014,0),Vector3(.1,.02,52),WHITE)
		for j in 5:
			g.box(Vector3(0,.012,side*(8+4*j)),Vector3(.12,.02,2.4),GOLD)
	for i in 460:
		var p=Vector3(rng.randf_range(-25,25),.006,rng.randf_range(-25,25))
		g.box(p,Vector3(.08,.01,rng.randf_range(.1,2.8)),"5e5466" if i%2 else "484358")

func building(x,z,w,d,h,k):
	var base=Vector3(x,0,z)
	var wall=["bb896f","c5b29f","967987"][k]
	block(base+Vector3.UP*h/2,Vector3(w,h,d),wall)
	g.box(base+Vector3.UP*(h+.023),Vector3(w,.018,d),"a49189")
	var tiers=roundi(h/3.6)
	for i in tiers:
		var y=1.9+3.6*i
		g.box(base+Vector3.UP*(y+1.6),Vector3(w+.004,.20,d+.004),TRIM)
		for side in [1,-1]:
			for axis in 2:
				var count=int((w if !axis else d)/2.6)
				var normal=Vector3(0,0,side) if !axis else Vector3(side,0,0)
				var right=Vector3.RIGHT if !axis else Vector3.BACK
				var span=right*1.8
				for j in count:
					var v=base+normal*((d if !axis else w)*.5)+right*((j-(count-1)*.5)*2.55)+Vector3.UP*y
					# Façade plane. Montants et garde-corps restent des détails
					# graphiques à moins de 3 cm du plan de collision.
					g.box(v,span+Vector3.UP*1.63+normal.abs()*.012,INK)
					var glass=GOLD if rng.randf()<.12 else ["423950","645264","454664"][rng.randi()%3]
					var geom=lit if glass==GOLD else g
					geom.box(v+normal*.008,span*.92+Vector3.UP*1.42+normal.abs()*.008,glass)
					g.box(v+normal*.014,right*.07+Vector3.UP*1.52+normal.abs()*.008,TRIM)
					g.box(v+Vector3.UP*.8+normal*.012,span*1.12+Vector3.UP*.09+normal.abs()*.024,TRIM)
					if (i+k)%2==1:
						g.box(v-Vector3.UP*.92+normal*.01,span*1.14+Vector3.UP*.15+normal.abs()*.02,TRIM)
						for a in 3:g.box(v-Vector3.UP*(.88-a*.22)+normal*.023,span*1.1+Vector3.UP*.045+normal.abs()*.012,INK)
	for side in [-1,1]:
		var edge=base+Vector3(0,h+.012,side*(d*.5-.09))
		g.box(edge,Vector3(w,.06,.18),TRIM)
		g.box(base+Vector3(side*(w*.5-.09),h+.012,0),Vector3(.18,.06,d-.36),TRIM)
	var roof=base+Vector3(-w*.26,h,d*.22)
	block(roof+Vector3.UP*.6,Vector3(2.4,1.2,1.5),"938592")
	for i in 7:g.box(roof+Vector3(0,.28+.1*i,.77),Vector3(2,.05,.05),INK)
	g.box(roof+Vector3.UP*2.3,Vector3(.06,4,.06),INK)
	for i in 4:g.box(roof+Vector3.UP*(3.25+.3*i),Vector3(1.25,.04,.05),INK)
	var side=sign(-x)
	var p=base+Vector3(side*(w*.5+.66),h-2.27,sign(-z)*(d*.5-.3))
	if x < -22:p.z=24.68
	signboard(p,Vector3(1.24,4.25,.46),INK)
	lit.box(p,Vector3(1.09,4.09,.485),[RED,"3860a8","feaf36"][k])
	var txt=["電\n気\n商\n店","星\n空\n酒\n場","映\n画\n館"][k]
	for a in [1,-1]:label(p+Vector3(0,0,a*.269),txt,.74,0 if a==1 else PI)
	var normal=Vector3.BACK*sign(-z)
	var panel=base+normal*(d*.5)+Vector3.UP*minf(3.42,h-.36)
	flush_sign(panel,normal,w*.98,.68,[RED,"446986","bd4a3c"][k])
	label(panel+normal*.016+Vector3.UP*.03,["霞市  電気商店","夕暮  珈琲","ラーメン  一番"][k],.46,0 if z<0 else PI)

func stairs(p,height,side):
	var n=roundi(height/.24)
	var rise=height/n
	for j in n:
		var top=p+Vector3(0,(j+1)*rise,side*j*.45)
		g.box(top-Vector3.UP*.11,Vector3(2.36,.22,.46),"a79a99")
		g.box(top,Vector3(2.36,.04,.035),WHITE)
		if j%4==0:g.box(top+Vector3(sign(p.x)*1.13,.5,0),Vector3(.08,1,.08),TRIM)
	var end=p+Vector3(0,height,side*(n-1)*.45)
	# Une pente continue évite les secousses lorsque la capsule monte une volée.
	var ramp=CollisionShape3D.new()
	ramp.shape=BoxShape3D.new()
	ramp.shape.size=Vector3(2.36,.19,Vector2(n*.45,height).length())
	ramp.rotation.x=-side*atan2(height,n*.45)
	ramp.position=(p+end)*.5-Vector3.UP*.055
	ground.add_child(ramp)
	var offset=Vector3(sign(p.x)*1.13,1,0)
	g.bar(p+offset,end+offset,.08,RED)
	g.bar(p-Vector3.UP*.23,end-Vector3.UP*.23,.21,TRIM)

func store():
	var p=Vector3(13,0,-11)
	# Un passage traverse la supérette entre les deux cloisons cassables.
	for side in [-1,1]:
		block(p + Vector3(side*4.21,1.28,0),Vector3(4.58,2.56,10),"ede2c6")
		for bay in 5:
			var shelves=p+Vector3(side*1.93,0,1.8*bay-3.6)
			g.box(shelves+Vector3.UP*1.19,Vector3(.06,2.38,1.78),TRIM)
			for k in 4:
				g.box(shelves+Vector3.UP*(.33+.47*k),Vector3(.19,.07,1.78),WHITE)
				for m in 6:
					g.box(shelves+Vector3(-.06*side,.49+k*.47,.28*m-.7),Vector3(.13,.25,.19),[RED,GOLD,"479ca2","62985c"][posmod(k+m+bay,4)])
		for z in [-5.994,-16.006]:
			g.box(Vector3(13+side*2.,1.3,z),Vector3(.15,2.6,.042),INK)
	block(p+Vector3.UP*3.38,Vector3(13,1.64,10),"ede2c6")
	g.box(p+Vector3.UP*.021,Vector3(3.84,.034,10),"877b80")
	for k in 4:
		lit.box(p+Vector3(0,2.53,k*2.4-3.6),Vector3(1.05,.05,.22),WHITE)
		g.box(p+Vector3(0,.044,k*2.4-3.6),Vector3(3.83,.01,.04),TRIM)
	for i in [0,1,2,5,6,7]:
		var v=Vector3(7.28+i*1.42+(.48 if i>=5 else 0.),1.48,-5.995)
		g.box(v,Vector3(1.5,2.7,.01),GLASS)
		g.box(v+Vector3.UP*.82,Vector3(1.44,.07,.03),WHITE)
		for j in 3:g.box(v+Vector3.UP*(j*.15-.36),Vector3(1.5,.105,.03),[GOLD,WHITE,RED][j])
	flush_sign(Vector3(13,3.47,-6),Vector3.BACK,13.,1.3,RED)
	lit.box(Vector3(13,3.47,-5.992),Vector3(13.,.89,.008),WHITE)
	label(Vector3(13,3.48,-5.977),"カスミマート     24",.68,0,RED)
	for i in 3:flush_sign(Vector3(6.5,3.2+i*.27,-11),Vector3.LEFT,10.,.26,[RED,GOLD,RED][i])
	block(Vector3(9,4.8,-14),Vector3(3,1.2,2),TRIM)
	for i in 3:g.box(Vector3(9,4.8+i*.18,-12.97),Vector3(2.6,.065,.05),INK)

func parking():
	for c in [Vector3(13.5,0,10),Vector3(18.5,0,17)]:
		for side in [-1,1]:
			block(c+Vector3(side*2.03,1.28,0),Vector3(.22,2.56,.36),TRIM)
		block(c+Vector3.UP*2.70,Vector3(4.4,.28,.36),INK)
		lit.box(c+Vector3(0,2.7,.19),Vector3(3.6,.045,.02),GOLD)
	for h in [0,3.2]:
		for x in [11,16,21]:
			for z in [10,17,23]:
				block(Vector3(x,h+1.5,z),Vector3(.76,3,.76),"93889a")
				g.box(Vector3(x,h+1,z),Vector3(.79,.48,.79),GOLD)
				g.box(Vector3(x,h+1,z),Vector3(.8,.21,.8),INK)
		block(Vector3(16.25,h+3.02,16.5),Vector3(11.5,.36,15),"938390")
		for x in range(11,22,3):
			g.box(Vector3(x,h+.011,14),Vector3(.09,.02,5),WHITE)
			lit.box(Vector3(x,h+2.81,14),Vector3(.14,.05,2.1),WHITE)
		stairs(Vector3(23.15,h,9 if h==0 else 17),3.2,1)
		if h==0:block(Vector3(23.22,3.07,16.1),Vector3(2.4,.26,2.),TRIM)
		g.box(Vector3(16.25,h+3,9.),Vector3(11.5,.18,.004),RED)
	signboard(Vector3(10.43,4.3,10),Vector3(.3,1.8,1.8),"1c74af",true)
	flush_sign(Vector3(17,3.02,9),Vector3.FORWARD,4.5,.36,INK)
	label(Vector3(10.23,4.3,10),"P",1.3,-PI/2)
	label(Vector3(17,3.02,8.98),"霞市  駐車場",.31)

func court(perimeter:StaticBody3D):
	var p=Vector3(-15.4,.021,-9)
	g.box(p,Vector3(16,.035,16),"527873")
	g.box(p,Vector3(15,.04,14),"ac6551")
	for i in 2:
		var s=1-i*2
		g.box(p+Vector3(0,.026,7*s),Vector3(15,.02,.1),WHITE)
		g.box(p+Vector3(7.5*s,.026,0),Vector3(.1,.02,14),WHITE)
		var post=p+Vector3(6.7*s,0,0)
		block(post+Vector3.UP*1.6,Vector3(.17,3.2,.17),INK)
		signboard(post+Vector3(-.2*s,3.2,0),Vector3(.12,1.14,1.89),WHITE)
		g.box(post+Vector3(-.28*s,3.2,0),Vector3(.05,.52,.67),RED)
		g.box(post+Vector3(-.32*s,3.2,0),Vector3(.05,.43,.58),WHITE)
		for j in 18:
			var a=TAU*j/18
			var b=TAU*(j+1)/18
			g.bar(post+Vector3(-.61*s+.28*sin(a),2.95,.28*cos(a)),post+Vector3(-.61*s+.28*sin(b),2.95,.28*cos(b)),.052,RED)
		g.box(p+Vector3(5.5*s,.03,0),Vector3(4,.02,3.1),"488484")
	g.box(p+Vector3.UP*.034,Vector3(.085,.01,14),WHITE)
	for i in 40:
		g.bar(p+Vector3.UP*.04+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/40)*1.8,p+Vector3.UP*.04+Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/40)*1.8,.075,WHITE)
	var fence_height=1.4
	var center=p+Vector3(0,fence_height*.5,-8)
	for j in 9:
		g.box(center+Vector3.RIGHT*(j*2-8),Vector3(.08,fence_height,.08),INK)
	for j in 5:
		g.box(p+Vector3(0,fence_height*(j+1)/5.-.02,-8),Vector3(16,.035,.035),TRIM)
	# Comme les limites, le grillage n’offre aucune prise. Sinon la commande
	# de saut lance une escalade trop courte pour franchir les barreaux.
	collide(center,Vector3(16,fence_height,.08),perimeter)

static func car_model(parent,c):
	var mesh=G.new()
	var p=Vector3.DOWN*.68
	mesh.box(p+Vector3.UP*.55,Vector3(1.86,.66,4),c)
	mesh.box(p+Vector3(0,1.06,.22),Vector3(1.68,.56,2.24),GLASS)
	mesh.box(p+Vector3(0,1.38,.22),Vector3(1.77,.12,2.34),c)
	for s in [-1,1]:
		mesh.box(p+Vector3(0,.42,s*2),Vector3(1.76,.17,.12),INK)
		mesh.box(p+Vector3(0,.58,s*2),Vector3(.49,.22,.07),WHITE)
		mesh.box(p+Vector3(.84*s,1.06,.2),Vector3(.07,.55,.09),c)
		for t in [-1,1]:
			var v=p+Vector3(.88*s,.32,t*1.32)
			mesh.taper(v-Vector3.RIGHT*.15,v+Vector3.RIGHT*.15,.35,.35,INK,1,10)
			mesh.taper(v-Vector3.RIGHT*.16,v+Vector3.RIGHT*.16,.18,.18,"a299a6")
			mesh.box(p+Vector3(.63*s,.68,t*2),Vector3(.46,.22,.05),WHITE if t<0 else RED)

	var model=mesh.finish(parent)
	model.visible=false
	return model

func vending(p,c):
	block(p+Vector3.UP*1.1,Vector3(1.31,2.2,.83),c)
	lit.box(p+Vector3(0,1.53,.424),Vector3(1.18,.92,.04),WHITE)
	g.box(p+Vector3(0,.4,.42),Vector3(.9,.24,.05),INK)
	g.box(p+Vector3(.41,.84,.42),Vector3(.28,.29,.05),TRIM)
	for row in 3:
		for i in 8:
			g.box(p+Vector3((i-3.5)*.138,1.24+.29*row,.46),Vector3(.094,.19,.075),[GLASS,RED,"49a3b4",GOLD][(i+row*3)%4])
		g.box(p+Vector3(0,1.11+.29*row,.46),Vector3(1.2,.04,.055),TRIM)
	label(p+Vector3(-.2,.8,.44),"夕暮",.25)

func tree(p):
	block(p+Vector3.UP*1.8,Vector3(.4,3.6,.4),INK)
	var crown=G.new()
	var offset=p+Vector3.UP*4.2
	for j in 8:
		var v=p+Vector3(rng.randf_range(-1.6,1.6),rng.randf_range(3.2,5.25),rng.randf_range(-1.6,1.6))
		crown.bar(p+Vector3.UP*2-offset,v-offset,.15,INK)
		v-=offset
		var c=["e46865","ffad86","dc616d","f69381"][j%4]
		crown.taper(v-Vector3.UP*.74,v+Vector3.UP*.47,1.28,1.64,c)
		crown.taper(v+Vector3.UP*.47,v+Vector3.UP*1.1,1.64,.52,c)
	var leaves=crown.finish(self)
	leaves.position=offset
	leaves.material_override=ShaderMaterial.new()
	leaves.material_override.shader=preload("res://world/foliage.gdshader")
	for j in 42:
		g.box(p+Vector3(rng.randf_range(-3,3),.015,rng.randf_range(-3,3)),Vector3(.14,.02,.09),"ee847b")

func tower(p):
	for j in 4:
		var d=Vector3(1,0,1).rotated(Vector3.UP,j*PI*.5)
		var f=d.rotated(Vector3.UP,PI*.5)
		for i in 10:
			var c=RED if i%2==0 else WHITE
			var a=p+Vector3.UP*i*3.3+d*(5-i*.45)
			var b=p+Vector3.UP*(i+1)*3.3+d*(5-(i+1)*.45)
			g.bar(a,b,.31,c)
			g.bar(a,b+(f-d)*(5-(i+1)*.45),.16,c)
			g.bar(a,a+(f-d)*(5-i*.45),.19,c)
	g.box(p+Vector3.UP*24,Vector3(7,2,7),INK)
	lit.box(p+Vector3.UP*25,Vector3(7,.5,7),GOLD)
	g.box(p+Vector3.UP*36,Vector3(.46,9,.46),RED)
