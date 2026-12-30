extends RefCounted

# Le réseau fournit le temps de piste, jamais les poses du squelette. Les
# rotations sont déjà adaptées au contrôleur dans tools/convert_dances.gd.
const LIB=preload("res://art/danses.res")
const Catalog=preload("res://art/emotes.gd")
const WALK_SPEED:=6.2
var current:=-1
var serial:=-1
var time:=0.
var previous:=-1
var old_time:=0.
var old_weight:=1.
var blend:=0.
var fading:=false
var _hands:Array[Basis]=[Basis.IDENTITY,Basis.IDENTITY]

func set_state(id:int,number:int,elapsed:float)->void:
	if id<0 or id>=Catalog.DANCES.size() or not is_finite(elapsed):
		id=-1
	elif not Catalog.DANCES[id].loop and elapsed>=Catalog.DANCES[id].duration:
		id=-1
	if id==current and (id<0 or number==serial):
		if id>=0:time=maxf(0.,elapsed)
		return
	if current>=0:
		previous=current
		old_time=time
		old_weight=1. if previous>=0 and blend>=1. else blend
	elif previous>=0:
		old_weight*=1.-blend
	current=id
	serial=number
	time=maxf(0.,elapsed) if current>=0 else 0.
	# À l'arrivée sur une partie en cours, reprendre directement la phase reçue.
	blend=clampf(time/Catalog.BLEND_IN,0.,1.) if previous<0 else 0.
	fading=true

func _sample(id:int,seconds:float)->Array[Transform3D]:
	var clip:Animation=LIB.get_animation(str(id))
	var entry:Dictionary=Catalog.DANCES[id]
	var phase:=seconds/float(entry.duration)
	phase=fposmod(phase,1.) if entry.loop else minf(phase,1.)
	var t:=phase*clip.length
	var result:Array[Transform3D]=[]
	result.resize(14)
	for k in 14:
		result[k]=Transform3D(Basis(clip.rotation_track_interpolate(k,t)),
			clip.position_track_interpolate(k+14,t) if k<6 else Vector3.ZERO)
	return result

func active()->bool:
	return current>=0 or previous>=0

func apply(parts:Array,dt:float,speed:float)->void:
	if not active():return
	if fading:
		blend=minf(1.,blend+dt/(Catalog.BLEND_IN if current>=0 else Catalog.BLEND_OUT))
		if blend>=1.:
			previous=-1
			fading=false
			if current<0:
				_hands[0]=Basis.IDENTITY
				_hands[1]=Basis.IDENTITY
				return
	var f:=smoothstep(0.,1.,blend)
	var pose:Array[Transform3D]=[]
	var amount:=0.
	if previous>=0:
		old_time+=dt
		pose=_sample(previous,old_time)
		amount=old_weight*(1.-f)
	if current>=0:
		var next:=_sample(current,time)
		amount+=f
		if pose.is_empty():pose=next
		else:
			for k in 14:pose[k]=pose[k].interpolate_with(next[k],f/maxf(.0001,amount))
	# Les pivots du buste sont absolus, suivre le bassin de la marche pour
	# éviter les ruptures entre veste et pantalon quand les jambes reprennent.
	var lower:=1.-smoothstep(.04,.90,speed/WALK_SPEED)
	var hip:Vector3=(parts[4].position+parts[5].position)*.5
	var translation:=(hip-(pose[4].origin+pose[5].origin)*.5)*(1.-lower)
	for k in 12:
		var w:=amount*lower if k in [4,5,8,9,10,11] else amount
		if k<4:pose[k].origin+=translation
		if k<6:parts[k].position=parts[k].position.lerp(pose[k].origin,w)
		parts[k].basis=parts[k].basis.slerp(pose[k].basis,w)
	for i in 2:
		_hands[i]=Basis.IDENTITY.slerp(pose[12+i].basis,amount)
	if lower>0.:
		# Pendant les transitions, la rotation interpolée d'une jambe peut
		# faire descendre le bout du pied sous le plan des deux poses.
		var low:=0.
		for i in 2:
			var foot:Transform3D=parts[4+i].transform*parts[8+i].transform*parts[10+i].transform
			var axis:=foot.basis
			low=minf(low,foot.origin.y-.126*axis.y.y+minf(-.179*axis.z.y,.085*axis.z.y))
		if low<0.:
			for i in 6:parts[i].position.y-=low

func hands(rig)->void:
	if not rig:return
	for i in 2:
		var bone:=32 if i==0 else 11
		var wrist:Transform3D=rig._bone[bone]
		var rest:Basis=rig._rest[bone].basis
		var offset:=rig.ARM_DOWN*_hands[i]*rig.ARM_DOWN as Basis
		rig._put(bone,wrist.basis*rest.inverse()*offset*rest,wrist.origin)
