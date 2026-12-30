extends RefCounted

const Orb = preload("res://art/rasengan_orb.gd")
const Hand = preload("res://art/rasengan_hand.gd")
const Hands = preload("res://art/ultimate_pose.gd")
const IK = preload("res://art/pose_ik.gd")
const WRIST = Vector3(0.,-.23,-.008)
const WORLD_ORB = "RasenganSphère"
const VIEW_HAND = "MainRasengan"
const VIEW_ORB = "Sphère"
var phase := 0.
var weight := 0.
var drive := 0.
var duration := 0.
var progress := 0.
var presentation_blocked := false
var striking := false
var used := false
var side := 1
var _orb: Orb
var _dummy: Hand
var _hidden_elbow := -1
var _elbow_layers := 1

func build(actor) -> void:
	_orb = Orb.new()
	_orb.name = WORLD_ORB
	actor.add_child(_orb)
	_orb.build(false)
	if actor.rig == null:
		_dummy = Hand.new()
		actor.add_child(_dummy)
		_dummy.build(false,1,actor.skin,Color(actor.SKIN[actor.skin]),Color(actor.JACKETS[actor.skin]),Color(actor.ACCENTS[actor.skin]))
		Hand.prepare(actor.skin,0,Color(actor.SKIN[actor.skin]),Color(actor.JACKETS[actor.skin]),Color(actor.ACCENTS[actor.skin]))

static func prepare_view(hand: MeshInstance3D, skin: int, side: int, complexion: Color, jacket: Color, trim: Color) -> Hand:
	var model := Hand.new()
	model.name = VIEW_HAND
	hand.add_child(model)
	model.build(true,side,skin,complexion,jacket,trim)
	var orb := Orb.new()
	orb.name = VIEW_ORB
	model.add_child(orb)
	orb.build(true)
	return model

static func prewarm(parent: Node3D, complexions: Array, jackets: Array, accents: Array) -> Node3D:
	var holder := Node3D.new()
	holder.name = "PréchauffeRasengan"
	parent.add_child(holder)
	Orb.prepare()
	for skin in complexions.size():
		for i in 2:
			Hand.prepare(skin,i,Color(complexions[skin]),Color(jackets[skin]),Color(accents[skin]))
	for view in [false,true]:
		var witness := Orb.new()
		holder.add_child(witness)
		witness.build(view)
		witness.position.x = .27 if view else -.27
		witness.animate(.19 if view else .43,1.)
	return holder

func release(empowered: bool, arm_side: int) -> void:
	striking = empowered
	if empowered:
		used = true
		side = arm_side
		weight = maxf(weight,.82)

func advance(actor, state: Dictionary, dt: float, blocked: bool) -> void:
	var remaining: float = state.get("rasengan",0.)
	if remaining <= 0. or remaining > duration+.35:
		used = false
	duration = remaining
	presentation_blocked = blocked
	phase += dt
	striking = striking and actor.punch_time>0.
	progress = 1.-actor.punch_time/actor.PUNCH_DURATION if striking else 0.
	drive = actor.punch_extension() if striking else 0.
	if blocked:
		weight = 0.
		return
	if striking:
		weight = 1.-smoothstep(.72,1.,progress)
	elif remaining > 0. and not used and actor.punch_time <= 0.:
		weight = move_toward(weight,1.,dt*8.4)
		side = actor.next_fist
	else:
		weight = move_toward(weight,0.,dt*8.5)

func active() -> bool:
	return not presentation_blocked and weight>.021

func _orb_size() -> float:
	var energy := smoothstep(.10,.86,weight)
	if striking:
		energy *= 1.-smoothstep(.32,.54,progress)
	return energy

func _palm(direction: Vector3, view: bool) -> Basis:
	var sign_x := float(side*2-1)
	var wave := .055*sin(phase*4.4)*(1.-drive)
	var resting_direction := Vector3(-sign_x*(.68+wave),.21,-.74) if view else Vector3(-sign_x*(.24+wave),.26,-.95)
	var resting_normal := Vector3(sign_x*.18,1.,.04) if view else Vector3(sign_x*.23,1.,-.08)
	var push_direction := Vector3(sign_x*.08,1.,0.).slide(direction).normalized()
	var hold := Hands.hand_axis(resting_direction,resting_normal)
	var push := Hands.hand_axis(push_direction,direction)
	return hold.slerp(push,drive)

