extends Node3D
const G=preload("res://art/geometry.gd")
const JACKETS=["fff1d2","183347","e66338","322440","d09358"]
const ACCENTS=["ff362b","4de5d3","ffe88d","f18ba8","bd2929"]
const HAIR=["191824","272038","ede0bf","723d52","d09358"]
const SKIN=["df9a76","a36049","d4986d","e1a47d","d29361"]
const DARK="191725"
const TAPE="fff0c8"
const NAVY="25243a"
var limbs=[]
var knees=[]
var elbows=[]
var phase=0.
var recoil=0.
var strike=0.
var scarf:MeshInstance3D
var gesture:=0.
var sideways:=false
const IK=preload("res://art/pose_ik.gd")

func incant():
	gesture=.57
	sideways=not sideways

func pull_mask(dt:float):
	if not scarf or gesture<=0.:return
	gesture=maxf(0.,gesture-dt)
	var t=.57-gesture
	var grab=smoothstep(.0,.13,t)*(1.-smoothstep(.38,.57,t))
	var pull=smoothstep(.105,.255,t)*(1.-smoothstep(.335,.475,t))
	var offset=(Vector3(.158,-.088,-.076) if sideways else Vector3(.018,-.133,-.064))*pull
	scarf.material_override.set_shader_parameter("pull",offset)
	var hand=0 if next_fist==1 and windup>.05 else 1
	var sign_x=hand*2.-1.
	var head=limbs[1]
	head.basis=head.basis*Basis(Vector3.RIGHT,-.11*grab)
	var target=head.transform*(Vector3(.046*sign_x,-.067,-.178)+offset)
	IK.reach(limbs[hand+2],elbows[hand],Vector3(0,-.293,-.02),target,Vector3(sign_x*.92,-.9,-.35),grab)

var fist=1
var skin:int
var body:Node3D
var status_ring
var ribbons=[]
var shoes=[]
var motion=preload("res://art/motion.gd").new()
var history=[]
var animation_clock=0.
var spirit
var pieces=[]
var ghost_delay=0.

func _skin_mesh():
	var g = G.new()
	g.smooth_skin = true
	return g

