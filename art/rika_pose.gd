extends Node3D

const Actor := preload("res://art/actor.gd")
const G := preload("res://art/geometry.gd")
const IK := preload("res://art/pose_ik.gd")
const END := .72
const CLICK := .43
const FINGER_SPREAD := [.14,.048,-.073,-.24]
const LEFT_HAND := 32
const RIGHT_HAND := 11
const LEFT_RING := 39
const WRIST := Vector3(0.,-.23,-.008)

var _left: Hand
var _right: Hand
var _ring: MeshInstance3D

class Hand extends Node3D:
	var joints: Array[Array] = []
	var tips: Array[Node3D] = []
	var side := 1

	func build(skin_id: int, which: int) -> void:
		side = which
		var skin := Color(Actor.SKIN[skin_id])
		var cloth := Color(Actor.JACKETS[skin_id])
		var trim := Color(Actor.ACCENTS[skin_id])
		var geometry := G.new()
		geometry.smooth_skin = true
		var sleeve := Vector3(.041*side,-.53,-.075)
		var elbow := Vector3(.023*side,-.24,-.028)
		geometry.taper(sleeve,elbow,.083,.061,cloth,.81,12)
		geometry.taper(elbow,Vector3(0,-.043,0),.061,.041,cloth,.81,12)
		geometry.taper(Vector3(0,-.075,0),Vector3(0,-.028,0),.044,.039,trim,.84,10)
		geometry.taper(Vector3(0,-.038,0),Vector3(0,-.016,0),.041,.039,Color("28223b"),.84,10)
		geometry.taper(Vector3(0,-.028,0),Vector3(0,.026,0),.036,.040,skin,.60,10)
		geometry.cushion(Vector3(0,.049,-.001),Vector3(.087,.091,.032),Vector3(.023,.031,.011),skin)
		geometry.cushion(Vector3(.018*side,.026,.008),Vector3(.054,.059,.025),Vector3(.019,.023,.011),skin.lightened(.025))
		geometry.finish(self)
		var lengths := [[.035,.023,.019],[.040,.026,.020],[.036,.024,.019],[.027,.018,.016],[.028,.020,.017]]
		for finger in 5:
			var chain: Array[Node3D] = []
			var parent: Node3D = self
			var start := Vector3((1.5-finger)*.020*side,.087-absf(1.35-finger)*.005,0.)
			if finger == 4:
				start = Vector3(.030*side,.029,.010)
			for part in 3:
				var length: float = lengths[finger][part]
				var radius := (.0105-.0013*part)*(.86 if finger==3 else 1.)
				if finger == 4:
					radius *= 1.19
				var joint := Node3D.new()
				parent.add_child(joint)
				joint.position = start
				var segment := G.new()
				segment.smooth_skin = true
				segment.taper(Vector3.DOWN*.006,Vector3.UP*(length*.65),radius*.93,radius,skin,1.,9)
				segment.taper(Vector3.UP*(length*.65),Vector3.UP*(length+.002),radius,radius*.81,skin,1.,9)
				if part==2:
					segment.cushion(Vector3(0,length*.77,-radius*.90),Vector3(radius*1.35,length*.54,.003),Vector3(.004,.003,.001),skin.lightened(.26))
				segment.finish(joint)
				chain.append(joint)
				parent = joint
				start = Vector3.UP*length
			var tip := Node3D.new()
			parent.add_child(tip)
			tip.position = start
			tips.append(tip)
			joints.append(chain)

	func curl(open_hand: bool, grip: float) -> void:
		for finger in 5:
			var thumb := finger==4
			var fold := .11 if open_hand else ([.50,.90,1.05,1.08,.41][finger] as float)
			if not open_hand:
				if finger==0:fold=lerpf(.50,.88,grip)
				if thumb:fold=lerpf(.41,.31,grip)
			for i in 3:
				var joint: Node3D = joints[finger][i]
				var spread: float = (.87 if thumb else FINGER_SPREAD[finger])*(-side) if i==0 else .0
				if not open_hand and (thumb or finger==0):
					spread *= 1.-grip*.83
				joint.rotation = Vector3(fold*(1.-float(i)*.21),.0,spread)

	func ring_fit() -> Vector3:
		return to_local(joints[2][0].global_position.lerp(joints[2][1].global_position,.43))

	func pinch() -> Vector3:
		return to_local((tips[0].global_position+tips[4].global_position)*.5)

