extends Node3D
const G=preload("res://art/geometry.gd")
const JACKETS=["232338","ece3ce","335764","46263f","d09358"]
const ACCENTS=["ff362b","2940a2","f6ac36","e780cd","bd2929"]
const HAIR=["191824","272038","edc9a0","723d52","d09358"]
const SKIN=["dc9468","985643","d4986d","e1a47d","d29361"]
const DARK="191725"
const TAPE="fff0c8"
var limbs=[]
var phase=0.
var recoil=0.
var strike=0.
var blink=0.
var mark
var skin:int
var body:Node3D
var status_ring

func build(index:int):
	skin=index
	var coat=JACKETS[skin]
	var color=ACCENTS[skin]
	var hair=HAIR[skin]
	var face=SKIN[skin]
	var g=G.new()
	g.taper(Vector3(0,-.25,0),Vector3(0,.27,0),.202,.294,coat,.67,8)
	g.taper(Vector3(0,.28,0),Vector3(0,.43,0),.115,.101,face)
	g.taper(Vector3(0,.18,0),Vector3(0,.34,0),.18,.225,color,.85,8)
	g.box(Vector3(0,0,-.169),Vector3(.026,.48,.025),DARK)
	g.box(Vector3(.13,.129,-.17),Vector3(.098,.05,.024),color)
	g.box(Vector3(0,-.21,0),Vector3(.417,.072,.297),DARK)
	g.box(Vector3(.10,-.21,-.16),Vector3(.105,.056,.03),TAPE)
	for j in 17:
		var a=TAU*j/19
		g.bar(Vector3(.103*cos(a),.04+.103*sin(a),.178),Vector3(.103*cos(a+.33),.04+.103*sin(a+.33),.178),.019,TAPE)
	g.bar(Vector3(-.125,-.09,.185),Vector3(.129,.17,.185),.026,TAPE)
	body=g.finish(self)
	body.position.y=1.135
	limbs.append(body)
	g=G.new()
	g.taper(Vector3(0,-.145,-.028),Vector3(0,.066,0),.104,.165,face,.98,8)
	g.taper(Vector3(0,.06,0),Vector3(0,.18,0),.17,.117,hair,.99,8)
	if skin!=4:
		g.box(Vector3(0,.02,.094),Vector3(.239,.204,.128),hair)
		for j in 13:
			var a=TAU*j/13
			var v=Vector3(.107*cos(a),.11,.107*sin(a))
			var tip=v+Vector3(.117*cos(a)-.058,.061+.052*(j%3),.084*sin(a)+.045)
			if skin==1:tip=v+Vector3(.043*cos(a),.075,.046*sin(a))
			if skin==3:tip=v+Vector3(.07*cos(a),-.25,.07*sin(a)+.131)
			g.taper(v-Vector3.UP*.059,tip,.086,.004,hair,1,5)
		for side in [-1,1]:
			g.box(Vector3(.061*side,-.004,-.142),Vector3(.075,.025,.02),TAPE)
			g.box(Vector3(.05*side,-.004,-.157),Vector3(.024,.03,.016),DARK)
			g.bar(Vector3(.02*side,.009,-.156),Vector3(.105*side,.046,-.139),.022,hair)
			g.box(Vector3(.152*side,-.052,0),Vector3(.03,.065,.044),TAPE)
		g.taper(Vector3(0,-.15,-.02),Vector3(0,-.042,-.018),.114,.149,DARK,1,8)
		if skin==1:g.box(Vector3(0,.081,-.13),Vector3(.35,.03,.23),color)
		if skin==2:g.taper(Vector3(0,.1,.07),Vector3(0,.34,.15),.085,.024,hair)
	else:
		g.box(Vector3(0,.005,-.151),Vector3(.24,.062,.025),DARK)
		for i in [-1,1]:g.box(Vector3(i*.063,.005,-.17),Vector3(.045,.036,.014),color)
	var head=g.finish(self)
	head.position.y=1.60
	limbs.append(head)
	for side in [-1,1]:
		g=G.new()
		g.taper(Vector3(.055*side,-.31,0),Vector3(0,.025,0),.098,.124,coat)
		g.taper(Vector3(.055*side,-.36,0),Vector3(.055*side,-.21,0),.094,.109,color)
		g.taper(Vector3(.031*side,-.54,-.076),Vector3(.055*side,-.335,0),.067,.096,coat)
		g.box(Vector3(.03*side,-.56,-.1),Vector3(.143,.17,.158),DARK)
		g.box(Vector3(.034*side,-.515,-.1),Vector3(.151,.05,.16),TAPE)
		var arm=g.finish(self)
		arm.position=Vector3(.249*side,1.34,0)
		limbs.append(arm)
	for side in [-1,1]:
		g=G.new()
		g.taper(Vector3(.032*side,-.48,.01),Vector3(0,.02,0),.101,.137,DARK)
		g.taper(Vector3(.048*side,-.779,0),Vector3(.032*side,-.395,.01),.078,.102,"353247")
		g.box(Vector3(.096*side,-.33,0),Vector3(.116,.17,.186),coat)
		g.box(Vector3(.048*side,-.797,-.053),Vector3(.196,.156,.323),DARK)
		g.box(Vector3(.048*side,-.858,-.053),Vector3(.201,.043,.327),TAPE)
		g.box(Vector3(.048*side,-.736,0),Vector3(.185,.052,.177),color)
		var leg=g.finish(self)
		leg.position=Vector3(.119*side,.89,0)
		limbs.append(leg)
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

func pose(s,dt):
	var speed=minf(1,Vector2(s.vel.x,s.vel.z).length()*.16)
	phase+=dt*(5+speed*8)
	var walking=sin(floor(phase*5)/5)*speed
	var shock=sin(phase*23)*min(1.,s.stun*10)
	scale.y=move_toward(scale.y,.62 if s.crouch else 1.,dt*6)
	body.rotation.x=-speed*.12+shock*.24+recoil*.35
	limbs[1].rotation.x=s.pitch*.55+shock*.45
	limbs[1].rotation.z=shock*.37
	for i in 2:
		var side=1-i*2
		limbs[4+i].rotation.x=side*walking*.67-.15*clampf(s.vel.y*.15,-1,1)
		limbs[2+i].rotation.x=.31-side*walking*.59+shock*.69+(strike*1.36-s.charge*.82 if i else .24)
		limbs[2+i].rotation.z=-side*(.14+abs(shock)*.63)
	strike=move_toward(strike,0.,dt*4.4)
	recoil=move_toward(recoil,0.,dt*5)
	status_ring.visible=max(s.anchor,s.reflect,s.shield,s.silence)>0
	status_ring.position.y=.9+sin(phase)*.34
	status_ring.rotation.z=phase*.6 if s.reflect>0 else .13
	status_ring.material_override.albedo_color=Color("ffb237" if s.anchor>0 else ("81edff" if s.reflect>0 else ("fe4390" if s.silence>0 else "fff5c5")))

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
		g.box(Vector3(x,.012,-.079),Vector3(.042,.138,.093),DARK)
		g.taper(Vector3(x,h-.011,-.11),Vector3(x,h,-.017),.024,.021,TAPE if j!=2 else "b29c88",.92,6)
		g.box(Vector3(x,h-.006,-.02),Vector3(.043,.027,.049),"524659")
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
