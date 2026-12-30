extends RefCounted
# Les clips du haut du corps sont relatifs au bassin courant. On garde le
# contact des semelles au sol, même pendant une course ou un déplacement latéral.
const LIB=preload("res://art/boxing.res")
var reaction=""
var duration=0.
var age=0.
var force=0.

func receive(from_local:Vector3, damage:float, sequence:int):
	force=clampf(damage/27.,.4,1.)
	age=0.
	duration=.23+.17*force
	if absf(from_local.x)>.38:reaction="Hit_Shoulder_R" if from_local.x>0 else "Hit_Shoulder_L"
	elif damage>=20.:reaction="Hit_Head"
	else:reaction="Hit_Chest" if sequence%2==1 else "Hit_Stomach"

func apply(parts:Array, name:String, phase:float, weight:float, pitch:=0.):
	var clip=LIB.get_animation(name)
	var t=clip.length*phase
	var hip=(parts[4].position+parts[5].position)*.5
	var pivot=(clip.position_track_interpolate(16,t)+clip.position_track_interpolate(17,t))*.5
	var tilt=Basis(Vector3.RIGHT,clampf(pitch,-1.,1.)*.36)
	for i in [0,1,2,3,6,7]:
		var rot=Basis(clip.rotation_track_interpolate(i,t))
		if i<4:
			rot=tilt*rot
			var goal=hip+tilt*(clip.position_track_interpolate(12+i,t)-pivot)
			parts[i].position=parts[i].position.lerp(goal,weight)
			if i==2 or i==3:rot=Basis(Vector3.RIGHT,pitch*.45)*rot
		parts[i].basis=parts[i].basis.slerp(rot,weight)

func animate(actor,s,dt:float):
	if actor.punch_time>0.:
		var ratio=1.-actor.punch_time/actor.PUNCH_DURATION
		var strength=smoothstep(.0,.24,ratio)*(1.-smoothstep(.63,1.,ratio))
		# L'allonge maximale se situe entre les images 9 et 12.
		apply(actor.pieces,"Punch_Cross" if actor.punch_fist else "Punch_Jab",ratio,strength,s.pitch)
	if reaction!="":
		age+=dt
		var t=clampf(age/duration,0.,1.)
		if t>=1.:reaction=""
		else:
			var amount=smoothstep(.0,.10,t)*(1.-smoothstep(.49,1.,t))
			apply(actor.pieces,reaction,t,amount*(.54+.46*force))
