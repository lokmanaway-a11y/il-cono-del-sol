extends RefCounted

const IK = preload("res://art/pose_ik.gd")
const Guards = preload("res://art/boxing_guards.gd")
const GLOVE = Vector3(0.,-.284,-.029)
const SOLE_TIP = Vector3(0.,-.115,-.164)

static func extension(progress: float) -> float:
	return smoothstep(.015,.29,progress) * (1.-smoothstep(.48,.72,progress))

static func apply(actor, state: Dictionary) -> void:
	var attacking: bool = actor.punch_time > 0.
	var charge: float = actor.punch_windup()
	var progress: float = 1.-actor.punch_time/actor.PUNCH_DURATION
	var drive := extension(progress) if attacking else 0.
	var action := smoothstep(.0,.13,progress)*(1.-smoothstep(.67,1.,progress)) if attacking else charge
	if attacking:
		action = maxf(action,charge*(1.-smoothstep(.12,.25,progress)))
	var idle: float = actor.combat_idle
	var weight := maxf(action,idle)
	if weight <= .001:
		return
	var style := Guards.style(actor.skin)
	var active: int = actor.punch_fist if attacking else actor.next_fist
	var side := float(active*2-1)
	var resting_side := float(style.rear*2-1) if idle > .001 else side
	var blend := action/weight
	var turn := lerpf(resting_side,side,blend)
	var pace := Vector2(state.vel.x,state.vel.z).length()
	var grounded: bool = state.get("grounded",true) and not state.crouch and not state.get("dashing",false) 		and not state.get("sliding",false) and state.get("wall_mode",0)==0
	var plant := weight*(1.-smoothstep(.15,1.9,pace)) if grounded else 0.
	if attacking:
		plant *= lerpf(.65,1.,actor.punch_strength)
	var breath_phase: float = actor.combat_clock*style.breath.x+actor.skin*1.7
	var rest_mix := idle*(1.-drive)*lerpf(1.,.52,blend)
	var breath: float = sin(breath_phase)*style.breath.y*rest_mix
	var sway := sin(breath_phase*.58+.57)*rest_mix
	var hips: Vector3 = (actor.limbs[4].position+actor.limbs[5].position)*.5
	var pelvis := Basis(Vector3.UP,lerpf(turn*float(style.chest.y)*.66,side*.35,drive))
	var loaded := charge if not attacking else lerpf(charge,.56,drive)
	var home: Vector3 = style.hips
	var planted_hips := Vector3(turn*home.x,home.y,home.z).lerp(Vector3(-side*.054,.797,-.166),drive)
	planted_hips += Vector3(.009*sway,.20*breath,.005*sway)
	if plant > .001:
		stance(actor,turn,side,planted_hips,pelvis,style,drive,plant)
	var base := hips.lerp(planted_hips,plant)
	var chest: Vector3 = style.chest
	var torso := Basis.from_euler(Vector3(lerpf(chest.x,-.375,drive)-breath*1.9,
		lerpf(turn*chest.y,side*.64,drive),lerpf(turn*chest.z,side*.075,drive)+sway*.026))
	var lean := Vector3(-side*.022*drive,-.008*loaded+breath,-.075*drive)
	var torso_pos := base+torso*Vector3(0.,.267,0.)+lean
	var step_center: Vector3 = actor.body.position + (base-hips)
	actor.body.position = step_center.lerp(torso_pos,weight)
	actor.body.basis = actor.body.basis.slerp(torso,weight)
	var skull: Node3D = actor.limbs[1]
	var head := torso_pos+torso*Vector3(turn*.014,.431,-.035)+Vector3(0.,-.48*breath,.003*sway)
	skull.position = skull.position.lerp(head,weight)
	var head_roll := lerpf(turn*float(style.head_roll),-side*.035,drive)
	skull.basis = skull.basis.slerp(Basis.from_euler(Vector3(state.pitch*.78+.10+breath*.8,-turn*.08,head_roll)),weight)
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,state.pitch)
	for i in 2:
		var hand_side := float(i*2-1)
		var socket := torso_pos+torso*Vector3(hand_side*.190,.205,-.002)
		var rest: Vector3 = style.lead.lerp(style.back,(1.+hand_side*turn)*.5)
		var arm_height := -.227 if i == active else -.257
		var raised := Vector3(.185,arm_height,-.172 if i == active else -.203)
		var glove := rest.lerp(raised,blend*.58+drive*.42)
		glove.x *= hand_side
		# Les bras suivent le thorax avec un léger décalage. Le coude
		# se détend vers le sol au repos, sans modifier la cible du direct.
		var loose := rest_mix*(1.-blend)
		glove.y += sin(breath_phase-.42+hand_side*.16)*.007*loose + .005*sway*hand_side
		glove.z -= .006*cos(breath_phase-.19*hand_side)*loose
		if i == active:
			glove.z += .021*loaded
			var hit := head+Vector3(side*.025,-.090,0.)+aim*.64
			arm(actor.limbs[2+i],actor.elbows[i],socket,(head+glove).lerp(hit,drive),Vector3(side*(.49-.16*loose),-.80,.14),weight)
			# Accompagner la pronation autour de l'avant-bras en gardant la cible au gant.
			actor.elbows[i].basis *= Basis(GLOVE.normalized(),side*.68*drive*weight)
		else:
			glove.y = lerpf(glove.y,-.109,drive)
			arm(actor.limbs[2+i],actor.elbows[i],socket,head+glove,Vector3(hand_side*(.44-.13*loose),-.91,-.16),weight)