func build(index:int):
	skin=index
	var coat=JACKETS[skin]
	var color=ACCENTS[skin]
	var hair=HAIR[skin]
	var face=SKIN[skin]
	var g=_skin_mesh()
	var robot=skin==4
	var black=NAVY if !robot else "92593f"
	# Blouson court, ceinture et sac en bandoulière.
	g.taper(Vector3(0,-.31,0),Vector3(0,-.13,0),.199,.155,black,.733,10)
	g.taper(Vector3(0,-.18,0),Vector3(0,.075,-.01),.174,.222,coat,.70,10)
	g.taper(Vector3(0,.075,-.01),Vector3(0,.17,-.014),.222,.231,coat,.715,10)
	g.taper(Vector3(0,.17,-.014),Vector3(0,.255,-.001),.231,.12,coat,.71,10)
	g.taper(Vector3(0,.24,0),Vector3(0,.357,-.014),.077,.072,face,.98)
	g.taper(Vector3(0,-.19,0),Vector3(0,-.152,0),.185,.184,black,.75)
	g.taper(Vector3(0,.231,0),Vector3(0,.296,-.004),.159,.146,color,.84,10)
	g.taper(Vector3(0,.199,0),Vector3(0,.249,0),.172,.163,DARK,.81,10)
	g.bar(Vector3(0,-.151,-.119),Vector3(0,.2,-.18),.016,black)
	g.box(Vector3(.083,.098,-.158),Vector3(.065,.037,.021),color)
	g.cushion(Vector3(.11,-.236,.099),Vector3(.131,.091,.069),Vector3(.025,.025,.02),DARK)
	g.box(Vector3(.119,-.217,.135),Vector3(.086,.015,.013),color)
	g.box(Vector3(-.052,-.212,-.131),Vector3(.094,.049,.043),"ad8c73")
	if !robot:
		g.bar(Vector3(-.147,-.151,-.103),Vector3(.133,.233,-.146),.052,NAVY,.025)
		g.bar(Vector3(-.162,-.154,.107),Vector3(.148,.228,.115),.056,NAVY,.026)
		g.cushion(Vector3(-.029,.026,.148),Vector3(.237,.276,.095),Vector3(.05,.052,.033),DARK,Basis(Vector3.BACK,-.12))
		g.cushion(Vector3(-.024,.027,.194),Vector3(.209,.237,.02),Vector3(.046,.047,.009),"343347",Basis(Vector3.BACK,-.12))
		g.bar(Vector3(-.114,-.065,.205),Vector3(.055,-.084,.205),.014,color)
		for j in 17:
			var a=TAU*j/19
			g.bar(Vector3(.056*cos(a)-.024,.037+.056*sin(a),.21),Vector3(.056*cos(a+.33)-.024,.037+.056*sin(a+.33),.21),.01,TAPE)
		g.bar(Vector3(-.091,-.019,.219),Vector3(.047,.108,.219),.018,color)
		for j in 2:g.box(Vector3(.094,-.03+j*.051,.185),Vector3(.025,.027,.043),color)
	body=g.finish(self)
	body.position.y=1.192
	limbs.append(body)
	g=_skin_mesh()
	g.taper(Vector3(0,-.13,-.04),Vector3(0,-.032,0),.067,.121,face,1.08,9)
	g.taper(Vector3(0,-.032,0),Vector3(0,.097,0),.121,.109,face,1.09,9)
	g.taper(Vector3(0,.066,.007),Vector3(0,.151,.02),.142,.077,hair,1.09,10)
	if !robot:
		g.taper(Vector3(0,-.083,.076),Vector3(0,.113,.054),.091,.134,hair,.81,10)
		for j in 14:
			var a=TAU*j/14.
			var v=Vector3(.082*cos(a),.085,.096*sin(a)+.002)
			var tip=v+Vector3(.064*cos(a)-.024,-.066-.044*(j%3),.054*sin(a)+.012)
			if skin==1:tip=v+Vector3(.045*cos(a),.04+.012*(j%3),.064*sin(a))
			if skin==2:tip=v+Vector3(.093*cos(a)-.04,.01+.045*(j%3),.065*sin(a)+.033)
			if j in [10,11]:tip.y=.018
			g.taper(v,tip,.069,.004,hair,1,5)
		for side in [-1,1]:
			g.box(Vector3(.051*side,-.014,-.12),Vector3(.056,.017,.016),TAPE)
			g.box(Vector3(.045*side,-.014,-.13),Vector3(.017,.023,.014),DARK)
			g.bar(Vector3(.023*side,.001,-.137),Vector3(.082*side,.016,-.111),.011,DARK)
			g.box(Vector3(.126*side,-.035,.004),Vector3(.019,.046,.032),color)
		g.bar(Vector3(-.023,-.082,-.114),Vector3(.023,-.082,-.114),.007,DARK)
		if skin in [0,3]:
			g.taper(Vector3(.012,.111,.089),Vector3(.024,.158,.14),.074,.058,color,1.,7)
			g.taper(Vector3(.024,.15,.13),Vector3(.029,.207,.19),.079,.054,hair,1.,7)
			g.taper(Vector3(.025,.191,.167),Vector3(-.021,.094,.279),.064,.019,hair,1.,6)
	else:
		g.box(Vector3(0,-.002,-.125),Vector3(.22,.063,.029),DARK)
		for side in [-1,1]:g.box(Vector3(side*.057,0,-.143),Vector3(.039,.032,.016),color)
	var head=g.finish(self)
	head.position=Vector3(0,1.641,-.027)
	limbs.append(head)
	if not robot:
		g=_skin_mesh()
		g.taper(Vector3(0,-.15,-.019),Vector3(0,-.092,-.019),.1,.122,NAVY,1.12,16,false)
		g.taper(Vector3(0,-.092,-.019),Vector3(0,-.048,-.019),.122,.13,DARK,1.12,16,false)
		g.taper(Vector3(0,-.054,-.019),Vector3(0,-.046,-.019),.132,.132,color,1.13,16,false)
		scarf=g.finish(head)
		scarf.extra_cull_margin=.3
		var cloth=ShaderMaterial.new()
		cloth.shader=preload("res://art/bandana.gdshader")
		scarf.material_override=cloth
	if !robot:
		for i in 2:
			g=_skin_mesh()
			g.taper(Vector3.ZERO,Vector3(.033*i,-.248-.134*i,.041),.037,.018,color,.35,5)
			var tail=g.finish(body)
			tail.position=Vector3(.09+i*.021,.265,.132)
			ribbons.append(tail)
	for side in [-1,1]:
		g=_skin_mesh()
		g.taper(Vector3.ZERO,Vector3(.014*side,-.283,0),.085,.058,face,.96)
		g.cushion(Vector3(0,.014,0),Vector3(.19,.168,.184),Vector3(.092,.082,.09),coat)
		g.taper(Vector3(0,.038,0),Vector3(.012*side,-.134,0),.091,.087,coat,.96)
		g.taper(Vector3(.012*side,-.122,0),Vector3(.012*side,-.153,0),.088,.087,color)
		if side==1:g.taper(Vector3(.012,-.163,0),Vector3(.013,-.225,0),.073,.068,black)
		var upper=g.finish(self)
		upper.position=Vector3(.22*side,1.374,-.008)
		limbs.append(upper)
		g=_skin_mesh()
		g.cushion(Vector3.ZERO,Vector3(.136,.134,.138),Vector3(.067,.066,.068),black)
		g.taper(Vector3.ZERO,Vector3(0,-.256,0),.064,.043,face)
		g.taper(Vector3.ZERO,Vector3(0,-.194,0),.067,.053,black)
		g.taper(Vector3(0,-.163,0),Vector3(0,-.215,0),.06,.051,color)
		g.taper(Vector3(0,-.218,0),Vector3(0,-.31,-.019),.048,.06,black,1.08,7)
		g.cushion(Vector3(0,-.298,-.02),Vector3(.095,.092,.127),Vector3(.038,.039,.045),color if side>0 else black)
		g.cushion(Vector3(-side*.045,-.275,-.073),Vector3(.053,.081,.052),Vector3(.024,.03,.025),black)
		var lower=g.finish(upper)
		lower.position=Vector3(.014*side,-.266,0)
		elbows.append(lower)
	for side in [-1,1]:
		g=_skin_mesh()
		g.taper(Vector3(0,.036,0),Vector3(.009*side,-.403,0),.114,.088,black,.98)
		g.cushion(Vector3(.077*side,-.146,.006),Vector3(.078,.188,.166),Vector3(.028,.049,.043),DARK)
		g.box(Vector3(.111*side,-.09,.009),Vector3(.021,.028,.155),color if side==1 else TAPE)
		g.taper(Vector3(.009*side,-.265,0),Vector3(.009*side,-.305,0),.104,.097,DARK)
		var leg=g.finish(self)
		leg.position=Vector3(.102*side,.918,0)
		limbs.append(leg)
		g=_skin_mesh()
		g.cushion(Vector3.ZERO,Vector3(.181,.184,.182),Vector3(.089,.09,.089),black)
		g.taper(Vector3.ZERO,Vector3(0,-.39,.012),.088,.058,black)
		g.taper(Vector3(0,-.223,.01),Vector3(0,-.246,.011),.081,.077,color)
		g.taper(Vector3(0,-.26,.011),Vector3(0,-.325,.012),.079,.071,DARK)
		g.taper(Vector3(0,-.318,.012),Vector3(0,-.421,.012),.065,.06,TAPE)
		var calf=g.finish(leg)
		calf.position=Vector3(.009*side,-.393,0)
		knees.append(calf)
		g=_skin_mesh()
		g.taper(Vector3(0,.004,.003),Vector3(0,-.070,.007),.083,.088,color,1.1)
		g.cushion(Vector3(0,-.075,-.066),Vector3(.156,.083,.288),Vector3(.06,.038,.068),color)
		g.cushion(Vector3(0,-.110,-.071),Vector3(.157,.036,.305),Vector3(.056,.012,.06),TAPE)
		g.box(Vector3(0,-.065,.077),Vector3(.13,.039,.018),DARK)
		for j in 3:g.box(Vector3(0,-.030,-.089-j*.031),Vector3(.113,.012,.014),TAPE)
		var shoe=g.finish(calf)
		shoe.position=Vector3(0,-.393,.012)
		shoes.append(shoe)
	pieces=limbs+elbows+knees+shoes+ribbons
	if scarf:pieces.append(scarf)
	preview("Idle_Loop",0.)
	var ring=TorusMesh.new()
	ring.inner_radius=.49
	ring.outer_radius=.522
	ring.rings=24
	ring.ring_segments=5
	status_ring=MeshInstance3D.new()
	status_ring.mesh=ring
	status_ring.material_override=StandardMaterial3D.new()
	status_ring.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(status_ring)
	status_ring.visible=false

