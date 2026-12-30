extends RefCounted
# Patrons en mètres, dans le repère des articulations de parkour. Les broderies,
# laque et reliefs sont regroupés dans le même maillage que leur pièce porteuse.
const Geometry=preload("res://art/geometry.gd")
const INK="151527"
const GOLD="f2bf75"
const IVORY="fff0ce"
const CLOTH=["292c4b","183346","71332c","47305c"]
const FOLD=["474c74","31596b","ad4730","764674"]
const CORD=["d3343b","36c9bf","ffb935","ef749c"]
const GLAZE=["ede8e4","263446","f2a735","fbe3d3"]
const PAINT=["972338","68eadf","411e31","cd507d"]
const EYES=["67eafa","77f9db","ffdc6a","ffa7df"]
static var library:Dictionary={}
static var lacquer:ShaderMaterial
var g
var k:int
var ink
var fold
var cord
var porcelain
var paint

func patterns(index:int)->Array:
	if library.has(index):return library[index]
	k=index
	ink=CLOTH[k]
	fold=FOLD[k]
	cord=CORD[k]
	porcelain=GLAZE[k]
	paint=PAINT[k]
	if lacquer==null:
		lacquer=ShaderMaterial.new()
		lacquer.shader=preload("res://art/vestments.gdshader")
	var meshes=[]
	for part in 15:
		g=Geometry.new()
		g.smooth_skin=true
		var side=1 if part%2 else -1
		match part:
			0:jacket()
			1:mask()
			2,3:sleeve(side)
			4,5:trouser(side)
			6,7:glove(side)
			8,9:gaiter(side)
			10,11:tabi(side)
			12,13:ribbon(side)
			14:veil()
		g.st.index()
		meshes.append(g.st.commit())
	library[k]=meshes
	return meshes

# Anneaux du vêtement. La profondeur et la largeur varient séparément.
func cut(rows:Array):
	for i in range(1,rows.size()):
		var low=rows[i-1]
		var high=rows[i]
		var first=i==1
		var last=i==rows.size()-1
		for j in 16:
			var a=TAU*j/16.
			var b=TAU*(j+1)/16.
			var u=Vector3(cos(a),0,sin(a))
			var v=Vector3(cos(b),0,sin(b))
			var p=Vector3(0,low[0],0)
			var q=Vector3(0,high[0],0)
			var r0=Vector3(low[1],1,low[2])
			var r1=Vector3(high[1],1,high[2])
			var vertices=[p+u*r0,p+v*r0,q+v*r1,q+u*r1]
			var slope=(low[1]-high[1])/(high[0]-low[0])
			g.st.set_color(Color(high[3]))
			for n in [0,1,2,0,2,3]:
				var normal=(u if n==0 or n==3 else v)/r0*low[1]
				g.st.set_normal((normal+Vector3.UP*slope).normalized())
				g.st.add_vertex(vertices[n])
			if first:g.triangle(p,vertices[1],vertices[0],high[3])
			if last:g.triangle(q,vertices[3],vertices[2],high[3])

# Plaque à arête centrale. Les pointes dessinent le pelage et les plumes.
func facet(center,outline,c):
	for i in outline.size():g.triangle(center,outline[i-1],outline[i],c)

func jewel(at,w,h,c,back=false):
	var sign_z=1 if back else -1
	facet(at+Vector3.BACK*sign_z*w*.5,[at+Vector3.UP*h,at+Vector3.RIGHT*w,at+Vector3.DOWN*h,at+Vector3.LEFT*w],c)

func bead(at,r,c):
	g.taper(at-Vector3.UP*r,at, r*.45,r,c,1.,6)
	g.taper(at,at+Vector3.UP*r,r,r*.45,c,1.,6)

