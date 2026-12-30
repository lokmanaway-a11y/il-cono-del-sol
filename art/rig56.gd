extends RefCounted

# Le contrôleur du jeu regarde vers -Z. Le GLB de Raiden regarde vers +Z.
# Les matrices de travail sont dans l'espace du contrôleur. On écrit des
# poses locales, jamais des corrections globales redondantes du squelette.
const NAMES=["Rei","Sora","Kai","Mika"]
const TURN=Basis(Vector3.UP,PI)
const ARM_DOWN=Basis(Vector3.RIGHT,PI)
const COUNT=56
const FLEX=[1.32,1.32,.82]
const THUMB=[.66,.47,.29]
var surface:MeshInstance3D
var skeleton:Skeleton3D
var model:Node3D
var _source:int
var _scene:PackedScene
var _rest:Array[Transform3D]=[]
var _bone:Array[Transform3D]=[]
var _parts:Array[Transform3D]=[]
var _parent=PackedInt32Array()
var _grip := [-1.,-1.]

# Les gestes d'incantation modifient les doigts après la pose de base.
func invalidate_grip() -> void:
	_grip[0] = -1.
	_grip[1] = -1.

func setup(parent:Node3D,skin:int):
	_source=skin
	# Maintenir la ressource dans le cache pendant toute la durée de vie du
	# combattant. Les après-images de Retour réutilisent les mêmes maillages.
	_scene=load("res://art/raiden/"+NAMES[skin]+".glb")
	model=_scene.instantiate()
	model.basis=TURN
	parent.add_child(model)
	skeleton=model.find_children("*","Skeleton3D",true,false)[0]
	surface=model.find_children("*","MeshInstance3D",true,false)[0]
	surface.custom_aabb=AABB(Vector3(-1.6,-.6,-1.7),Vector3(3.2,3.3,3.4))
	assert(skeleton.get_bone_count()==COUNT and skeleton.find_bone("RightArm")==7)
	_parts.resize(12)
	_bone.resize(COUNT)
	for i in COUNT:
		_parent.append(skeleton.get_bone_parent(i))
		_rest.append(skeleton.get_bone_rest(i))

func follow(pieces:Array,grip:float=0.,kunai:bool=false):
	for i in 12:
		var t:Transform3D=pieces[i].transform
		if i>=6:t=_parts[i-4 if i<10 else i-2]*t
		_parts[i]=t
	_move(grip,kunai)

func _put(i:int,basis:Basis,point:Vector3):
	_bone[i]=Transform3D(basis,point)
	var ancestor=_parent[i]
	var inverse=Transform3D(TURN.transposed(),Vector3.ZERO) if ancestor<0 else _bone[ancestor].inverse()
	skeleton.set_bone_pose(i,inverse*_bone[i])

func _aim(initial:Basis,axis:Vector3,delta:Vector3)->Basis:
	if delta.length_squared()<.000001:return initial
	return Basis(Quaternion(initial*axis,delta.normalized()))*initial

func _move(grip:float,kunai:bool):
	var torso=_parts[0]
	var skull=_parts[1]
	var hips=(_parts[4].origin+_parts[5].origin)*.5
	var pelvis=_aim(torso.basis,Vector3.RIGHT,_parts[5].origin-_parts[4].origin)
	var lower=_aim(pelvis,Vector3.UP,torso.origin-hips)
	var shoulder=(_parts[2].origin+_parts[3].origin)*.5
	var chest=_aim(torso.basis,Vector3.UP,shoulder-torso.origin)
	chest=torso.basis.slerp(chest,.46)
	_put(0,pelvis*TURN,hips+pelvis.y*.003)
	_put(1,lower.slerp(torso.basis,.32)*TURN,hips.lerp(torso.origin,.46))
	_put(2,torso.basis*TURN,torso.origin)
	_put(3,chest*TURN,torso.origin+chest.y*.13)
	# Le pivot Head est sous la mâchoire, celui du moteur au milieu du crâne.
	var neck=torso.origin+chest.y*.26
	var neck_rot=chest.slerp(skull.basis,.48)
	var natural=neck+neck_rot.y*.07-neck_rot.z*.01
	var target=skull.origin-skull.basis.y*.11
	var head=natural+(target-natural).limit_length(.043)
	_put(4,neck_rot*TURN,neck)
	_put(5,skull.basis*TURN,head)
	for i in 2:
		_leg(i)
		_arm(i,grip,kunai and i==1)

