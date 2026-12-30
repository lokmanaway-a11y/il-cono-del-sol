extends RefCounted

# Cibles dans le repère du lanceur (avant = -Z). Les effets récupèrent les
# points de l'animation en coordonnées monde, main gauche 0, main droite 1.
const KNUCKLES=Vector3(0.,-.308,-.009)
const HEIGHTS=[.16,.045,-.025,.22,.115,-.04,.195,.02,.165,.075,.026,.172]
static var _polly_index:ArrayMesh

static func fist(actor,side:int)->Vector3:
	return actor.elbows[side].to_global(KNUCKLES)

static func shoulder(actor,side:int)->Vector3:
	if actor.rig and not (actor.rig is Skeleton3D):
		var rig=actor.rig
		return rig.skeleton.to_global(rig.skeleton.get_bone_global_pose(7 if side==1 else 28).origin)
	return actor.limbs[side+2].global_position

# Les bras sont résolus à deux segments sans étirer la peau. Orienter le
# coude vers l'extérieur maintient une garde lisible quand les poings passent
# simultanément devant le buste. Le roulis de la main est indépendant.
static func _bone(direction:Vector3,link:Vector3,roll:float)->Basis:
	var y=-direction.normalized()
	var z=Vector3.RIGHT.cross(y).normalized()
	if z.is_zero_approx():z=Vector3.FORWARD
	return Basis(y.cross(z),y,z)*Basis(Vector3.UP,roll)*Basis(Quaternion(link.normalized(),Vector3.DOWN))

static func _reach(actor,i:int,origin:Vector3,target:Vector3,pole:Vector3,roll:float,weight:float):
	var upper=actor.limbs[i+2]
	var lower=actor.elbows[i]
	var a:float=lower.position.length()
	var b:=KNUCKLES.length()
	var dir:=origin.direction_to(target)
	var d:=clampf(origin.distance_to(target),absf(a-b)+.004,a+b-.001)
	var along:float=(a*a-b*b+d*d)/(2.*d)
	var elbow:=dir*along+pole.slide(dir).normalized()*sqrt(maxf(0.,a*a-along*along))
	var arm:=_bone(elbow,lower.position,roll*.22)
	var forearm:=_bone(dir*d-elbow,KNUCKLES,roll)
	upper.position=upper.position.lerp(origin,weight)
	upper.basis=upper.basis.slerp(arm,weight)
	lower.basis=lower.basis.slerp(arm.inverse()*forearm,weight)

static func _body(actor,hips:Vector3,chest:Basis,look:Basis,weight:float):
	var torso=actor.limbs[0]
	var skull=actor.limbs[1]
	var neck=hips+chest.y*.524
	torso.position=torso.position.lerp(hips+chest.y*.274,weight)
	torso.basis=torso.basis.slerp(chest,weight)
	skull.position=skull.position.lerp(neck+look.y*.18-look.z*.024,weight)
	skull.basis=skull.basis.slerp(look,weight)

# Polly partage deux articulations entre ses quatre doigts. Dans la variante
# de commande, rattacher uniquement les sommets de l'index droit au poignet.
# Le maillage source et ses matériaux restent inchangés.
static func _point_polly(rig,point:bool):
	if not point:
		if _polly_index and rig.surface.mesh==_polly_index:rig.surface.mesh=rig.MODEL
		return
	if not _polly_index:
		var mesh=rig.MODEL
		_polly_index=ArrayMesh.new()
		for i in mesh.get_surface_count():
			var arrays=mesh.surface_get_arrays(i)
			if i==0:
				var vertices=arrays[Mesh.ARRAY_VERTEX]
				var joints=arrays[Mesh.ARRAY_BONES]
				for v in vertices.size():
					if vertices[v].z<.292:continue
					for j in 4:
						var k=v*4+j
						if joints[k] in [13,15]:joints[k]=7
				arrays[Mesh.ARRAY_BONES]=joints
			_polly_index.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			_polly_index.surface_set_material(i,mesh.surface_get_material(i))
	if rig.surface.mesh!=_polly_index:rig.surface.mesh=_polly_index

static func _point(actor,amount:float):
	if not actor.rig:return
	if actor.rig is Skeleton3D:
		_point_polly(actor.rig,amount>.39)
		return
	var skeleton=actor.rig.skeleton
	for i in 3:
		var joint=12+i # RightHandIndex1 à RightHandIndex3.
		var pose=skeleton.get_bone_pose(joint)
		pose.basis=pose.basis.slerp(Basis.IDENTITY,amount)
		skeleton.set_bone_pose(joint,pose)
		var thumb=24+i
		var open=skeleton.get_bone_rest(thumb)
		skeleton.set_bone_pose(thumb,skeleton.get_bone_pose(thumb).interpolate_with(open,amount*.65))