func setup(skin: int) -> void:
	_left = Hand.new()
	_right = Hand.new()
	add_child(_left)
	add_child(_right)
	_left.build(skin,-1)
	_right.build(skin,1)
	_ring = make_ring()
	add_child(_ring)
	visible = false

func first_person(age: float) -> bool:
	visible = age >= 0. and age < END
	if not visible:
		return false
	var weight := _weight(age)
	var slip := smoothstep(.29,.50,age)
	var reach := smoothstep(.08,.30,age)
	var release := smoothstep(.53,END,age)
	var fingers := Vector3(.35,.91,-.20).normalized()
	_left.basis = _hand_basis(Vector3(.08,-.13,1.),fingers)
	_left.position = Vector3(-.31,-.42,-.50).lerp(Vector3(-.12,-.257,-.60),weight)
	_left.curl(true,0.)
	_right.curl(false,reach*(1.-release))
	_right.basis = _hand_basis(Vector3(.11,.58,.81),Vector3(-.87,.33,-.12))
	var fit := _left.transform*_left.ring_fit()
	var tip := to_local(_left.tips[2].global_position)
	var entry := tip+fingers*.019
	var handoff := entry.lerp(fit,slip)
	var hold := handoff-_right.basis*_right.pinch()
	_right.position = Vector3(.34,-.43,-.48).lerp(hold,reach*(1.-release))
	_ring.position = (_right.transform*_right.pinch()).lerp(handoff,smoothstep(.22,.31,age))
	_ring.basis = Basis(Quaternion(Vector3.UP,fingers))
	return true

static func actor_pose(actor, ring: MeshInstance3D, age: float) -> void:
	var animation: bool = age < END and actor.visible
	var weight := _weight(age) if animation else .0
	var left_y := Vector3(.26,.94,-.22).normalized()
	var left_basis := _hand_basis(Vector3(.08,-.14,1.),left_y)
	var right_basis := _hand_basis(Vector3(.10,.60,.81),Vector3(-.88,.34,-.11))
	var skeleton: Skeleton3D = actor.rig.skeleton if actor.rig else null
	if weight > 0.:
		var head = actor.limbs[1]
		head.basis = head.basis.slerp(Basis.from_euler(Vector3(-.36,.18,.07)),weight*.86)
		actor.limbs[0].basis *= Basis(Vector3.FORWARD,-.09*weight)
		var left: Vector3 = head.position+Vector3(-.144,-.351,-.215)
		# Le coude retombe vers les côtes sans déplacer la bague ni le poignet.
		IK.reach(actor.limbs[2],actor.elbows[0],WRIST,left,Vector3(-.69,-1.,.34),weight)
		var wrist := _wrist(actor,0)
		var slip := smoothstep(.29,.50,age)
		var held := wrist+left_basis*Vector3(.019,lerpf(.174,.104,slip),.018)
		var offset := _actor_pinch_offset(skeleton) if skeleton else Vector3(.033,.098,.045)
		var grip := held-right_basis*offset
		var rest := Vector3(.27,-.47,-.145)+Vector3(head.position)
		var pinch := smoothstep(.08,.30,age)*(1.-smoothstep(.54,END,age))
		IK.reach(actor.limbs[3],actor.elbows[1],WRIST,rest.lerp(grip,pinch),Vector3(.69,-1.,.34),weight)
	if not skeleton:
		ring.visible = weight > .15
		ring.position = _wrist(actor,0)+left_basis*Vector3(.013,.083,.0)
		ring.basis = Basis(Quaternion(Vector3.UP,left_y))
		return
	if weight > 0.:
		actor.rig.follow(actor.pieces,0.,false)
		actor.rig.invalidate_grip()
		_wrist_rotation(actor,skeleton,LEFT_HAND,left_basis,weight)
		_wrist_rotation(actor,skeleton,RIGHT_HAND,right_basis,weight*.94)
		_fingers(skeleton,LEFT_HAND,true,weight)
		_fingers(skeleton,RIGHT_HAND,false,weight)
	var a := skeleton.get_bone_global_pose(LEFT_RING).origin
	var b := skeleton.get_bone_global_pose(LEFT_RING+1).origin
	var c := skeleton.get_bone_global_pose(LEFT_RING+2).origin
	var to_actor: Transform3D = actor.global_transform.affine_inverse()*skeleton.global_transform
	var axis := (to_actor.basis*(b-a)).normalized()
	var fit := a.lerp(b,.40)
	var tip := c+(c-b)*.84
	var center := to_actor*(tip.lerp(fit,smoothstep(.29,.50,age)))
	if age < .24:
		var palm := skeleton.get_bone_global_pose(RIGHT_HAND)
		var pinch_center := to_actor*(palm*_actor_pinch_offset(skeleton))
		center = pinch_center.lerp(center,smoothstep(.15,.24,age))
	ring.visible = actor.visible
	ring.position = center
	ring.basis = Basis(Quaternion(Vector3.UP,axis))

