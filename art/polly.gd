extends Skeleton3D
# Polly, modèle de noisychain, adaptation sous CC BY-NC-SA 4.0.
# Les douze pièces du contrôleur restent les pivots de référence du jeu.
# Un squelette sans hiérarchie suit leur pose résultante (incluant l'IK),
# de sorte que l'animation et le calcul des contacts utilisent les mêmes bras.
const MODEL=preload("res://art/polly.res")
const BONES=18 # 12 pivots et 3 articulations supplémentaires par main.
static var binding:Skin
var surface:MeshInstance3D
var falls:Array=[]

# Le GLB regarde vers +Z et ses avant-bras sont ouverts en A.
static func _bind(index:int,origin:Vector3,down:Vector3,width:float,length:float):
	var turn=Basis(Vector3.UP,PI)
	var align=Basis(Quaternion((turn*down).normalized(),Vector3.DOWN))*turn
	var basis=align.scaled(Vector3(width,length,width))
	binding.set_bind_bone(index,index)
	binding.set_bind_pose(index,Transform3D(basis,basis*(-origin)))

static func _rest():
	binding=Skin.new()
	binding.set_bind_count(BONES)
	_bind(0,Vector3(0,3.407,.31),Vector3.DOWN,.75,.66)
	_bind(1,Vector3(0,3.967,.391),Vector3.DOWN,.695,.695)
	for i in 2:
		var s=1.-i*2.
		_bind(i+2,Vector3(.1781*s,3.6965,.308),Vector3(.3927*s,-.1691,-.0426),.69,.62)
		_bind(i+6,Vector3(.5708*s,3.5274,.2653),Vector3(.3462*s,-.1564,.002),.67,.588)
		_bind(i+4,Vector3(.1384*s,2.9461,.2507),Vector3(0,-.6516,-.1595),.69,.586)
		_bind(i+8,Vector3(.1384*s,2.2945,.0912),Vector3(0,-.6152,-.1761),.70,.615)
		_bind(i+10,Vector3(.1384*s,1.6793,-.0849),Vector3(0,-.968,-.251),.69,.61)
		for finger in [12+i,14+i,16+i]:
			binding.set_bind_bone(finger,finger)
			binding.set_bind_pose(finger,binding.get_bind_pose(6+i))

func _init():
	if not binding:_rest()
	for i in BONES:add_bone("Pivot%d"%i)
	surface=MeshInstance3D.new()
	surface.mesh=MODEL
	surface.skin=binding
	surface.skeleton=NodePath("..")
	surface.custom_aabb=AABB(Vector3(-1.35,-.42,-1.45),Vector3(2.7,3.,2.9))
	add_child(surface)
func _ready():
	set_process(false)

func follow(parts:Array,grip:=0.,kunai:=false):
	var pose:Array[Transform3D]=[]
	for i in 12:
		var t:Transform3D=parts[i].transform
		if i>=6:t=pose[i-4 if i<10 else i-2]*t
		pose.append(t)
		set_bone_pose(i,t)
	for i in 2:
		_fist(i,pose[i+6],maxf(.08,.84 if i==1 and kunai else grip))

func _hinge(p:Vector3,rotation:Basis):
	return Transform3D(rotation,p-rotation*p)

func _fist(i:int,arm:Transform3D,amount:float):
	var side=2.*i-1.
	var axis=Vector3.FORWARD*side
	var base=arm*_hinge(Vector3(-.008*side,-.288,0),Basis(axis,1.55*amount))
	var tip=base*_hinge(Vector3(-.009*side,-.31,0),Basis(axis,1.64*amount))
	var thumb=arm*_hinge(Vector3(-.014*side,-.225,-.026),Basis(Vector3.LEFT,.52*amount))
	set_bone_pose(12+i,base)
	set_bone_pose(14+i,tip)
	set_bone_pose(16+i,thumb)

func snapshot(parent:Node3D,mat:Material):
	var duplicate_rig=get_script().new()
	parent.add_child(duplicate_rig)
	duplicate_rig.surface.material_override=mat
	duplicate_rig.surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in BONES:duplicate_rig.set_bone_pose(i,get_bone_pose(i))

func ragdoll(parent:Node3D,parts:Array):
	var duplicate_rig=get_script().new()
	parent.add_child(duplicate_rig)
	duplicate_rig.falls=parts
	duplicate_rig.set_process(true)
	duplicate_rig._process(0.)

func _process(_dt):
	# Seuls les six segments principaux ont un corps dynamique, les extrémités
	# conservent leur angle à l'instant de l'élimination.
	var inv=global_transform.affine_inverse()
	for i in 12:set_bone_pose(i,inv*falls[i].global_transform)
	for i in 2:_fist(i,get_bone_pose(6+i),.16)
