extends Node3D
const G=preload("res://art/geometry.gd")
const JP=preload("res://art/Signs.otf")
var g=G.new()
var lit=G.new()
var rng=RandomNumberGenerator.new()
var ground=StaticBody3D.new()
var sun=DirectionalLight3D.new()
const INK="262337"
const TRIM="514458"
const WHITE="ffe2af"
const RED="ed3933"
const GOLD="ffaf42"
const GLASS="363451"
const SPOTS=[Vector3(0,.1,10),Vector3(0,.1,1),Vector3(-11,.1,-7),Vector3(9,.1,0),Vector3(-25,.1,12),Vector3(19,6.6,17),Vector3(15,4.4,-12),Vector3(-12,7.3,20),Vector3(-5,.1,-26),Vector3(33,.1,-12),Vector3(0,.1,29),Vector3(-24.6,.1,-23)]
const CRATES=[Vector3(3,.5,5),Vector3(-4,.5,-5),Vector3(-10,.5,4),Vector3(10,.5,-4),Vector3(5,.5,24),Vector3(-6,.5,-22),Vector3(-21,.5,-12),Vector3(-27,.5,18),Vector3(13,3.8,14),Vector3(24,7,22),Vector3(15,4.8,-13),Vector3(28,.5,-7)]
func _ready():
	rng.seed=1804
	add_child(ground)
	light()
	block(Vector3(0,-1.5,0),Vector3(72,3,72),"524c61")
	roads()
	building(-12,18,11,16,7.2,0)
	building(-26,25,11,11,10.8,1)
	building(-15,-25,17,10,10.8,2)
	building(13,-26,13,11,7.2,1)
	building(28,-24,8,14,14.4,0)
	building(28,-7,7,10,7.2,2)
	building(-30,-9,6,16,7.2,1)
	stairs(Vector3(-18.65,0,10),7.2,1)
	stairs(Vector3(20.65,0,-8),4.2,-1)
	store()
	court()
	parking()
	for x in [-1,1]:
		for z in [-28,-12,6,24]:
			pole(x*5.45,z,18 if z<20 else 10)
	car(Vector3(-3.85,0,16),"b74b4d")
	car(Vector3(3.8,0,-17),"ede2bf")
	car(Vector3(13,0,15),"536887")
	car(Vector3(22,3.2,19),"d89946")
	vending(Vector3(-7,0,9.3),RED)
	vending(Vector3(-8.35,0,9.3),"3867ac")
	vending(Vector3(19,0,-5.3),RED)
	for p in [Vector3(-21,0,9),Vector3(-26,0,7),Vector3(29,0,4),Vector3(32,0,-30),Vector3(5,0,32),Vector3(-28,0,-25),Vector3(-26,0,-20)]:
		tree(p)
	for i in range(-32,35,4):
		for dir in [-1,1]:
			for side in [true,false]:
				var p=Vector3(i,0,dir*35) if side else Vector3(dir*35,0,i)
				g.box(p+Vector3.UP*.055,Vector3(3.5,.1,.22) if side else Vector3(.22,.1,3.5),GOLD)
				g.box(p+Vector3.UP*.4,Vector3(.13,.8,.13),INK)
				lit.box(p+Vector3.UP*.7,Vector3(.14,.08,.14),RED)
	for i in 115:
		var a=i*2.4
		var h=rng.randf_range(3,31)
		var p=Vector3(sin(a),0,cos(a))*rng.randf_range(62,107)
		g.box(p+Vector3.UP*(h*.5-5),Vector3(rng.randf_range(6,14),h,rng.randf_range(7,14)),"675976")
		g.box(p+Vector3.UP*(h-5),Vector3(4,4,4),"645b77")
	tower(Vector3(9,0,-65))
	g.finish(self)
	lit.finish(self,false)
	g=null
	lit=null