func jacket():
	var half=[.216,.223,.238,.201][k]
	cut([[-.327,.218,.153],[-.278,.207,.143,INK],[-.18,.164,.115,ink],
		[-.102,.157,.115,fold],[.055,half-.02,.154,ink],[.158,half,.16,ink],
		[.209,half-.008,.137,fold],[.265,.116,.087,ink],[.36,.071,.07,INK]])
	# Col croisé et passepoil du revers.
	for side in [-1,1]:
		var shoulder=Vector3(side*.142,.235,-.083)
		var sternum=Vector3(-.007,.106,-.168)
		var low=Vector3(-side*.147,-.137,-.09)
		g.bar(shoulder,sternum,.054,INK,.029)
		g.bar(sternum,low,.039,fold,.022)
		g.bar(shoulder+Vector3(0,.01,-.018),sternum+Vector3(0,.01,-.018),.012,cord)
		g.bar(sternum+Vector3.FORWARD*.013,low+Vector3.FORWARD*.014,.008,GOLD)
	jewel(Vector3(0,.109,-.193),.026,.03,GOLD)
	cut([[.22,.16,.13],[.248,.166,.134,INK],[.276,.142,.118,cord],[.305,.131,.113,ink]])
	cut([[-.211,.193,.145],[-.19,.194,.145,GOLD],[-.085,.17,.13,INK],[-.074,.167,.127,cord]])
	for j in 2:
		var low=-.172+.046*j
		var r=.197-.009*j
		for i in 32:
			var a=TAU*i/32.
			var b=TAU*(i+1)/32.
			g.taper(Vector3(cos(a)*r,low+.009*sin(2*a),sin(a)*r*.76),
				Vector3(cos(b)*r,low+.009*sin(2*b),sin(b)*r*.76),.018,.018,cord if i%2 else paint if k!=2 else GOLD,1.,5,false)
	jewel(Vector3(0,-.152,-.167),.062,.081,GOLD)
	jewel(Vector3(0,-.149,-.194),.037,.049,porcelain)
	for side in [-1,1]:
		g.taper(Vector3(0,-.142,.166),Vector3(side*.111,-.12,.185),.024,.045,cord,.57,6)
		bead(Vector3(side*.111,-.12,.185),.026,GOLD)
	# Le mon de dos reste lisible de loin avec sa rosace propre à chaque tenue.
	var at=Vector3(0,.08,.168)
	for j in 24:
		var a=TAU*j/24.
		var b=TAU*(j+1)/24.
		g.bar(at+Vector3(cos(a),sin(a),0)*.112,at+Vector3(cos(b),sin(b),0)*.112,.01,GOLD if k==2 else cord)
	for j in [3,4,8,5][k]:
		var angle=TAU*j/[3,4,8,5][k]
		var ray=Vector3.UP.rotated(Vector3.BACK,angle)
		var tangent=Vector3.RIGHT.rotated(Vector3.BACK,angle)
		var arm=at+ray*.048
		facet(arm+Vector3.BACK*.015,[at+ray*.016,arm+tangent*.026,at+ray*.095,arm-tangent*.026],IVORY if k!=1 else cord)
	bead(at,.019,GOLD)
	if k==1:
		for side in [-1,1]:
			for j in 5:
				var p=Vector3(side*(.174+.022*j),.203-.042*j,.108)
				g.taper(p,p+Vector3(.126*side,-.137,.05),.061,.001,fold if j%2==0 else INK,.36,5)
	if k==3:
		for side in [-1,1]:
			var p=Vector3(.13*side,-.096,.18)
			g.taper(Vector3(0,-.145,.165),p,.019,.079,cord,.45,6)
			g.taper(p,p+Vector3(.052*side,.019,-.02),.079,.024,fold,.44,6)
		bead(Vector3(0,-.13,.215),.045,IVORY)

