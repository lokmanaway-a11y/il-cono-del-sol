extends RefCounted

const IK = preload("res://art/pose_ik.gd")
const Hand = preload("res://art/tusk_hand.gd")
const UltimatePose = preload("res://art/ultimate_pose.gd")
const WRIST = Vector3(0.,-.23,-.008)
const LEFT_HAND = 32
const SHOTS = 5
const MIN_VISIBLE = .045

var rounds := 0
var remaining := 0.
var weight := 0.
var time := 0.
var shot_age := 1.
var blocked := false
var fold: Array[float] = [0.,0.,0.,0.,0.]
var light: Array[float] = [0.,0.,0.,0.,0.]
var _world_orbit: Hand.Orbit
var _world_hand: Hand
var _dummy_layers := 0

func advance(state: Dictionary, dt: float, interrupt: bool) -> void:
	var count := clampi(state.get("tusk",0),0,SHOTS)
	var seconds := maxf(state.get("tusk_time",0.),0.)
	if count > rounds and seconds > 0.:
		if rounds == 0:
			time = 0.
			shot_age = 1.
		for finger in 5-count:
			fold[finger] = 1.
	elif count < rounds and (seconds > 0. or (rounds == 1 and remaining > .10)):
		shot_age = 0.
	rounds = count
	remaining = seconds
	blocked = interrupt
	shot_age += dt
	time += dt
	var hold := not blocked and ((count > 0 and seconds > 0.) or shot_age < .15)
	weight = move_toward(weight,1. if hold else 0.,dt * (6.8 if hold else 6.1))
	for finger in 5:
		var spent := finger < SHOTS-count
		fold[finger] = move_toward(fold[finger],1. if spent else 0.,dt * (9.5 if spent else 7.8))
		light[finger] = smoothstep(.10,.82,weight) * (1.-smoothstep(.0,.68,fold[finger]))

func active() -> bool:
	return not blocked and weight > MIN_VISIBLE

# Le nombre de tirs est celui d'avant le départ de l'ongle.
func muzzle(before_shot: int) -> Vector3:
	if _world_orbit != null and _world_orbit.visible:
		return _world_orbit.muzzle(SHOTS-before_shot)
	if _world_hand != null and _world_hand.visible:
		return _world_hand.nails.muzzle(SHOTS-before_shot)
	return Vector3.INF

func view_muzzle(hand: MeshInstance3D, before_shot: int) -> Vector3:
	var view := hand.get_node_or_null("MainTusk") as Hand
	if view != null and view.is_visible_in_tree():
		return view.nails.muzzle(SHOTS-before_shot)
	return Vector3.INF

func recoil() -> float:
	return smoothstep(0.,.032,shot_age) * (1.-smoothstep(.050,.188,shot_age))

func _palm(direction: Vector3) -> Basis:
	var tilt := .11 * recoil() + .022 * sin(time * 10.)
	var fingers := direction * (.72-tilt) + Vector3(.20,.64+tilt,0.)
	var face := direction * .72 + Vector3(.09,-.72,0.)
	return UltimatePose.hand_axis(fingers,face)

func body(actor, pitch: float) -> void:
	if not active():
		return
	var blend := smoothstep(.0,1.,weight)
	var direction := Vector3.FORWARD.rotated(Vector3.RIGHT,pitch)
	var kick := recoil()
	var upper: Node3D = actor.limbs[2]
	var lower: Node3D = actor.elbows[0]
	var shoulder: Vector3 = actor.body.transform * Vector3(-.193,.209,-.029)
	upper.position = upper.position.lerp(shoulder,blend*.78)
	var target := upper.position + direction * (.476-.077*kick) + Vector3(.181,.059+.016*kick,0.)
	IK.reach(upper,lower,WRIST,target,Vector3(-.48,-.77,.35),blend)