func light():
	var world=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://world/sunset.gdshader")
	env.sky.sky_material=mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c4b8ea")
	env.ambient_light_energy=.56
	env.fog_enabled=true
	env.fog_density=.007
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
	sun.shadow_bias=.06
	add_child(sun)

func collide(p,s):
	var cs=CollisionShape3D.new()
	cs.shape=BoxShape3D.new()
	cs.shape.size=s
	cs.position=p
	ground.add_child(cs)

func block(p,s,c):
	g.box(p,s,c)
	collide(p,s)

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
			g.box(Vector3(side*5.9,.026,piece*21),Vector3(2.6,.05,30),"86747a")
			g.box(Vector3(side*21,.025,piece*5.5),Vector3(30,.05,2),"85747a")
			for j in 12:
				g.box(Vector3(side*5.9,.053,piece*(7+j*2.5)),Vector3(2.6,.008,.035),TRIM)
			for j in 7:
				g.box(Vector3(side*(j*.62+.48),.012,piece*4.5),Vector3(.36,.02,2),WHITE)
				g.box(Vector3(piece*6,.011,side*(j*.53+.37)),Vector3(2,.02,.28),WHITE)
		g.box(Vector3(side*4.38,.014,0),Vector3(.1,.02,72),WHITE)
		for j in 7:
			g.box(Vector3(0,.012,side*(8+4*j)),Vector3(.12,.02,2.4),GOLD)
	for i in 460:
		var p=Vector3(rng.randf_range(-35,35),.006,rng.randf_range(-35,35))
		g.box(p,Vector3(.08,.01,rng.randf_range(.1,2.8)),"5e5466" if i%2 else "484358")

func building(x,z,w,d,h,k):
	var base=Vector3(x,0,z)
	var wall=["bb896f","c5b29f","967987"][k]
	block(base+Vector3.UP*h/2,Vector3(w,h,d),wall)
	var tiers=roundi(h/3.6)
	for i in tiers:
		var y=1.9+3.6*i
		g.box(base+Vector3.UP*(y+1.6),Vector3(w+.36,.22,d+.36),TRIM)
		for side in [1,-1]:
			for axis in 2:
				var count=int((w if !axis else d)/2.6)
				var normal=Vector3(0,0,side) if !axis else Vector3(side,0,0)
				var right=Vector3.RIGHT if !axis else Vector3.BACK
				var span=right*1.8
				for j in count:
					var v=base+normal*((d if !axis else w)*.5+.035)+right*((j-(count-1)*.5)*2.55)+Vector3.UP*y
					g.box(v,span+Vector3.UP*1.63+normal.abs()*.07,INK)
					var glass=GOLD if rng.randf()<.12 else ["423950","645264","454664"][rng.randi()%3]
					var geom=lit if glass==GOLD else g
					geom.box(v+normal*.049,span*.92+Vector3.UP*1.42+normal.abs()*.04,glass)
					g.box(v+normal*.09,right*.07+Vector3.UP*1.52+normal.abs()*.045,TRIM)
					g.box(v+Vector3.UP*.8+normal*.14,span*1.12+Vector3.UP*.09+normal.abs()*.46,TRIM)
					if (i+k)%2==1:
						g.box(v-Vector3.UP*.92+normal*.13,span*1.14+Vector3.UP*.15+normal.abs()*.5,wall)
						for a in 3:g.box(v-Vector3.UP*(.88-a*.22)+normal*.36,span*1.1+Vector3.UP*.045+normal.abs()*.05,INK)
	for side in [-1,1]:
		var edge=base+Vector3(0,h+.1,side*d/2)
		g.box(edge,Vector3(w,.24,.22),TRIM)
		g.box(base+Vector3(side*w/2,h+.1,0),Vector3(.22,.24,d),TRIM)
	var roof=base+Vector3(-w*.26,h,d*.22)
	block(roof+Vector3.UP*.6,Vector3(2.4,1.2,1.5),"938592")
	for i in 7:g.box(roof+Vector3(0,.28+.1*i,.77),Vector3(2,.05,.05),INK)
	g.box(roof+Vector3.UP*2.3,Vector3(.06,4,.06),INK)
	for i in 4:g.box(roof+Vector3.UP*(3.25+.3*i),Vector3(1.25,.04,.05),INK)
	var side=sign(-x)
	var p=base+Vector3(side*(w*.5+.66),h-2.27,sign(-z)*(d*.5-.3))
	g.box(p,Vector3(1.24,4.25,.44),INK)
	lit.box(p,Vector3(1.09,4.09,.46),[RED,"3860a8","feaf36"][k])
	var txt=["電\n気\n商\n店","星\n空\n酒\n場","映\n画\n館"][k]
	for a in [1,-1]:label(p+Vector3(0,0,a*.25),txt,.74,0 if a==1 else PI)
	g.box(base+Vector3(0,3.42,sign(-z)*(d/2+.24)),Vector3(w*.98,.68,.48),[RED,"446986","bd4a3c"][k])
	label(base+Vector3(0,3.45,sign(-z)*(d/2+.5)),["霞市  電気商店","夕暮  珈琲","ラーメン  一番"][k],.46,0 if z<0 else PI)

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
	block(p+Vector3.UP*2.1,Vector3(13,4.2,10),"ede2c6")
	for i in 8:
		var v=Vector3(7.5+i*1.57,1.48,-5.95)
		g.box(v,Vector3(1.5,2.7,.1),GLASS)
		g.box(v+Vector3.UP*.82,Vector3(1.44,.07,.17),WHITE)
		for j in 3:g.box(v+Vector3.UP*(j*.15-.36),Vector3(1.5,.105,.15),[GOLD,WHITE,RED][j])
	g.box(Vector3(13,3.47,-5.75),Vector3(13.45,1.3,.51),RED)
	lit.box(Vector3(13,3.47,-5.48),Vector3(13.45,.89,.06),WHITE)
	label(Vector3(13,3.48,-5.43),"カスミマート     24",.68,0,RED)
	for i in 3:g.box(Vector3(6.42,3.2+i*.27,-11),Vector3(.24,.26,10),[RED,GOLD,RED][i])
	block(Vector3(9,4.8,-14),Vector3(3,1.2,2),TRIM)
	for i in 3:g.box(Vector3(9,4.8+i*.18,-12.97),Vector3(2.6,.065,.05),INK)