func preview(id: String,ratio: float):
	motion.sample(pieces,id,ratio,0.,0.)
	for i in ribbons.size():
		var streaming = id in ["Sprint_Loop","Jog_Fwd_Loop","Roll","Slide_Loop","Swim_Fwd_Loop"]
		ribbons[i].rotation=Vector3((-.98 if streaming else -.34)+.11*sin(ratio*TAU+i),.16*i,.21+sin(ratio*TAU+i)*.15)

const PunchCharge = preload("res://art/punch_charge.gd")
const PUNCH_DURATION = .24
var next_fist := 1
var punch_fist := 1
var punch_time := 0.
var punch_strength := 0.
var windup := 0.
var waiting_for_clear_charge := false
var punch_glow: Node3D

func release_punch(side: int, strength: float):
	punch_fist = side
	next_fist = 1 - side
	punch_strength = strength
	punch_time = PUNCH_DURATION
	waiting_for_clear_charge = true
	windup = 0.
	strike = 0.

func punch_extension() -> float:
	var progress := 1. - punch_time / PUNCH_DURATION
	return smoothstep(0., .33, progress) * (1. - smoothstep(.44, 1., progress))

func punch_windup() -> float:
	if punch_time <= 0.:
		return smoothstep(0., .75, pow(windup, .76))
	return (1. - smoothstep(0., .34, 1. - punch_time / PUNCH_DURATION)) * lerpf(.14, 1., punch_strength)

