extends RefCounted

# Les coordonnées de travail sont celles du contrôleur (avant -Z).
# Les os de la main ont Y le long des doigts et Z du côté de la paume.
const IK=preload("res://art/pose_ik.gd")
const G=preload("res://art/geometry.gd")
const WRIST=Vector3(0.,-.23,-.008)
const PALM=15
const SPHERE=13
const ASTRE=20
const ASTRE_END=2.66

static func weight(spell:int,t:float)->float:
	if spell==ASTRE:return smoothstep(0.,.26,t)*(1.-smoothstep(2.40,ASTRE_END,t))
	if spell==PALM:return smoothstep(0.,.21,t)*(1.-smoothstep(.72,1.10,t))
	return smoothstep(0.,.22,t)*(1.-smoothstep(1.13,1.46,t))

static func hand_axis(direction:Vector3,normal:Vector3)->Basis:
	var y=direction.normalized()
	var x=y.cross(normal).normalized()
	return Basis(x,y,x.cross(y))

static func _hand(spell:int,i:int)->Basis:
	if spell==ASTRE:
		var side=i*2.-1.
		return hand_axis(Vector3(-.052*side,1.,-.085),Vector3(-side,0.,0.))
	if spell==PALM:
		return hand_axis(Vector3(i*2.-1.,.15,-.26),Vector3.UP)
	if i==1:return hand_axis(Vector3(-.09,1.,.09),Vector3(-.28,0.,-1.))
	return hand_axis(Vector3(.62,.67,.23),Vector3(.32,.08,1.))

static func _reach(a,i:int,goal:Vector3,normal:Vector3,w:float):
	var top=a.limbs[2+i]
	var lower=a.elbows[i]
	IK.reach(top,lower,WRIST,goal,normal,w)
	if not a.rig:return
	var axis:Basis=top.basis*lower.basis
	var rest:Basis=a.rig._rest[11 if i==1 else 32].basis
	var wrist:Basis=_hand(a.ultimate_spell,i)*rest.inverse()*a.rig.ARM_DOWN
	var align=Basis(Quaternion((wrist*WRIST).normalized(),(axis*WRIST).normalized()))
	lower.basis=lower.basis.slerp(top.basis.inverse()*align*wrist,w*.88)

static func body(a,t:float):
	var w=weight(a.ultimate_spell,t)
	if w<=0.:return
	if a.ultimate_spell==ASTRE:
		# La poussée finale des poignets précède la rupture de la coque.
		var tense=smoothstep(1.86,2.29,t)*(1.-smoothstep(2.37,2.56,t))
		var sternum=a.limbs[0]
		var skull=a.limbs[1]
		var base=sternum.position
		sternum.basis=sternum.basis.slerp(Basis(Vector3.RIGHT,-.085),w)
		skull.position=skull.position.lerp(base+Vector3(0.,.435,-.055),w)
		skull.basis=skull.basis.slerp(Basis(Vector3.RIGHT,-.12-.13*tense),w)
		for i in 2:
			var side=i*2.-1.
			var arm=a.limbs[2+i]
			arm.position=arm.position.lerp(base+Vector3(side*.188,.208,-.008),w)
			var to=base+Vector3(side*.027,.194+.018*tense+.004*sin(6.*t),-.304-.038*tense)
			_reach(a,i,to,Vector3(side,-.45,-.58),w)
	elif a.ultimate_spell==PALM:
		# La silhouette se soulève, sans toucher à la capsule du joueur.
		var lift=.25+.024*sin(t*6.)
		var hips=Vector3(0,.902+lift,0)
		for j in 2:
			var side=j*2.-1.
			var leg=a.limbs[4+j]
			leg.position=leg.position.lerp(hips+Vector3(side*.088,0.,0.),w)
			leg.basis=leg.basis.slerp(Basis.from_euler(Vector3(.115,0.,-side*.031)),w)
			a.knees[j].basis=a.knees[j].basis.slerp(Basis(Vector3.RIGHT,-.21),w)
			a.shoes[j].basis=a.shoes[j].basis.slerp(Basis(Vector3.RIGHT,-.59),w)
		a.limbs[0].position=a.limbs[0].position.lerp(hips+Vector3.UP*.274,w)
		a.limbs[0].basis=a.limbs[0].basis.slerp(Basis(Vector3.RIGHT,-.055),w)
		a.limbs[1].position=a.limbs[1].position.lerp(hips+Vector3(0,.716,-.005),w)
		a.limbs[1].basis=a.limbs[1].basis.slerp(Basis(Vector3.RIGHT,-.10),w)
		for i in 2:
			var side=i*2.-1.
			var arm=a.limbs[2+i]
			arm.position=arm.position.lerp(hips+Vector3(side*.192,.475,0.),w)
			var to=hips+Vector3(side*.594,.245+.018*sin(7.*t),-.122)
			_reach(a,i,to,Vector3(side*.2,-1.,.27),w)
	else:
		var skull=a.limbs[1]
		skull.basis=skull.basis.slerp(a.limbs[0].basis*Basis.from_euler(Vector3(-.045,-.06,.08)),w*.8)
		var dip=smoothstep(.15,.43,t)*(1.-smoothstep(.93,1.16,t))
		var pull=Vector3(-.053,-.097,-.037)*dip
		if a.scarf:a.scarf.set_shader_parameter("pull",pull*w)
		var right=skull.transform*Vector3(.183,-.119,-.237)
		var left=skull.transform*(Vector3(-.112,-.146,-.195)+pull)
		_reach(a,1,right,Vector3(.35,-1.,-.24),w)
		_reach(a,0,left,Vector3(-.6,-.93,-.33),w)

