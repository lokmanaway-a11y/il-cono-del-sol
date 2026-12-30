extends Node3D
const G=preload("res://art/geometry.gd")
const Rig56=preload("res://art/rig56.gd")
const DYES=["","52b8ff","b1fb56","c07aff","fa973d","f6f7ff","ec42bc","13dac0"]
var dye=-1
var melee=preload("res://art/melee.gd").new()

static func accent(index:int,slot:int)->Color:
	return Color(DYES[slot] if slot>0 else ACCENTS[index])

func recolor(slot:int):
	if slot==dye or not scarf:return
	dye=slot
	scarf.set_shader_parameter("team_dye",Color(DYES[slot]) if slot else Color.TRANSPARENT)

const JACKETS=["f6dbac","233752","dc4b1f","432e46","d09358"]
const ACCENTS=["ff362b","4de5d3","ffe88d","f18ba8","bd2929"]
const HAIR=["191824","272038","ede0bf","723d52","d09358"]
const SKIN=["df9a76","a36049","d4986d","e1a47d","d29361"]
var rig
const DARK="191725"
const TAPE="fff0c8"
const NAVY="25243a"
var limbs=[]
var knees=[]
var elbows=[]
var phase=0.
var recoil=0.
var strike=0.
var scarf:ShaderMaterial
var gesture:=0.
var sideways:=false
const IK=preload("res://art/pose_ik.gd")
const Kunai=preload("res://art/kunai.gd")
var held_kunai:MeshInstance3D
const Dance=preload("res://art/danse.gd")
var dance:=Dance.new()
const TuskPose=preload("res://art/tusk_pose.gd")
var tusk_pose:=TuskPose.new()
const RasenganPose=preload("res://art/rasengan_pose.gd")
var rasengan_pose:=RasenganPose.new()

func tusk_active() -> bool:
	return tusk_pose.active()

func tusk_hands(mesh:MeshInstance3D,side:int,enabled:bool) -> bool:
	if side!=0:return false
	if tusk_pose.active():rasengan_pose.first_person(self,mesh,side,false)
	return tusk_pose.first_person(self,mesh,enabled)

static func prewarm_rasengan(parent:Node3D) -> Node3D:
	return RasenganPose.prewarm(parent,SKIN,JACKETS,ACCENTS)

func rasengan_hands(mesh:MeshInstance3D,side:int,enabled:bool) -> bool:
	return rasengan_pose.first_person(self,mesh,side,enabled)

func rasengan_active() -> bool:
	return rasengan_pose.active()

func rasengan_contact(hand:MeshInstance3D=null) -> Vector3:
	return rasengan_pose.contact(hand)

func tusk_muzzle(rounds:int) -> Vector3:
	return tusk_pose.muzzle(rounds)

func tusk_fps_muzzle(hand:MeshInstance3D,rounds:int) -> Vector3:
	return tusk_pose.view_muzzle(hand,rounds)

func set_dance(id:int,serial:int,elapsed:float):
	dance.set_state(id,serial,elapsed)
	if dance.current>=0:
		gesture=0.
		if held_kunai:held_kunai.visible=false

func show_kunai(enabled:bool):
	if dance.current>=0:enabled=false
	if not held_kunai:
		if not enabled or elbows.size()<2 or skin==4:return
		held_kunai=Kunai.model(elbows[1])
		held_kunai.position=Vector3(0,-.294,-.026)
		held_kunai.basis=Basis.from_euler(Vector3(-2.31,-.92,-.34))
		if rig:
			held_kunai.position=Vector3(-.031,-.276,-.004)
			held_kunai.basis=Basis.from_euler(Vector3(-1.95,-.58,-.19))
	held_kunai.visible=enabled

static func show_kunai_fps(hand_mesh:MeshInstance3D,enabled:bool):
	var blade=hand_mesh.get_node_or_null("Kunai")
	if not blade:
		if not enabled:return
		blade=Kunai.model(hand_mesh)
		blade.material_override=hand_mesh.material_override
		blade.position=Vector3(0,.01,-.065)
		blade.basis=Basis.from_euler(Vector3(-.69,.13,.61))
	blade.visible=enabled

const UltimatePose=preload("res://art/ultimate_pose.gd")
const CelestialPose=preload("res://art/celestial_pose.gd")
var ultimate_time:float=-1.
var ultimate_spell:int=-1

func start_ultimate(id:int):
	gesture=0.
	ultimate_time=0.
	ultimate_spell=id

func ultimate_hands(mesh,i):
	if ultimate_spell==CelestialPose.SPELL:
		CelestialPose.first_person(mesh,i,ultimate_time)
	else:
		UltimatePose.first_person(self,mesh,i)