func _leg(i:int):
	var start=52 if i==0 else 48
	var hip=_parts[i+4]
	var knee=_parts[i+8]
	var ankle=_parts[i+10]
	# Le décalage d'axe entre la chaussure et la cheville vient du GLB.
	var foot=ankle.origin-ankle.basis.y*.011
	# Les semelles des quatre modèles partagent un talon à 85 mm derrière
	# la cheville et une pointe à 179 mm devant. L'assise se fond uniquement
	# en fin d'appui afin de conserver les envols et les phases de suspension.
	var axis=ankle.basis
	var toe=_rest[start+3]
	if axis.y.y>.32:
		var gap=foot.y-.115*axis.y.y-.052*absf(axis.x.y)+minf(.085*axis.z.y,-.179*axis.z.y)
		var contact=smoothstep(-.032,-.005,gap)*(1.-smoothstep(.043,.085,gap))
		var flex=clampf(axis.z.y*.44,0.,.26)*contact
		toe.basis*=Basis(Vector3.RIGHT,-flex)
		var tip=Vector3(0,-.044,.054)
		foot.y-=contact*gap+(axis*TURN*(toe.basis*tip-tip)).y
	var upper=_aim(hip.basis*TURN,_rest[start+1].origin.normalized(),knee.origin-hip.origin)
	var lower=_aim(knee.basis*TURN,_rest[start+2].origin.normalized(),foot-knee.origin)
	_put(start,upper,hip.origin)
	_put(start+1,lower,knee.origin)
	_put(start+2,ankle.basis*TURN,foot)
	skeleton.set_bone_pose(start+3,toe)

func _arm(i:int,grip:float,holding:bool):
	var start=27 if i==0 else 6
	var upper=_parts[i+2]
	var lower=_parts[i+6]
	var collar=_bone[3]*_rest[start]
	var target=upper.origin-collar.origin
	var direction=target.normalized()
	var shoulder=collar.origin+direction*clampf(target.length(),.082,.121)
	var clavicle=_aim(collar.basis,Vector3.UP,target)
	_put(start,clavicle,collar.origin)
	var elbow=lower.origin
	var wrist=lower*Vector3(0,-.23,-.008)
	var arm=_aim(upper.basis*ARM_DOWN,Vector3.UP,elbow-shoulder)
	var forearm=_aim(lower.basis*ARM_DOWN,Vector3.UP,wrist-elbow)
	# Séparer la flexion du coude de la torsion de la manche. Les deux os
	# Twist absorbent progressivement la rotation autour de l'axe du bras.
	var parallel=_aim(forearm,Vector3.UP,arm.y)
	var twist=parallel.z.dot(arm.x)*smoothstep(-.95,-.55,arm.y.dot(forearm.y))
	_put(start+1,arm,shoulder)
	_put(start+2,arm*Basis(Vector3.UP,.23*twist),shoulder.lerp(elbow,.519))
	_put(start+3,forearm*Basis(Vector3.UP,-.36*twist),elbow)
	_put(start+4,forearm*Basis(Vector3.UP,-.14*twist),elbow.lerp(wrist,.453))
	_put(start+5,forearm*_rest[start+5].basis,wrist)
	var amount=.82 if holding else lerpf(.085,1.,grip)
	# Tant que la prise reste la même, les 15 phalanges suivent le poignet
	# automatiquement, sans réécrire leurs transformations locales.
	if _grip[i]==amount:return
	_grip[i]=amount
	for j in 15:
		var finger=start+6+j
		var phalanx=_rest[finger]
		var bend=(THUMB if j>=12 else FLEX)[j%3]
		phalanx.basis*=Basis(Vector3.RIGHT,bend*amount)
		skeleton.set_bone_pose(finger,phalanx)

func open_hand(side:int,palm:Basis,weight:float):
	var wrist=32 if side==0 else 11
	var hand=_bone[wrist]
	_put(wrist,hand.basis.slerp(palm,weight),hand.origin)
	_grip[side]=-1.
	for j in 15:
		var finger=wrist+1+j
		var phalanx=_rest[finger]
		if j%3==0:
			# Écarter chaque doigt depuis le centre de la paume.
			phalanx.basis=Basis(Vector3.BACK,-3.6*phalanx.origin.x)*phalanx.basis
		var bend=(THUMB if j>=12 else FLEX)[j%3]
		phalanx.basis*=Basis(Vector3.RIGHT,bend*.06)
		skeleton.set_bone_pose(finger,skeleton.get_bone_pose(finger).interpolate_with(phalanx,weight))

func snapshot(parent:Node3D,mat:Material):
	var echo=get_script().new()
	echo.setup(parent,_source)
	echo.surface.material_override=mat
	echo.surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in COUNT:echo.skeleton.set_bone_pose(i,skeleton.get_bone_pose(i))

class Falling extends Node3D:
	var rig
	var pieces:Array
	func _process(_delta):
		var origin=global_transform.affine_inverse()
		for i in 12:rig._parts[i]=origin*pieces[i].global_transform
		rig._move(.04,false)

func ragdoll(parent:Node3D,parts:Array):
	var corpse=Falling.new()
	corpse.pieces=parts
	corpse.rig=get_script().new()
	parent.add_child(corpse)
	corpse.rig.setup(corpse,_source)
	for i in surface.get_surface_override_material_count():
		corpse.rig.surface.set_surface_override_material(i,surface.get_surface_override_material(i))
	corpse._process(0.)