func punch_charge_light() -> float:
	if punch_time <= 0.:
		return windup
	return punch_strength * (1. - smoothstep(.18, .27, 1. - punch_time / PUNCH_DURATION))

func punch_burst() -> float:
	var progress := 1. - punch_time / PUNCH_DURATION
	if punch_strength < .42 or progress < .24 or progress >= .86:
		return 0.
	return .01 + .99 * smoothstep(.24, .86, progress)

func update_windup(s, dt: float, interrupted: bool):
	punch_time = 0. if interrupted else move_toward(punch_time, 0., dt)
	var charge: float = s.charge
	# La frappe et l’état du combattant peuvent arriver dans un ordre différent.
	# Attendre la fin de la charge relâchée avant de montrer le poing suivant.
	if waiting_for_clear_charge:
		if charge <= 0. or (punch_time < .09 and charge < .24):
			waiting_for_clear_charge = false
		else:
			charge = 0.
	if interrupted or s.stun > 0.:
		windup = 0.
	else:
		windup = lerpf(windup, charge, 1. - exp(-dt * (30. if charge > 0. else 38.)))

func windup_pose(s):
	var reach := punch_extension()
	var loaded := punch_windup()
	var active := punch_fist if punch_time > 0. else next_fist
	if loaded <= .001 and reach <= .001:
		return
	var side := float(active * 2 - 1)
	var hips: Vector3 = (limbs[4].position + limbs[5].position) * .5
	var running=clampf(Vector2(s.vel.x,s.vel.z).length()/7.,0.,1.)
	var torso := Basis.from_euler(Vector3(.17 * loaded - .14 * reach,
		-side * (.56 * loaded - .49 * reach), -side * (.16 * loaded - .08 * reach)))
	var lean := Vector3(side * (.043 * loaded - .021 * reach), -.073 * loaded, .066 * loaded - .052 * reach)
	# Le pivot suit la ceinture pendant la foulée, sans translation du bassin.
	var waist:Vector3=body.position-body.basis.y*.225
	hips=hips.lerp(waist,running)
	lean*=1.-running
	torso=Basis.IDENTITY.slerp(torso,1.-running*.56)
	for i in 4:
		limbs[i].position = hips + torso * (limbs[i].position - hips) + lean
	limbs[0].basis = torso * limbs[0].basis
	# La tête suit le déplacement des épaules tout en gardant la cible en vue.
	limbs[1].basis = Basis(Vector3.BACK, -side * .10 * loaded) * limbs[1].basis
	var swing := maxf(loaded, reach)
	var armed = limbs[active + 2]
	var guard = limbs[3 - active]
	var cocked := Basis.from_euler(Vector3(-.43, 0., side * .69))
	var extended := Basis.from_euler(Vector3(1.48 + s.pitch * .83, 0., side * .07))
	var raised := Vector3(side * .32, .94, -.12).normalized()
	var folded := cocked.inverse() * Basis(Quaternion(Vector3.DOWN, raised)) * Basis(Vector3.UP, side * .32)
	armed.basis = armed.basis.slerp(cocked, loaded).slerp(extended, reach)
	elbows[active].basis = elbows[active].basis.slerp(folded, loaded)
	elbows[active].basis = elbows[active].basis.slerp(Basis(Vector3.RIGHT, .12), reach)
	guard.basis = guard.basis.slerp(Basis.from_euler(Vector3(.66, 0., -side * .38)), swing * .91)
	elbows[1 - active].basis = elbows[1 - active].basis.slerp(Basis.from_euler(Vector3(1.48, 0., side * .30)), swing)