func mask():
	cut([[-.133,.06,.073],[-.061,.108,.122,INK],[.005,.124,.135,INK],[.067,.129,.125,ink],
		[.112,.109,.106,ink],[.142,.06,.058,fold],[.153,.014,.015,fold]])
	# Sangle de laque et noeud de nuque.
	g.taper(Vector3(0,.004,0),Vector3(0,.031,0),.132,.133,cord,1.076,12)
	jewel(Vector3(0,.021,.146),.024,.032,GOLD,true)
	var eye_color=Color(EYES[k])
	eye_color.a=.12
	for s in [-1,1]:
		# Coque de porcelaine, joue et orbite oblique.
		var peak=Vector3(.056*s,.035,-.155)
		var temple=Vector3(.136*s,.057,-.052)
		var outline=[Vector3(0,.143,-.138),Vector3(.085*s,.124,-.112),
			temple,Vector3(.131*s,-.013,-.092),Vector3(.082*s,-.073,-.123),
			Vector3(.022*s,-.053,-.168),Vector3(0,-.036,-.184),Vector3(0,.049,-.158)]
		facet(peak,outline,porcelain)
		facet(Vector3(.099*s,.073,-.134),[Vector3(.031*s,.042,-.16),Vector3(.112*s,.12,-.073),
			Vector3(.141*s,.073,-.074),Vector3(.111*s,.042,-.121)],paint)
		facet(Vector3(.074*s,-.013,-.164),[Vector3(.012*s,-.019,-.177),Vector3(.061*s,.022,-.161),
			Vector3(.125*s,.046,-.131),Vector3(.094*s,-.028,-.156),Vector3(.052*s,-.041,-.168)],INK)
		facet(Vector3(.064*s,-.007,-.175),[Vector3(.027*s,-.019,-.18),Vector3(.066*s,.008,-.172),
			Vector3(.103*s,.023,-.15),Vector3(.078*s,-.012,-.174),Vector3(.045*s,-.026,-.175)],eye_color)
		for j in 2:
			var a=Vector3((.075+.024*j)*s,-.041+j*.016,-.148+j*.009)
			g.taper(a,a+Vector3(.043*s,-.033,.037),.011,.001,paint,.6,5)
		g.taper(Vector3(.124*s,.004,-.016),Vector3(.141*s,-.091,-.021),.006,.005,GOLD,1.,5)
		bead(Vector3(.141*s,-.093,-.021),.015,cord)
		bead(Vector3(.141*s,-.112,-.021),.009,GOLD)
		match k:
			0,3:
				if k==0:
					var apex=Vector3(.152*s,.236,-.007)
					var pivot=Vector3(.106*s,.136,-.067)
					facet(pivot,[Vector3(.053*s,.102,-.097),apex,Vector3(.14*s,.048,-.062)],paint)
					facet(Vector3(.102*s,.129,.024),[Vector3(.053*s,.102,-.097),apex,Vector3(.14*s,.048,-.062)],ink)
					var inner=apex.lerp(pivot,.18)+Vector3.FORWARD*.014
					facet(pivot+Vector3.FORWARD*.012,[Vector3(.073*s,.103,-.095),inner,Vector3(.133*s,.091,-.081)],IVORY)
				else:
					var base=Vector3(.073*s,.089,-.052)
					var mid=Vector3(.102*s,.231,-.028)
					var end=Vector3(.128*s,.332,.033) if s>0 else Vector3(-.192,.264,.04)
					g.taper(base,mid,.036,.048,porcelain,.69,8)
					g.taper(mid,end,.048,.03,porcelain,.69,8)
					g.taper(end,end+(end-mid).normalized()*.026,.03,.008,porcelain,.69,8)
					g.taper(base+Vector3(0,.017,-.029),mid+Vector3.FORWARD*.035,.011,.029,cord,.51,7)
					g.taper(mid+Vector3.FORWARD*.035,end+Vector3.FORWARD*.026,.029,.009,cord,.51,7)
					var v=Vector3(.093*s,.063,.071)
					g.taper(v,v+Vector3(.064*s,.015,.122),.069,.055,fold)
					g.taper(v+Vector3(.064*s,.015,.122),v+Vector3(.065*s,-.113,.181),.061,.035,ink)
					bead(v+Vector3(.067*s,-.12,.186),.036,cord)
			1:
				for j in 4:
					var start=Vector3(.087*s,.071-.037*j,-.076)
					var tip=start+Vector3((.121-.018*j)*s,.079-.03*j,.226)
					g.taper(start,tip,.05,.002,cord if j==1 else fold,.56,6)
			2:
				g.cushion(Vector3(.114*s,.117,.002),Vector3(.116,.115,.104),Vector3.ONE*.05,INK)
				g.cushion(Vector3(.115*s,.121,-.032),Vector3(.081,.087,.07),Vector3.ONE*.035,GOLD)
				for j in 5:
					var start=Vector3(.089*s,.116-.041*j,-.03)
					g.taper(start,start+Vector3((.067+.034*sin(PI*j/4.))*s,.057-.036*j,.093),
						.058,.003,IVORY if j%2==0 else GOLD,.7,6)
				for j in 2:
					g.taper(Vector3(.02*s,.11-j*.034,-.153-j*.01),Vector3(.069*s,.093-j*.034,-.149-j*.011),.011,.003,paint,.66,5)
	# Bec, truffe et ligne du front.
	var snout=Vector3(0,[-.056,-.099,-.064,-.048][k],[-.198,-.244,-.208,-.185][k])
	facet(snout,[Vector3(0,.057,-.162),Vector3(.036,-.029,-.174),Vector3(0,-.071,-.167),Vector3(-.036,-.029,-.174)],paint)
	bead(snout,.012,GOLD if k==1 else INK)
	jewel(Vector3(0,.078,-.164),.022,.042,paint)
	jewel(Vector3(0,.077,-.176),.011,.022,GOLD)
	if k in [0,2]:
		var base=Vector3(0,.103,.08)
		g.taper(base,base+Vector3(0,.045,.054),.044,.049,cord)
		bead(base+Vector3(0,.068,.074),.055,ink)
		for j in 5:
			var start=base+Vector3((j-2)*.018,.075,.069)
			g.taper(start,start+Vector3((j-2)*.023,-.046-.13*k,.089),.034,.007,INK if k==0 else ("f5c99b" if j%2==1 else IVORY),.9,6)