func parking():
	for h in [0,3.2]:
		for x in [9,18,26]:
			for z in [10,20,28]:
				block(Vector3(x,h+1.5,z),Vector3(.76,3,.76),"93889a")
				g.box(Vector3(x,h+1,z),Vector3(.79,.48,.79),GOLD)
				g.box(Vector3(x,h+1,z),Vector3(.8,.21,.8),INK)
		block(Vector3(17.5,h+3.02,19),Vector3(19,.36,20),"938390")
		for x in range(10,26,3):
			g.box(Vector3(x,h+.011,14),Vector3(.09,.02,5),WHITE)
			lit.box(Vector3(x,h+2.81,14),Vector3(.14,.05,2.1),WHITE)
		stairs(Vector3(28.15,h,10 if h==0 else 21),3.2,1)
		if h==0:block(Vector3(28.25,3.07,18.55),Vector3(2.5,.26,5.8),TRIM)
		g.box(Vector3(17.5,h+3,8.94),Vector3(19,.18,.16),RED)
	lit.box(Vector3(8,4.3,10),Vector3(.3,1.8,1.8),"1c74af")
	label(Vector3(7.82,4.3,10),"P",1.3,-PI/2)
	label(Vector3(17,2.99,8.84),"霞市  駐車場",.35)

func court():
	var p=Vector3(-16,.021,-9)
	g.box(p,Vector3(16,.035,16),"527873")
	g.box(p,Vector3(15,.04,14),"ac6551")
	for i in 2:
		var s=1-i*2
		g.box(p+Vector3(0,.026,7*s),Vector3(15,.02,.1),WHITE)
		g.box(p+Vector3(7.5*s,.026,0),Vector3(.1,.02,14),WHITE)
		var post=p+Vector3(6.7*s,0,0)
		block(post+Vector3.UP*1.6,Vector3(.17,3.2,.17),INK)
		g.box(post+Vector3(-.2*s,3.2,0),Vector3(.12,1.14,1.89),WHITE)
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
	for j in 9:
		g.box(p+Vector3(j*2-8,1.4,-8),Vector3(.08,2.8,.08),INK)
	for j in 10:g.box(p+Vector3(0,.3*j,-8),Vector3(16,.035,.035),TRIM)
	collide(p+Vector3(0,1.4,-8),Vector3(16,2.8,.08))