func incant():
	gesture=.57
	sideways=not sideways

func pull_mask(dt:float):
	if (not scarf and not rig) or gesture<=0.:return
	gesture=maxf(0.,gesture-dt)
	var t=.57-gesture
	var grab=smoothstep(.0,.13,t)*(1.-smoothstep(.38,.57,t))
	var pull=smoothstep(.105,.255,t)*(1.-smoothstep(.335,.475,t))
	# Avec le kunai en main droite, on abaisse le masque de la main libre.
	var hand=0 if (held_kunai and held_kunai.visible) or (next_fist==1 and windup>.05) else 1
	var sign_x=hand*2.-1.
	var offset=(Vector3(sign_x*.158,-.088,-.076) if sideways else Vector3(sign_x*.018,-.133,-.064))*pull
	if scarf:scarf.set_shader_parameter("pull",offset)
	elif rig:offset=Vector3(sign_x*.016,.013,.012)
	var head=limbs[1]
	head.basis=head.basis*Basis(Vector3.RIGHT,-.11*grab)
	var target=head.transform*(Vector3(.046*sign_x,-.067,-.178)+offset)
	IK.reach(limbs[hand+2],elbows[hand],Vector3(0,-.293,-.02),target,Vector3(sign_x*.92,-.9,-.35),grab)

var fist=1
var skin:int
var body:Node3D
var status_ring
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

const ACCESSORIES="res://art/accessoires.res"

func _dummy():
	var bank=load(ACCESSORIES)
	for i in 12:
		var parent=self if i<6 else limbs[i-4] if i<10 else knees[i-10]
		var part=MeshInstance3D.new()
		part.mesh=bank.meshes[i]
		part.transform=bank.rest[i]
		parent.add_child(part)
		if i<6:limbs.append(part)
		elif i<8:elbows.append(part)
		elif i<10:knees.append(part)
		else:shoes.append(part)
	body=limbs[0]

func sculpt_dummy():
	var coat=JACKETS[skin]
	var color=ACCENTS[skin]
	var hair=HAIR[skin]
	var face=SKIN[skin]
	var g=_skin_mesh()

	var black="92593f"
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
	body=g.finish(self)
	body.position.y=1.192
	limbs.append(body)
	g=_skin_mesh()
	g.taper(Vector3(0,-.13,-.04),Vector3(0,-.032,0),.067,.121,face,1.08,9)
	g.taper(Vector3(0,-.032,0),Vector3(0,.097,0),.121,.109,face,1.09,9)
	g.taper(Vector3(0,.066,.007),Vector3(0,.151,.02),.142,.077,hair,1.09,10)
	g.box(Vector3(0,-.002,-.125),Vector3(.22,.063,.029),DARK)
	for side in [-1,1]:g.box(Vector3(side*.057,0,-.143),Vector3(.039,.032,.016),color)
	var head=g.finish(self)
	head.position=Vector3(0,1.641,-.027)
	limbs.append(head)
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

# Les clips du jeu commandent les douze cibles de l’animation. Leur
# hiérarchie sert aussi au poing, au kunai, à Retour et à la chute.
func _pivot(parent,at=Vector3.ZERO):
	var node=MeshInstance3D.new()
	node.position=at
	parent.add_child(node)
	return node

func _runner():
	for i in 6:limbs.append(_pivot(self))
	body=limbs[0]
	for i in 2:
		var side=2*i-1
		elbows.append(_pivot(limbs[i+2],Vector3(.014*side,-.266,0)))
		knees.append(_pivot(limbs[i+4],Vector3(.009*side,-.393,0)))
		shoes.append(_pivot(knees[i],Vector3(0,-.393,.012)))
	rig=Rig56.new()
	rig.setup(self,skin)
	# Les trois surfaces texturées de Rei et Mika restent indépendantes.
	# La surface commune corps + bandeau porte les teintes des sommets.
	scarf=ShaderMaterial.new()
	scarf.shader=preload("res://art/raiden/tenue.gdshader")
	var costume=rig.surface.mesh.get_surface_count()-1
	rig.surface.set_surface_override_material(costume,scarf)

func build(index:int):
	skin=index
	if skin==4:_dummy()
	else:_runner()
	rasengan_pose.build(self)
	pieces=limbs+elbows+knees+shoes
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
	if rig:rig.follow(pieces,0.,held_kunai!=null and held_kunai.visible)

const PunchCharge = preload("res://art/punch_charge.gd")
const PunchPose = preload("res://art/punch_pose.gd")
const PUNCH_DURATION = .24
var next_fist := 1
var punch_fist := 1
var punch_time := 0.
var punch_strength := 0.
var windup := 0.
var combat_idle := 0.
var combat_clock := 0.
var waiting_for_clear_charge := false
var punch_glow: Node3D