func veil():
	cut([[-.153,.105,.113],[-.098,.124,.144,ink],[-.075,.127,.148,INK],[-.055,.128,.148,cord],[-.047,.133,.15,INK]])
	for side in [-1,1]:
		g.taper(Vector3(.015*side,-.068,-.151),Vector3(.039*side,-.103,-.147),.011,.001,porcelain,1.,5)

func sleeve(side):
	var puff=[.113,.097,.132,.117][k]
	cut([[-.28,.062,.07],[-.231,.087,.086,INK],[-.208,.091,.092,cord],[-.192,.093,.092,fold],
		[-.151,puff,puff,ink],[-.046,puff*.93,puff,ink],[.014,.091,.088,fold],[.064,.065,.067,ink],[.087,.015,.013,ink]])
	var scale_color=porcelain if k!=1 else fold
	for j in 2:
		var y=-.119-j*.018
		g.taper(Vector3(0,y,0),Vector3(0,y+.006,0),puff+.001,puff+.001,cord if j==0 else GOLD,1.,10,false)
	if k==2 or side==1:
		for j in 3:
			var a=Vector3(side*(puff-.021+j*.013),.079-j*.048,0)
			facet(a+Vector3(side*.042,0,0),[a+Vector3(-side*.076,.023,-.082),a+Vector3(0,-.071,0),a+Vector3(-side*.076,.023,.082),a+Vector3(-side*.068,.025,0)],scale_color if j%2==0 else cord)
	if k==2:
		g.taper(Vector3(.111*side,.027,0),Vector3(.167*side,.126,0),.038,.002,IVORY,.83,6)
	if k==1:
		for j in 3:
			g.taper(Vector3(side*.085,.011-j*.05,.019),Vector3(side*.134,-.064-j*.059,.172),.041,.001,cord if j==1 else INK,.4,5)

func glove(side):
	cut([[-.254,.045,.045],[-.21,.06,.055,INK],[-.183,.061,.061,cord],[-.119,.064,.071,ink],
		[-.035,.069,.076,INK],[.019,.063,.062,INK],[.061,.026,.031,ink]])
	for j in 3:
		var low=Vector3(0,-.167+j*.048,0)
		g.taper(low,low+Vector3(.003*side,.013,.005),.068,.068,fold if k!=2 else IVORY,1.,7)
	jewel(Vector3(0,-.102,-.075),.035,.073,porcelain)
	g.cushion(Vector3(0,-.294,-.02),Vector3(.098,.102,.127),Vector3(.043,.047,.045),INK)
	for j in 4:
		var at=Vector3((j-1.5)*.021,-.327,-.035)
		g.taper(at,at+Vector3(0,.026,-.049),.013,.011,cord if j==0 else fold,1.,5)
	g.cushion(Vector3(-side*.043,-.283,-.072),Vector3(.043,.072,.054),Vector3(.019,.028,.025),INK)