static func fingers(a,t:float):
	var w=weight(a.ultimate_spell,t)
	var rig=a.rig
	if w<=0. or not rig:return
	rig.invalidate_grip()
	var s=rig.skeleton
	for i in 2:
		var bone=11 if i==1 else 32
		var pose:Transform3D=rig._bone[bone]
		rig._put(bone,pose.basis.slerp(_hand(a.ultimate_spell,i),w),pose.origin)
		for j in 15:
			var index=bone+1+j
			var target:Transform3D=s.get_bone_rest(index)
			var digit=j/3
			var joint=j%3
			if a.ultimate_spell==SPHERE and i==1 and digit<2:
				# L'index et le majeur passent l'un devant l'autre à la deuxième phalange.
				var direction=1. if digit==0 else -1.
				target.basis=Basis.from_euler(Vector3(.18*direction,0.,.355*direction)) if joint==0 else Basis(Vector3.BACK,-.08*direction)
			else:
				var grip=.10 if a.ultimate_spell==PALM else (.87 if i==1 else .66)
				if a.ultimate_spell==ASTRE:grip=.15 if digit==4 else .012
				var curve=(rig.THUMB if digit==4 else rig.FLEX)[joint]*grip
				target.basis*=Basis(Vector3.RIGHT,curve)
			s.set_bone_pose(index,s.get_bone_pose(index).interpolate_with(target,w))
	if a.scarf:a.scarf.set_shader_parameter("skull",s.get_bone_global_pose(5))

# Variante à la première personne. Les poings du jeu sont des maillages
# statiques. Les mains ouvertes utilisent ici des doigts articulés séparés.
static func _sculpt(i:int,spell:int):
	var g=G.new()
	g.smooth_skin=true
	var side=i*2.-1.
	g.taper(Vector3(0,-.34,.04),Vector3.ZERO,.075,.047,"232139",.90,9)
	g.taper(Vector3(0,-.14,.017),Vector3(0,-.106,.013),.071,.066,"fff0c8",.93,9)
	g.taper(Vector3(0,-.065,.01),Vector3.ZERO,.064,.053,"37334a",.91,9)
	g.cushion(Vector3(0,.043,0),Vector3(.118,.115,.067),Vector3(.026,.026,.021),"383449")
	for j in 4:
		var at=Vector3((1.5-j)*side*.028,.085,0)
		var dir=Vector3((1.5-j)*side*.13,1.,.09)
		var folded=spell==SPHERE and (j>1 or i==0)
		if spell==ASTRE:dir=Vector3((1.5-j)*side*.02,1.,-.01)
		if spell==SPHERE and not folded:dir=Vector3(-.33,1.,.23)*(1. if j==0 else -1.)+Vector3.UP*2.*j
		for k in 3:
			var v=dir.rotated(Vector3.RIGHT,(.57+1.12*k) if folded else ((.005 if spell==ASTRE else .11)*k))
			var tip=at+v.normalized()*([.041,.033,.026][k]-(.006 if j==3 else 0.))
			g.taper(at-v*.003,tip,.015,.014,"f2d5a5" if k==1 else "322f45",1.,7)
			at=tip
	g.taper(Vector3(side*.043,.019,.012),Vector3(side*.073,.071,.055),.023,.019,"302e44",1.,7)
	g.taper(Vector3(side*.073,.071,.055),Vector3(side*.049,.11,.073),.019,.017,"edd5af",1.,7)
	var holder=Node3D.new()
	var result=g.finish(holder,false).mesh
	holder.free()
	return result

static var alternate:Dictionary={}
static func first_person(a,m:MeshInstance3D,i:int):
	var t:float=a.ultimate_time
	var spell:int=a.ultimate_spell
	var w=weight(spell,t)
	if w>.26:
		if not m.has_meta("unarmed"):m.set_meta("unarmed",m.mesh)
		var key=spell*2+i
		if not alternate.has(key):alternate[key]=_sculpt(i,spell)
		m.mesh=alternate[key]
	elif m.has_meta("unarmed"):
		m.mesh=m.get_meta("unarmed")
		m.remove_meta("unarmed")
	if w<=0.:return
	var side=i*2.-1.
	var palms=spell==PALM
	var point=Vector3(side*.398,-.21,-.512) if palms else (Vector3(.246,-.107,-.492) if i==1 else Vector3(-.158,-.307,-.39))
	var axis=hand_axis(Vector3(side*.56,.23,-1),Vector3.UP) if palms else hand_axis(Vector3(-.18*side,.89,-.27),Vector3(.35*side,0.,-1.))
	if spell==ASTRE:
		point=Vector3(side*.034,-.228+.012*sin(t*4.),-.445)
		axis=hand_axis(Vector3(-.133*side,1.,-.085),Vector3(-side,0.,0.))
	m.position=m.position.lerp(point,w)
	m.quaternion=m.quaternion.slerp(axis.get_rotation_quaternion(),w)