# Couche supérieure uniquement. Les hanches et les jambes gardent l'animation
# du joueur, y compris si le sort démarre pendant un sprint.
static func command(actor,age:float)->void:
	var weight=smoothstep(.0,.069,age)*(1.-smoothstep(1.30,1.60,age))
	if weight<=0.:
		if actor.rig is Skeleton3D:_point_polly(actor.rig,false)
		return
	var lift=smoothstep(.066,.2,age)
	var brace=1.-lift
	var breath=sin((age-.20)*5.5)*lift
	var hips:Vector3=(actor.limbs[4].position+actor.limbs[5].position)*.5
	var waist:=hips+Vector3(-.024*lift,-.066*brace,.018*lift)
	var chest=Basis(Vector3.RIGHT,.164-.56*brace+.009*breath)*Basis(Vector3.UP,.76-.92*brace)*Basis(Vector3.BACK,-.047-.09*brace)
	var look=Basis.from_euler(Vector3(-.074-.26*brace,-.065*lift,-.082*lift))
	_body(actor,waist,chest,look,weight)
	var right=waist+chest*Vector3(.188,.464,.0)
	var left=waist+chest*Vector3(-.188,.455,.0)
	var forward=Vector3(-.084,.116+.015*breath,-1.).normalized()
	var held=waist+Vector3(.13,.317,-.32)
	var mark=held.lerp(right+forward*.575,lift)
	_reach(actor,1,right,mark,Vector3(.65,-1.,.04),-.79*lift,weight)
	_reach(actor,0,left,hips+chest*Vector3(-.164,.061,-.125),Vector3(-1.,-.5,.7),.19,weight)
	if actor.rig:actor.rig.follow(actor.pieces,.89*weight,false)
	_point(actor,smoothstep(.091,.186,age)*weight)

# Une pulsation accélère vers le contact puis rentre en garde. On utilise le
# temps absolu du sort pour garder le rythme même si une image est sautée.
static func _punch(age:float,at:float)->float:
	return smoothstep(at-.069,at,age)*(1.-smoothstep(at,at+.079,age))

static func _legs(actor,hips:Vector3,twist:float,kick:float,weight:float):
	for i in 2:
		var side=2.*i-1.
		var upper=actor.limbs[4+i]
		var calf=actor.knees[i]
		var shoe=actor.shoes[i]
		var offset=Basis(Vector3.UP,.21+.16*twist)*Vector3(.096*side,0,0)
		var raised=.78+.12*twist+.24*kick if i==0 else -.42-.18*twist-.22*kick
		var hip=Basis.from_euler(Vector3(raised,-.17*side,.235*side))
		var knee=Basis(Vector3.RIGHT,-1.27+.11*twist if i==0 else -.74+.29*kick)
		upper.position=upper.position.lerp(hips+offset,weight)
		upper.basis=upper.basis.slerp(hip,weight)
		calf.basis=calf.basis.slerp(knee,weight)
		shoe.basis=shoe.basis.slerp(Basis(Vector3.RIGHT,-.49),weight)

# L'appelant fournit une pose neutre via preview("Idle_Loop",0.) à chaque image.
static func rush(actor,age:float)->void:
	if actor.rig is Skeleton3D:_point_polly(actor.rig,false)
	var weight=smoothstep(.0,.12,age)*(1.-smoothstep(1.34,1.55,age))
	if weight<=0.:return
	var reach=[0.,0.]
	var height=[0.,0.]
	var lateral=[0.,0.]
	for k in 12:
		var at=.20+.085*k
		if age<at-.069 or age>at+.079:continue
		var i=1-k%2
		reach[i]=_punch(age,at)
		height[i]=HEIGHTS[k]
		lateral[i]=.11*sin(k*2.39)
	var load=smoothstep(1.12,1.212,age)*(1.-smoothstep(1.212,1.30,age))
	# Maintien du dernier coup pendant une image à 60 Hz avant la détente.
	var finish=smoothstep(1.206,1.30,age)*(1.-smoothstep(1.317,1.465,age))
	if finish>0.:
		reach[1]=finish
		height[1]=.282
	var twist:float=reach[1]-reach[0]
	var drive=maxf(reach[0],reach[1])
	var hips=Vector3(.023*twist,.926+.025*sin(13.*age)+.012*drive-.045*load,-.032-.062*finish)
	_legs(actor,hips,twist,finish,weight)
	var lean=-.38-.086*drive+.25*load-.21*finish
	var chest=Basis(Vector3.RIGHT,lean)*Basis(Vector3.UP,.51*twist-.71*load+.22*finish)*Basis(Vector3.BACK,-.106*twist)
	var gaze=Basis.from_euler(Vector3(-.21+.047*drive,-.07*twist,.059*twist))
	_body(actor,hips,chest,gaze,weight)
	for i in 2:
		var side=2.*i-1.
		var strength:float=reach[i]
		var start=hips+chest*Vector3(side*.184,.457+.034*strength,-.032*strength)
		var guard=hips+Vector3(side*.184,.475,-.418)
		if i==1:guard=guard.lerp(hips+Vector3(.367,.306,.026),load)
		else:guard.y+=.05*load
		var aim=Vector3(-side*.108+lateral[i],height[i],-1.).normalized()
		var target=guard.lerp(start+aim*.575,strength)
		var pole=Vector3(side*.88,-1.,.22)
		_reach(actor,i,start,target,pole,-side*(.35+.91*strength),weight)
	if actor.rig:actor.rig.follow(actor.pieces,weight,false)