func trouser(side):
	var w=[.129,.119,.143,.126][k]
	cut([[-.422,.081,.088],[-.365,.098,.097,INK],[-.334,.108,.103,fold],
		[-.282,w,w*1.14,ink],[-.235,w*1.03,w*1.16,ink],[-.146,w,w*1.05,ink],
		[-.037,.117,.127,ink],[.05,.104,.107,ink]])
	# Deux pans fendus suivent séparément les cuisses pendant un salto.
	var hip=Vector3(side*.004,.067,-.14)
	var hem=hip+Vector3(side*.053,-.325,.004)
	forward_panel(hip,hem,side,fold,cord)
	var heel=Vector3(side*.015,.088,.147)
	forward_panel(heel,heel+Vector3(side*.073,-.318,.008),side,fold if k==1 else INK,cord)
	g.taper(Vector3(side*.108,.028,-.041),Vector3(side*w,-.227,-.055),.016,.005,cord,1.,5)

func forward_panel(a,b,side,c,trim):
	var left=a+Vector3(-.092*side,0,0)
	var right=a+Vector3(.095*side,-.045,.014)
	var bottom=b+Vector3(-.064*side,.079,0)
	var pivot=(a+b)*.5+Vector3(0,0,signf(a.z)*.029)
	facet(pivot,[left,right,b,bottom],c)
	g.bar(bottom,b,.013,trim)
	g.bar(right,b,.014,GOLD if k==2 else trim)
	jewel(pivot+Vector3.BACK*signf(a.z)*.008,.021,.047,porcelain,a.z>0.)

func gaiter(side):
	cut([[-.418,.06,.061],[-.341,.07,.07,INK],[-.308,.075,.075,cord],[-.286,.078,.078,ink],
		[-.175,.087,.087,ink],[-.127,.086,.084,fold],[-.052,.08,.08,INK],[.025,.092,.09,ink],[.086,.037,.038,ink]])
	for j in 4:
		var y=-.304+.043*j
		g.taper(Vector3(0,y,.001),Vector3(.005*side,y+.016,.004),.082+.003*j,.082+.003*j,fold if j%2 else INK,1.,7)
	# Genouillère en laque.
	var a=Vector3(0,-.028,-.086)
	facet(a+Vector3.FORWARD*.052,[a+Vector3(0,.099,0),a+Vector3(.085,0,.027),a+Vector3(0,-.122,-.012),a+Vector3(-.085,0,.027)],porcelain)
	jewel(a+Vector3.FORWARD*.05,.022,.042,paint)
	g.bar(Vector3(side*.066,-.099,-.059),Vector3(0,-.158,-.085),.019,cord)

func tabi(side):
	cut([[-.071,.083,.086],[-.029,.082,.086,ink],[.009,.075,.079,cord],[.064,.061,.056,INK]])
	g.cushion(Vector3(0,-.076,-.068),Vector3(.159,.095,.284),Vector3(.06,.046,.069),INK)
	g.cushion(Vector3(0,-.11,-.066),Vector3(.159,.036,.302),Vector3(.061,.014,.063),fold)
	g.cushion(Vector3(0,-.067,-.162),Vector3(.142,.046,.104),Vector3(.051,.022,.042),ink)
	g.bar(Vector3(-side*.062,-.064,-.127),Vector3(side*.061,-.028,-.073),.017,cord)
	g.bar(Vector3(side*.06,-.067,-.128),Vector3(-side*.055,-.033,-.071),.016,IVORY)
	jewel(Vector3(0,-.015,-.088),.037,.049,porcelain)
	jewel(Vector3(0,-.015,.083),.032,.039,GOLD,true)

func ribbon(side):
	var length=[.51,.64,.37,.58][k]*(1. if side==1 else .78)
	var width=[.034,.046,.029,.052][k]
	for j in 9:
		var t=j/9.
		var v=(j+1)/9.
		var a=Vector3(side*.13*t,-t*length,.087*sin(t*PI*1.6)+t*.13)
		var b=Vector3(side*.13*v,-v*length,.087*sin(v*PI*1.6)+v*.13)
		var span=Vector3.RIGHT*width
		var c=cord if j!=7 else GOLD
		g.triangle(a-span,b-span,b+span,c)
		g.triangle(a-span,b+span,a+span,c)
		g.bar(a-span,b-span,.005,fold)
		if j==8:
			var tip=b+Vector3(side*.012,-.051,.022)
			g.triangle(b-span,b+span,tip,paint)
			bead(tip,.012,GOLD)