func car(p,c):
	collide(p+Vector3.UP*.68,Vector3(1.86,1.33,4))
	g.box(p+Vector3.UP*.55,Vector3(1.86,.66,4),c)
	g.box(p+Vector3(0,1.06,.22),Vector3(1.68,.56,2.24),GLASS)
	g.box(p+Vector3(0,1.38,.22),Vector3(1.77,.12,2.34),c)
	for s in [-1,1]:
		g.box(p+Vector3(0,.42,s*2),Vector3(1.76,.17,.12),INK)
		g.box(p+Vector3(0,.58,s*2),Vector3(.49,.22,.07),WHITE)
		g.box(p+Vector3(.84*s,1.06,.2),Vector3(.07,.55,.09),c)
		for t in [-1,1]:
			var v=p+Vector3(.88*s,.32,t*1.32)
			g.taper(v-Vector3.RIGHT*.15,v+Vector3.RIGHT*.15,.35,.35,INK,1,10)
			g.taper(v-Vector3.RIGHT*.16,v+Vector3.RIGHT*.16,.18,.18,"a299a6")
			lit.box(p+Vector3(.63*s,.68,t*2),Vector3(.46,.22,.05),WHITE if t<0 else RED)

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

func pole(x,z,span):
	var p=Vector3(x,0,z)
	block(p+Vector3.UP*4.85,Vector3(.23,9.7,.23),INK)
	g.box(p+Vector3.UP*1.5,Vector3(.24,.8,.24),GOLD)
	for i in 4:g.box(p+Vector3.UP*(1.15+.2*i),Vector3(.25,.095,.25),INK)
	for i in 2:
		g.box(p+Vector3.UP*(9.4-i*1.2),Vector3(2.4,.11,.15),INK)
		for j in [-1,0,1]:
			var q=p+Vector3(j*.94,9.65-i*1.2,0)
			g.box(q-Vector3.UP*.12,Vector3(.12,.28,.12),TRIM)
			for k in 9:
				var a=k/9.
				var b=(k+1)/9.
				g.bar(q+Vector3(0,-.8*sin(a*PI),a*span),q+Vector3(0,-.8*sin(b*PI),b*span),.038,INK)
	g.box(p+Vector3(.35,7.26,0),Vector3(.55,1.24,.65),TRIM)
	g.bar(p+Vector3.UP*5.7,p+Vector3(-sign(x)*1.36,6.32,0),.09,INK)
	lit.box(p+Vector3(-sign(x)*1.4,6.3,0),Vector3(.9,.13,.32),WHITE)

func tree(p):
	block(p+Vector3.UP*1.8,Vector3(.4,3.6,.4),INK)
	for j in 8:
		var v=p+Vector3(rng.randf_range(-1.6,1.6),rng.randf_range(3.2,5.25),rng.randf_range(-1.6,1.6))
		g.bar(p+Vector3.UP*2,v,.15,INK)
		var c=["e46865","ffad86","dc616d","f69381"][j%4]
		g.taper(v-Vector3.UP*.74,v+Vector3.UP*.47,1.28,1.64,c)
		g.taper(v+Vector3.UP*.47,v+Vector3.UP*1.1,1.64,.52,c)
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