func show_punch_glow():
	var burst := punch_burst()
	var amount := punch_charge_light()
	if amount <= .025 and burst <= 0.:
		if punch_glow != null:punch_glow.hide()
		return
	if punch_glow == null:
		punch_glow = PunchCharge.new()
		add_child(punch_glow)
		punch_glow.build(false)
	var index := punch_fist if punch_time > 0. else next_fist
	var forearm: Transform3D = limbs[index + 2].transform * elbows[index].transform
	punch_glow.position = forearm * Vector3(0., -.284, -.029)
	punch_glow.basis = forearm.basis
	punch_glow.show_charge(amount, burst, phase)

# Rejouer les articulations qui accompagnaient le parcours, même si on avait
# alors les mains prises ou si le lanceur était en première personne.
func remember(dt):
	animation_clock+=dt
	if not history.is_empty() and animation_clock-history.back()[0] < .031:return
	var frame=[animation_clock]
	for piece in pieces:frame.append(piece.transform)
	history.push_back(frame)
	while not history.is_empty() and history[0][0]<animation_clock-3.1:history.pop_front()

func rewind_pose(time):
	if history.is_empty():return
	var target=animation_clock-3.*clampf(1.-time/.75,0.,1.)
	var j=history.size()-1
	while j>0 and history[j-1][0]>target:j-=1
	var a=history[maxi(0,j-1)]
	var b=history[j]
	var t=clampf((target-a[0])/maxf(.001,b[0]-a[0]),0.,1.)
	for i in pieces.size():
		pieces[i].transform=a[i+1].interpolate_with(b[i+1],t)