func world_hand(actor, pitch: float) -> void:
	if not active():
		if _world_orbit != null:
			_world_orbit.hide()
		if _world_hand != null and _world_hand.visible:
			_world_hand.hide()
			actor.elbows[0].layers = _dummy_layers
		return
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,pitch)
	var palm := _palm(aim)
	if actor.rig:
		_rig_hand(actor,aim,palm)
		return
	if _world_hand == null:
		_world_hand = _build_hand(actor,actor,false)
		_dummy_layers = actor.elbows[0].layers
	var arm: Transform3D = actor.limbs[2].transform * actor.elbows[0].transform
	actor.elbows[0].layers = 0
	_world_hand.position = arm * WRIST
	_world_hand.basis = palm
	_world_hand.forearm.basis = palm.inverse() * Basis(Quaternion(Vector3.UP, (arm.basis * WRIST).normalized()))
	_world_hand.show()
	_world_hand.articulate(fold,weight,time,palm.inverse()*aim,light)

func _rig_hand(actor, aim: Vector3, palm: Basis) -> void:
	var rig = actor.rig
	var skeleton: Skeleton3D = rig.skeleton
	var w := smoothstep(.0,1.,weight)
	var hand: Transform3D = rig._bone[LEFT_HAND]
	rig._put(LEFT_HAND,hand.basis.slerp(palm,w),hand.origin)
	rig.invalidate_grip()
	for finger in 5:
		for part in 3:
			var index := LEFT_HAND+1+finger*3+part
			var phalanx := skeleton.get_bone_rest(index)
			var spread: float = Hand.SPREAD[finger]*(1.-fold[finger]*.63) if part == 0 else .0
			var maximum: float = (rig.THUMB if finger == 4 else rig.FLEX)[part]
			phalanx.basis = Basis(Vector3.BACK,spread) * phalanx.basis * Basis(Vector3.RIGHT,lerpf(.015,maximum,fold[finger]))
			skeleton.set_bone_pose(index,skeleton.get_bone_pose(index).interpolate_with(phalanx,w))
	prepare_world(actor)
	_world_orbit.show()
	var to_actor: Transform3D = actor.global_transform.affine_inverse() * skeleton.global_transform
	for finger in 5:
		var last := LEFT_HAND+3+finger*3
		var tip := to_actor * skeleton.get_bone_global_pose(last)
		tip.origin += tip.basis.y * float(Hand.LENGTHS[finger][2])
		_world_orbit.place(finger,tip,aim,time,light[finger])

func prepare_world(actor) -> void:
	if actor.rig and _world_orbit == null:
		_world_orbit = Hand.make_orbits(actor,false)
		_world_orbit.hide()

func prepare_view(actor,hand:MeshInstance3D) -> Hand:
	var view := hand.get_node_or_null("MainTusk") as Hand
	if view != null and view.view_skin != actor.skin:
		hand.layers = view.view_layers
		view.free()
		view = null
	if view == null:
		view = _build_hand(actor,hand,true)
		view.view_layers = hand.layers
		view.view_skin = actor.skin
		view.hide()
	return view

func first_person(actor, hand: MeshInstance3D, enabled: bool) -> bool:
	var view := hand.get_node_or_null("MainTusk") as Hand
	if not enabled or not active():
		if view != null and view.visible:
			view.hide()
			hand.layers = view.view_layers
		return false
	view=prepare_view(actor,hand)
	var amount := smoothstep(.0,1.,weight)
	var kick := recoil()
	var aim := Vector3.FORWARD
	var palm := _palm(aim)
	hand.position = hand.position.lerp(Vector3(-.185-.018*kick,-.167+.022*kick,-.647+.098*kick),amount)
	hand.quaternion = hand.quaternion.slerp(palm.get_rotation_quaternion(),amount)
	hand.layers = 0
	view.show()
	view.articulate(fold,weight,time,hand.quaternion.inverse()*aim,light)
	return true

func _build_hand(actor, parent: Node3D, view: bool) -> Hand:
	var model := Hand.new()
	model.name = "MainTusk"
	parent.add_child(model)
	model.build(Color(actor.SKIN[actor.skin]),Color(actor.JACKETS[actor.skin]),Color(actor.ACCENTS[actor.skin]),view)
	return model
