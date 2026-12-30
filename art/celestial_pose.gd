extends RefCounted

const IK=preload("res://art/pose_ik.gd")
const Hands=preload("res://art/ultimate_pose.gd")
const SPELL=preload("res://sim/spells.gd").CELESTIAL
const DURATION=.73

static func weight(time:float)->float:
	return smoothstep(0.,.09,time)*(1.-smoothstep(.48,DURATION,time))

static func body(actor,time:float):
	var amount=weight(time)
	if amount<=0.:return
	var spine:Node3D=actor.limbs[0]
	var skull:Node3D=actor.limbs[1]
	var hips:Vector3=(actor.limbs[4].position+actor.limbs[5].position)*.5
	var chest=Transform3D(Basis(Vector3.RIGHT,.085),hips+Vector3(0.,.295,.021))
	spine.transform=spine.transform.interpolate_with(chest,amount)
	skull.position=skull.position.lerp(chest*Vector3(0.,.416,-.045),amount)
	skull.basis=skull.basis.slerp(Basis(Vector3.RIGHT,-.042),amount*.85)
	for i in 2:
		var side=2.*i-1.
		var upper:Node3D=actor.limbs[2+i]
		var shoulder=chest*Vector3(side*.191,.204,-.004)
		upper.position=upper.position.lerp(shoulder,amount)
		var wrist=shoulder+Vector3(side*.435,.012,-.175)
		IK.reach(upper,actor.elbows[i],Hands.WRIST,wrist,Vector3(side*.10,-.86,.42),amount)

static func palm(i:int)->Basis:
	var side=2.*i-1.
	return Hands.hand_axis(Vector3(side*.045,1.,.035),Vector3(side*.82,0.,-.57))

static func fingers(rig,time:float):
	var amount=weight(time)
	if amount<=0.:return
	for i in 2:rig.open_hand(i,palm(i),amount)

static func first_person(hand:MeshInstance3D,i:int,time:float):
	var amount=weight(time)
	if amount>.24:
		if not hand.has_meta("unarmed"):hand.set_meta("unarmed",hand.mesh)
		var key=Hands.PALM*2+i
		if not Hands.alternate.has(key):Hands.alternate[key]=Hands._sculpt(i,Hands.PALM)
		hand.mesh=Hands.alternate[key]
	elif hand.has_meta("unarmed"):
		hand.mesh=hand.get_meta("unarmed")
		hand.remove_meta("unarmed")
	if amount<=0.:return
	var side=2.*i-1.
	hand.position=hand.position.lerp(Vector3(side*.442,-.172,-.606),amount)
	hand.quaternion=hand.quaternion.slerp(palm(i).get_rotation_quaternion(),amount)