func pose(s,dt):
	var speed=Vector2(s.vel.x,s.vel.z).length()
	var pin=s.get("pin",0.)>0
	var reverse=s.get("rewind",0.)>0
	phase+=dt*(2.3+minf(13.5,speed*1.6))
	update_windup(s, dt, pin or reverse or s.get("respawn", 0.) > 0. or s.get("mantle", 0.) > 0.)
	if s.get("respawn",0.)>0:
		history.clear()
		motion.current=""
	if reverse:
		if scarf:scarf.material_override.set_shader_parameter("pull",Vector3.ZERO)
		gesture=0.
		rewind_pose(s.rewind)
	else:
		if spirit!=null:
			motion.current=""
			history.clear()
		motion.move(pieces,s,dt,speed)
		var swivel=Basis(Vector3.UP,motion.turn)
		for i in 6:
			limbs[i].position=swivel*limbs[i].position
			limbs[i].basis=swivel*limbs[i].basis
		var shock=sin(phase*23)*min(1.,s.stun*10) if not pin else 0.
		var lean=Basis(Vector3.RIGHT,shock*.24+recoil*.35)
		var hip=(limbs[4].position+limbs[5].position)*.5
		for i in 4:
			limbs[i].position=hip+lean*(limbs[i].position-hip)
			limbs[i].basis=lean*limbs[i].basis
		if not pin:
			limbs[1].basis=Basis(Vector3.UP,-motion.turn*.65)*limbs[1].basis*Basis.from_euler(Vector3(s.pitch*.49+shock*.28,0,shock*.38))
			for i in 2:
				var arm=limbs[2+i]
				var kick=sin(strike*PI) if fist==i else 0.
				if shock!=0.:arm.basis=Basis(Vector3.RIGHT,shock*.65)*arm.basis
				if kick>0.:
					arm.basis=arm.basis.slerp(Basis(Vector3.RIGHT,1.52+s.pitch*.8),kick)
					elbows[i].basis=elbows[i].basis.slerp(Basis(Vector3.RIGHT,.09),kick)
			windup_pose(s)
		if pin or s.get("respawn",0.)>0 or punch_time>0.:gesture=0.
		if gesture>0.:pull_mask(dt)
		elif scarf:scarf.material_override.set_shader_parameter("pull",Vector3.ZERO)
		for i in ribbons.size():
			var intensity=clampf(speed*.119,0.,1.)
			ribbons[i].rotation=Vector3(-.38-.81*intensity+.1*sin(phase+i),.16*i,.21+sin(phase+i)*.15)
		if s.get("respawn",0.)<=0:remember(dt)
	show_punch_glow()
	strike=move_toward(strike,0.,dt*4.45)
	recoil=move_toward(recoil,0.,dt*5)
	status_ring.visible=max(s.anchor,s.reflect,s.shield,s.silence)>0 or pin
	status_ring.position.y=.12 if pin else .9+sin(phase)*.34
	status_ring.rotation.z=phase*.6 if s.reflect>0 else (.0 if pin else .13)
	status_ring.material_override.albedo_color=Color("f57e3d" if pin else ("ffb237" if s.anchor>0 else ("81edff" if s.reflect>0 else ("fe4390" if s.silence>0 else "fff5c5"))))
	time_image(reverse,dt)

func time_image(reverse,dt):
	if reverse and spirit==null:
		spirit=ShaderMaterial.new()
		spirit.shader=preload("res://art/rewind.gdshader")
		for mesh in pieces:mesh.material_overlay=spirit
	elif !reverse and spirit!=null:
		for mesh in pieces:mesh.material_overlay=null
		spirit=null
		ghost_delay=0.
	if !reverse:return
	ghost_delay-=dt
	if ghost_delay>0:return
	ghost_delay=.062
	# Un instantané de la pose complète, y compris les articulations des bras et des genoux.
	var echo=Node3D.new()
	get_parent().add_child(echo)
	echo.global_transform=global_transform
	var mist=spirit.duplicate()
	for original in pieces:
		var piece=MeshInstance3D.new()
		piece.mesh=original.mesh
		piece.material_override=mist
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		echo.add_child(piece)
		piece.global_transform=original.global_transform
	var t=echo.create_tween()
	t.tween_method(func(alpha):mist.set_shader_parameter("opacity",alpha),.46,0.,.31)
	t.tween_callback(echo.queue_free)