func release_punch(side: int, strength: float, rasengan:=false):
	punch_fist = side
	next_fist = 1 - side
	punch_strength = strength
	punch_time = PUNCH_DURATION
	waiting_for_clear_charge = true
	windup = 0.
	strike = 0.
	rasengan_pose.release(rasengan,side)

func punch_extension() -> float:
	var progress := 1. - punch_time / PUNCH_DURATION
	return PunchPose.extension(progress)

func punch_windup() -> float:
	if punch_time <= 0.:
		return smoothstep(0., .75, pow(windup, .76))
	return (1. - smoothstep(0., .34, 1. - punch_time / PUNCH_DURATION)) * lerpf(.14, 1., punch_strength)

func punch_charge_light() -> float:
	if rasengan_active():return 0.
	if punch_time <= 0.:
		return windup
	return punch_strength * (1. - smoothstep(.18, .27, 1. - punch_time / PUNCH_DURATION))

func punch_burst() -> float:
	if rasengan_active():return 0.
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

func pose(s,dt,other_hand_pose:=false):
	var speed=Vector2(s.vel.x,s.vel.z).length()
	var pin=s.get("pin",0.)>0
	var reverse=s.get("rewind",0.)>0
	var celestial=ultimate_spell==CelestialPose.SPELL
	if ultimate_time>=0.:
		ultimate_time+=dt
		var duration=CelestialPose.DURATION if celestial else (1.1 if ultimate_spell==15 else 1.46)
		if ultimate_spell==UltimatePose.ASTRE:duration=UltimatePose.ASTRE_END
		if pin or reverse or s.get("respawn",0.)>0. or ultimate_time>duration:
			ultimate_time=-1.
	phase+=dt*(2.3+minf(13.5,speed*1.6))
	update_windup(s, dt, pin or reverse or s.get("respawn", 0.) > 0. or s.get("mantle", 0.) > 0.)
	var hand_blocked:bool=other_hand_pose or pin or reverse or s.stun>0. or s.get("respawn",0.)>0. \
		or s.get("mantle",0.)>0. or s.get("barrage_locked",false) or s.get("astre_locked",false) \
		or ultimate_time>=0. or dance.active()
	rasengan_pose.advance(self,s,dt,hand_blocked)
	var tusk_blocked:bool=hand_blocked or rasengan_active() or punch_time>0. or s.charge>.04
	tusk_pose.advance(s,dt,tusk_blocked)
	var idle_allowed:bool=rig!=null and s.get("hp",0.)>0. and s.get("grounded",true) and not s.crouch \
		and not pin and not reverse and s.stun<=0. and s.get("respawn",0.)<=0. and s.get("mantle",0.)<=0. \
		and not s.get("dashing",false) and not s.get("sliding",false) and s.get("wall_mode",0)==0 \
		and not other_hand_pose and not s.get("barrage_locked",false) and not s.get("astre_locked",false) \
		and ultimate_time<0. and gesture<=0. and not dance.active() and melee.reaction=="" \
		and not rasengan_active() and not tusk_pose.active() and s.get("tusk",0)<=0 \
		and (held_kunai==null or not held_kunai.visible)
	var idle_target:=1.-smoothstep(.06,.72,speed)
	combat_idle=move_toward(combat_idle,idle_target,dt*5.6) if idle_allowed else 0.
	combat_idle=minf(combat_idle,1.-smoothstep(.72,1.20,speed))
	combat_clock+=dt
	if s.get("respawn",0.)>0 or pin or reverse:melee.reaction=""
	if s.get("respawn",0.)>0:
		history.clear()
		motion.current=""
	if reverse:
		if scarf:scarf.set_shader_parameter("pull",Vector3.ZERO)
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
			limbs[1].basis=Basis(Vector3.UP,motion.gaze)*limbs[1].basis*Basis.from_euler(Vector3(s.pitch*.49+shock*.28,0,shock*.38))
			for i in 2:
				var arm=limbs[2+i]
				var kick=sin(strike*PI) if fist==i else 0.
				if shock!=0.:arm.basis=Basis(Vector3.RIGHT,shock*.65)*arm.basis
				if kick>0.:
					arm.basis=arm.basis.slerp(Basis(Vector3.RIGHT,1.52+s.pitch*.8),kick)
					elbows[i].basis=elbows[i].basis.slerp(Basis(Vector3.RIGHT,.09),kick)
			PunchPose.apply(self,s)
			melee.animate(self,dt)
		if pin or s.get("respawn",0.)>0 or punch_time>0.:gesture=0.
		if not pin:
			var relative=limbs[0].basis.inverse()*limbs[1].basis
			var q:Quaternion=relative.get_rotation_quaternion()
			var arc=Quaternion.IDENTITY.angle_to(q)
			if arc>1.38:
				limbs[1].basis=limbs[0].basis*Basis(Quaternion.IDENTITY.slerp(q,1.38/arc))
		if gesture>0.:pull_mask(dt)
		elif scarf:scarf.set_shader_parameter("pull",Vector3.ZERO)
		if ultimate_time>=0.:
			if celestial:CelestialPose.body(self,ultimate_time)
			else:UltimatePose.body(self,ultimate_time)
		if dance.active():dance.apply(pieces,dt,speed)
		tusk_pose.body(self,s.pitch)
		rasengan_pose.body(self,s.pitch)
		if s.get("respawn",0.)<=0:remember(dt)
	if rig:
		var grip=maxf(combat_idle*.16,maxf(smoothstep(.03,.25,windup),smoothstep(.0,.11,punch_time)))
		rig.follow(pieces,grip,held_kunai!=null and held_kunai.visible)
		if ultimate_time>=0.:
			if celestial:CelestialPose.fingers(rig,ultimate_time)
			else:UltimatePose.fingers(self,ultimate_time)
		if dance.active():dance.hands(rig)
		if scarf and gesture>0.:
			scarf.set_shader_parameter("skull",rig.skeleton.get_bone_global_pose(5))
	if rasengan_active():
		tusk_pose.world_hand(self,s.pitch)
		rasengan_pose.world_hand(self,s.pitch)
	else:
		rasengan_pose.world_hand(self,s.pitch)
		tusk_pose.world_hand(self,s.pitch)
	show_punch_glow()
	strike=move_toward(strike,0.,dt*4.45)
	recoil=move_toward(recoil,0.,dt*5)
	status_ring.visible=max(s.anchor,s.reflect,s.shield,s.silence)>0 or pin
	if pin and s.get("pin_normal",Vector3.ZERO)!=Vector3.ZERO:
		status_ring.position=Vector3(0.,1.02,.29)
		status_ring.rotation=Vector3(PI*.5,0.,0.)
	else:
		status_ring.position=Vector3(0.,.12 if pin else .9+sin(phase)*.34,0.)
		status_ring.rotation=Vector3(0.,0.,phase*.6 if s.reflect>0 else (.0 if pin else .13))
	status_ring.material_override.albedo_color=Color("f57e3d" if pin else ("ffb237" if s.anchor>0 else ("81edff" if s.reflect>0 else ("fe4390" if s.silence>0 else "fff5c5"))))
	time_image(reverse,dt)