static func arm(shoulder: Node3D, elbow: Node3D, socket: Vector3, target: Vector3, pole: Vector3, weight: float) -> void:
	var default_upper := shoulder.basis
	var default_lower := default_upper*elbow.basis
	var relaxed := shoulder.transform*elbow.transform*GLOVE
	var default_direction := shoulder.position.direction_to(relaxed)
	var default_pole := (default_upper*elbow.position).slide(default_direction).normalized()
	shoulder.position = shoulder.position.lerp(socket,weight)
	# Ramener les gants en ligne vers la garde avant de les abaisser.
	IK.reach(shoulder,elbow,GLOVE,relaxed.lerp(target,weight),default_pole.lerp(pole,weight),1.)
	var goal_lower := shoulder.basis*elbow.basis
	shoulder.basis = twist(default_upper,shoulder.basis,elbow.position.normalized(),weight)
	elbow.basis = shoulder.basis.inverse()*twist(default_lower,goal_lower,GLOVE.normalized(),weight)

static func twist(rest: Basis, goal: Basis, axis: Vector3, weight: float) -> Basis:
	var aligned := Basis(Quaternion(rest*axis,goal*axis))*rest
	return aligned.slerp(goal,weight)

static func stance(actor, turn: float, side: float, center: Vector3, pelvis: Basis, style: Dictionary, drive: float, weight: float) -> void:
	var feet: Vector4 = style.feet
	var foot_yaw: Vector2 = style.foot_yaw
	for i in 2:
		var sign_x := float(i*2-1)
		var rear := (1.+sign_x*turn)*.5
		var upper: Node3D = actor.limbs[4+i]
		var knee: Node3D = actor.knees[i]
		var shoe: Node3D = actor.shoes[i]
		var rest: Basis = upper.basis*knee.basis*shoe.basis
		var original_ankle: Vector3 = upper.transform*knee.transform*shoe.position
		var ankle := Vector3(sign_x*lerpf(feet.x,feet.y,rear),.114,lerpf(feet.z,feet.w,rear))
		var yaw := turn*lerpf(foot_yaw.x,foot_yaw.y,rear)
		var toe := ankle+Basis(Vector3.UP,yaw)*SOLE_TIP
		var foot := Basis.from_euler(Vector3(-.37*drive*rear,yaw+side*.59*drive*rear,0.))
		ankle = toe-foot*SOLE_TIP
		# À l'ouverture et au retour de la garde, soulever le pied qui se déplace.
		var step := Vector2(ankle.x-original_ankle.x,ankle.z-original_ankle.z).length()
		ankle.y += .092*sin(PI*weight)*smoothstep(.08,.30,step)
		upper.position = upper.position.lerp(center+pelvis*Vector3(sign_x*.098,0.,0.),weight)
		IK.reach(upper,knee,shoe.position,ankle,Vector3(sign_x*.20,0.,-.96),weight)
		shoe.basis = (upper.basis*knee.basis).inverse()*rest.slerp(foot,weight)