# Corps articulé local. Les contraintes ne participent pas aux dégâts réseau.
func collapse(parent,velocity):
	var corpse=Node3D.new()
	parent.add_child(corpse)
	var center
	for i in 6:
		var rb=RigidBody3D.new()
		rb.collision_layer=0
		rb.collision_mask=1
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=[Vector3(.39,.54,.27),Vector3(.26,.26,.26),Vector3(.17,.57,.17),Vector3(.17,.57,.17),Vector3(.2,.8,.2),Vector3(.2,.8,.2)][i]
		rb.add_child(shape)
		var m=MeshInstance3D.new()
		m.mesh=limbs[i].mesh
		m.material_override=limbs[i].material_override
		rb.add_child(m)
		for extra in limbs[i].get_children():
			if extra is MeshInstance3D:m.add_child(extra.duplicate())
		corpse.add_child(rb)
		rb.global_transform=limbs[i].global_transform.orthonormalized()
		m.position.y=0 if i<2 else (.29 if i<4 else .41)
		rb.position-=rb.basis.y*m.position.y
		rb.linear_velocity=velocity.limit_length(12)+Vector3.UP*2
		rb.angular_velocity=Vector3(randf_range(-6,6),2,3)
		if !i:center=rb
		else:
			var joint=PinJoint3D.new()
			corpse.add_child(joint)
			joint.global_position=limbs[i].global_position
			joint.node_a=joint.get_path_to(center)
			joint.node_b=joint.get_path_to(rb)
	corpse.get_tree().create_timer(2.4).timeout.connect(corpse.queue_free)

static func hand(parent,side,skin_id):
	var g=G.new()
	g.smooth_skin=true
	var ink=JACKETS[skin_id]
	var accent=ACCENTS[skin_id]
	# Manche, revers et surpiqûres, puis un poing bandé à phalanges séparées.
	g.taper(Vector3(side*.12,-.23,.37),Vector3(0,-.02,.04),.13,.098,ink,.92,9)
	g.taper(Vector3(side*.041,-.097,.17),Vector3(0,-.029,.064),.124,.106,accent,.95,9)
	g.taper(Vector3(side*.02,-.06,.116),Vector3(0,-.049,.101),.118,.117,DARK,.95,9)
	g.taper(Vector3(side*.018,-.054,.097),Vector3(0,-.016,.031),.103,.086,"444056",.98,9)
	g.taper(Vector3(0,-.012,.03),Vector3(0,.026,-.074),.095,.109,"312b41",.89,8)
	for j in 4:
		var x=(j-1.5)*.045
		var h=.089-absf(x)*.27
		g.cushion(Vector3(x,.012,-.079),Vector3(.042,.138,.093),Vector3(.011,.014,.017),DARK)
		g.taper(Vector3(x,h-.011,-.11),Vector3(x,h,-.017),.024,.021,TAPE if j!=2 else "b29c88",.92,6)
		g.cushion(Vector3(x,h-.006,-.02),Vector3(.043,.027,.049),Vector3(.008,.007,.01),"524659")
	g.taper(Vector3(-side*.076,.001,.031),Vector3(-side*.104,.027,-.085),.036,.042,"494057",1.,7)
	for j in 2:g.bar(Vector3(-.073,.064+j*.001,.019+j*.019),Vector3(.071,.064+j*.001,.017+j*.019),.016,TAPE)
	g.bar(Vector3(-.066,.071,-.017),Vector3(.056,.067,.017),.014,accent)
	var hand_mesh=g.finish(parent,false)
	hand_mesh.scale=Vector3.ONE*.87
	hand_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader=ShaderMaterial.new()
	shader.shader=preload("res://art/fists.gdshader")
	hand_mesh.material_override=shader
	return hand_mesh