func time_image(reverse,dt):
	if reverse and spirit==null:
		spirit=ShaderMaterial.new()
		spirit.shader=preload("res://art/rewind.gdshader")
		if rig:rig.surface.material_overlay=spirit
		else:
			for mesh in pieces:mesh.material_overlay=spirit
	elif !reverse and spirit!=null:
		if rig:rig.surface.material_overlay=null
		else:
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
	if rig:rig.snapshot(echo,mist)
	else:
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
	var falls=[]
	for i in 6:
		var rb=RigidBody3D.new()
		rb.collision_layer=0
		rb.collision_mask=1
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=[Vector3(.39,.54,.27),Vector3(.26,.26,.26),Vector3(.17,.57,.17),Vector3(.17,.57,.17),Vector3(.2,.8,.2),Vector3(.2,.8,.2)][i]
		rb.add_child(shape)
		var m=MeshInstance3D.new()
		if rig:falls.append(m)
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
	if rig:
		for i in [2,3,4,5,8,9]:falls.append(falls[i].get_child(0))
		rig.ragdoll(corpse,falls)
	corpse.get_tree().create_timer(2.4).timeout.connect(corpse.queue_free)

static func hand(parent,side,skin_id):
	var hand_mesh=MeshInstance3D.new()
	var bank=load(ACCESSORIES)
	hand_mesh.mesh=bank.meshes[12+skin_id*2+int(side>0)]
	parent.add_child(hand_mesh)
	hand_mesh.scale=Vector3.ONE*.87
	hand_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader=ShaderMaterial.new()
	shader.shader=preload("res://art/fists.gdshader")
	hand_mesh.material_override=shader
	RasenganPose.prepare_view(hand_mesh,skin_id,int(side>0),Color(SKIN[skin_id]),Color(JACKETS[skin_id]),Color(ACCENTS[skin_id]))
	return hand_mesh

static func sculpt_hand(parent,side,skin_id):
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
	return g.finish(parent,false)