func _center(view:=false) -> Vector3:
	var bob := (1.-drive)*sin(phase*5.4)*.009
	var hover := Orb.RADIUS+.024+(.028*(1.-drive) if view else .0)
	return Vector3(.006*cos(phase*3.1)*(1.-drive),lerpf(.078,.074,drive),lerpf(.052,hover,weight)+bob)

func body(actor, pitch: float) -> void:
	if not active():
		return
	var sign_x := float(side*2-1)
	var upper: Node3D = actor.limbs[side+2]
	var lower: Node3D = actor.elbows[side]
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,clampf(pitch,-1.47,1.47))
	var wrist: Vector3 = actor.body.position+Vector3(sign_x*(.30+.009*sin(phase*4.2)),.032+.018*sin(phase*4.9),-.235)
	var strike: Vector3 = upper.position+aim*.481+Vector3(-sign_x*.056,.054,0.)
	var target := wrist.lerp(strike,drive)
	IK.reach(upper,lower,WRIST,target,Vector3(sign_x*.50,-.90,.20),smoothstep(.0,1.,weight))

func world_hand(actor, pitch: float) -> void:
	if not active():
		_orb.hide()
		if _dummy != null:
			_dummy.hide()
		_restore_elbow(actor)
		return
	var direction := Vector3.FORWARD.rotated(Vector3.RIGHT,clampf(pitch,-1.47,1.47))
	var palm := _palm(direction,false)
	var wrist: Vector3
	if actor.rig != null:
		var index := 32 if side == 0 else 11
		actor.rig.open_hand(side,palm,smoothstep(.0,1.,weight))
		var pose: Transform3D = actor.rig._bone[index]
		palm = pose.basis
		wrist = pose.origin
	else:
		_dummy.configure(side,actor.skin,Color(actor.SKIN[actor.skin]),Color(actor.JACKETS[actor.skin]),Color(actor.ACCENTS[actor.skin]))
		var arm: Transform3D = actor.limbs[side+2].transform*actor.elbows[side].transform
		wrist = arm*WRIST
		_dummy.position = wrist
		_dummy.basis = palm
		_dummy.forearm.basis = palm.inverse()*Basis(Quaternion(Vector3.UP,(arm.basis*WRIST).normalized()))
		if _hidden_elbow != side:
			_restore_elbow(actor)
			_hidden_elbow = side
			_elbow_layers = actor.elbows[side].layers
			actor.elbows[side].layers = 0
		_dummy.show()
	_orb.position = wrist+palm*_center()
	_orb.animate(phase,_orb_size())

func _restore_elbow(actor) -> void:
	if _hidden_elbow >= 0:
		actor.elbows[_hidden_elbow].layers = _elbow_layers
		_hidden_elbow = -1

func first_person(actor, hand: MeshInstance3D, index: int, enabled: bool) -> bool:
	var model := hand.get_node_or_null(VIEW_HAND) as Hand
	if model == null:
		return false
	if not enabled or not active() or index != side:
		if model.hiding_fist:
			hand.layers = model.fist_layers
			model.hiding_fist = false
		model.hide()
		return false
	if not model.hiding_fist:
		model.fist_layers = hand.layers
		model.hiding_fist = true
	model.configure(side,actor.skin,Color(actor.SKIN[actor.skin]),Color(actor.JACKETS[actor.skin]),Color(actor.ACCENTS[actor.skin]))
	var sign_x := float(side*2-1)
	var standing := Vector3(sign_x*(.326+.008*sin(phase*4.2)),-.302+.012*sin(phase*4.9),-.572)
	var thrust := Vector3(sign_x*.136,-.205,-.762)
	var w := smoothstep(.0,1.,weight)
	hand.position = hand.position.lerp(standing.lerp(thrust,drive),w)
	hand.quaternion = hand.quaternion.slerp(_palm(Vector3.FORWARD,true).get_rotation_quaternion(),w)
	hand.layers = 0
	model.show()
	var orb := model.get_node(VIEW_ORB) as Orb
	orb.position = _center(true)
	orb.animate(phase,_orb_size())
	return true

func contact(hand: MeshInstance3D = null) -> Vector3:
	var orb := _orb if hand == null else hand.get_node_or_null(NodePath(VIEW_HAND+"/"+VIEW_ORB)) as Orb
	if orb != null and orb.visible and (hand == null or orb.is_visible_in_tree()):
		return orb.global_position
	return Vector3.INF