static func _wrist(actor, side: int) -> Vector3:
	return actor.limbs[side+2].transform*actor.elbows[side].transform*WRIST

static func _wrist_rotation(actor, skeleton: Skeleton3D, hand: int, desired: Basis, weight: float) -> void:
	var current := skeleton.get_bone_global_pose(hand)
	var wanted: Basis = skeleton.global_basis.inverse()*actor.global_basis*desired
	current.basis = current.basis.orthonormalized().slerp(wanted.orthonormalized(),weight)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(hand))
	skeleton.set_bone_pose(hand,parent.affine_inverse()*current)

static func _fingers(skeleton: Skeleton3D, hand: int, extended: bool, weight: float) -> void:
	for finger in 5:
		for i in 3:
			var bone := hand+1+finger*3+i
			var old := skeleton.get_bone_pose(bone)
			var target := _finger_pose(skeleton,bone,finger,i,extended)
			skeleton.set_bone_pose(bone,old.interpolate_with(target,weight))

static func _finger_pose(skeleton: Skeleton3D, bone: int, finger: int, joint: int, extended: bool) -> Transform3D:
	var rest := skeleton.get_bone_rest(bone)
	var spread: float = FINGER_SPREAD[finger] if extended and finger<4 and joint==0 else .0
	var bend: float = .09 if extended else [.85,1.02,1.15,1.23,.32][finger]
	rest.basis *= Basis(Vector3.BACK,spread)*Basis(Vector3.RIGHT,bend*(1.-float(joint)*.18))
	return rest

static func _actor_pinch_offset(skeleton: Skeleton3D) -> Vector3:
	var center := Vector3.ZERO
	for finger: int in [0,4]:
		var tip := Transform3D.IDENTITY
		for joint in 3:
			var bone := RIGHT_HAND+1+finger*3+joint
			tip *= _finger_pose(skeleton,bone,finger,joint,false)
		center += tip*Vector3(0.,.012,0.)
	return center*.5

static func _hand_basis(palm: Vector3, fingers: Vector3) -> Basis:
	return Basis.looking_at(-palm.normalized(),fingers.normalized())

static func _weight(age: float) -> float:
	return smoothstep(.0,.14,age)*(1.-smoothstep(.55,END,age))

static func make_ring() -> MeshInstance3D:
	var metal := G.new()
	metal.smooth_skin = true
	var heights := [-.006,-.0048,-.0031,-.002,.002,.0031,.0048,.006]
	var radii := [.0128,.0141,.0142,.0142,.0142,.0142,.0141,.0128]
	var silver := Color("d0dee9")
	var black := Color("1b1e2d")
	for i in heights.size()-1:
		metal.taper(Vector3.UP*heights[i],Vector3.UP*heights[i+1],radii[i],radii[i+1],black if i in [1,5] else silver,1.,24,false)
	metal.taper(Vector3.UP*.006,Vector3.DOWN*.006,.0117,.0117,Color("afbbcd"),1.,24,false)
	for i in 24:
		var first := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/24.)
		var next := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/24.)
		for side in [-1,1]:
			var edge := Vector3.UP*.006*float(side)
			var a := edge+first*.0117
			var b := edge+first*.0128
			var c := edge+next*.0128
			var d := edge+next*.0117
			if side>0:
				metal.triangle(a,b,c,silver)
				metal.triangle(a,c,d,silver)
			else:
				metal.triangle(a,c,b,silver)
				metal.triangle(a,d,c,silver)
	var temporary := Node3D.new()
	var mesh: MeshInstance3D = metal.finish(temporary)
	temporary.remove_child(mesh)
	temporary.free()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var finish: StandardMaterial3D = mesh.material_override
	finish.metallic = .72
	finish.roughness = .24
	finish.emission_enabled = true
	finish.emission = Color("929ebe")
	finish.emission_energy_multiplier = .14
	return mesh
