extends Node3D
# Le gardien est construit dans le repère du lanceur, regard vers -Z.
const Geometry=preload("res://art/geometry.gd")
const GOLD="f2ac33"
const LIGHT="fff5aa"
const SHADE="9d4718"
const BRONZE="cb731e"
var palms=[]
var arms=[]
var forearms=[]
var target:Vector3
var elapsed:=0.
var delay:=.32
var statue:MeshInstance3D
var struck=false
var gold_material:ShaderMaterial
const BANK=preload("res://art/reserve.res")

func summon(eye:Vector3, point:Vector3, duration:float):
	var dir=(point-eye).slide(Vector3.UP).normalized()
	if dir.is_zero_approx():dir=Vector3.FORWARD
	position=eye-dir*5.4-Vector3.UP*1.52
	look_at(position+dir)
	target=to_local(point)
	delay=duration
	statue=_part(0)
	for i in 2:
		palms.append(_part(1+i*3))
		arms.append(_part(2+i*3))
		forearms.append(_part(3+i*3))
	_process(0.)

func _part(index:int):
	var part=MeshInstance3D.new()
	part.mesh=BANK.meshes[index]
	add_child(part)
	_gild(part)
	return part

# L'outil bake_fx.gd utilise exactement la géométrie d'origine.
func sculpt():
	var g=Geometry.new()
	# Lotus, drapé, collier de perles et visage sculpté.
	for i in 3:
		g.taper(Vector3.UP*i*.27,Vector3.UP*(i+1)*.27,3.8-.38*i,3.5-.38*i,GOLD if i!=1 else SHADE,.67,24)
	for i in 20:
		var ray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/20.)
		g.taper(ray*2.35+Vector3.UP*.37,ray*3.1+Vector3.UP*1.47,.56,.035,BRONZE if i%2 else LIGHT,.6)
	g.taper(Vector3.UP*.77,Vector3.UP*1.96,2.77,1.14,BRONZE,.7,18)
	g.taper(Vector3.UP*1.74,Vector3.UP*4.74,1.21,2.15,GOLD,.62,16)
	g.taper(Vector3.UP*4.74,Vector3.UP*5.33,2.15,.66,GOLD,.62,16)
	for j in 9:
		g.bar(Vector3(-1.5+j*.16,4.76+j*.054,-.95),Vector3(1.05,2.37+j*.14,-.67),.16,BRONZE if j%2 else LIGHT)
	for j in 5:
		var y=2.28+j*.36
		for i in 12:
			var a=PI*i/12.
			var b=PI*(i+1)/12.
			var r=1.46+j*.119
			g.bar(Vector3(r*cos(a),y-.33*sin(a),-.65*r*sin(a)),Vector3(r*cos(b),y-.33*sin(b),-.65*r*sin(b)),.052,LIGHT if j%2==0 else SHADE)
	for j in 17:
		var x=(j-8)*.16
		g.cushion(Vector3(x,4.01+x*x*.51,-1.23+x*x*.16),Vector3.ONE*.2,Vector3.ONE*.1,LIGHT)
	g.taper(Vector3.UP*5.,Vector3.UP*5.77,.68,.57,BRONZE)
	g.cushion(Vector3.UP*6.35,Vector3(2.21,2.35,1.94),Vector3(.89,.99,.85),GOLD)
	g.taper(Vector3.UP*6.89,Vector3.UP*7.68,1.16,.75,BRONZE,1.,16)
	g.taper(Vector3.UP*7.45,Vector3.UP*8.15,.54,.12,LIGHT)
	for row in 3:
		for col in 18:
			var at=Vector3.RIGHT.rotated(Vector3.UP,TAU*(col+row*.5)/18.)*(1.09-row*.117)+Vector3.UP*(7.+row*.237)
			g.taper(at-Vector3.UP*.14,at+Vector3.UP*.19,.206,.125,SHADE if row%2==0 else BRONZE,1.,7)
	g.cushion(Vector3(0,6.58,-.99),Vector3(.18,.24,.14),Vector3.ONE*.08,LIGHT)
	g.taper(Vector3(0,6.06,-.99),Vector3(0,6.47,-.92),.15,.038,BRONZE)
	for side in [-1,1]:
		g.bar(Vector3(side*.16,6.36,-.995),Vector3(side*.68,6.49,-.93),.085,SHADE)
		g.bar(Vector3(side*.18,6.28,-1.),Vector3(side*.59,6.34,-.956),.048,LIGHT)
		g.bar(Vector3(0,5.87,-.93),Vector3(side*.29,5.91,-.9),.055,SHADE)
		g.taper(Vector3(side*1.04,5.37,0),Vector3(side*1.18,6.55,0),.13,.23,GOLD)
	var center=Vector3(0,4.8,1.55)
	for i in 64:
		var ray=Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/64)
		var next=ray.rotated(Vector3.BACK,TAU/64)
		for r in [3.7,3.93,5.14]:
			g.bar(center+ray*r,center+next*r,.058,LIGHT)
		g.taper(center+ray*4.,center+ray*(5.43 if i%2 else 6.14),.12,.01,GOLD,1.,5)
	for i in 14:
		var ray=Vector3.RIGHT.rotated(Vector3.BACK,-.48+i*.316)
		var wrist=center+ray*4.43-Vector3.BACK*.51
		g.taper(center+ray*1.4,wrist,.32,.16,BRONZE)
		g.taper(wrist,wrist+ray*.52,.17,.27,GOLD)
		for k in 5:
			var start=wrist+ray*.48+ray.cross(Vector3.BACK)*(k-2)*.099
			g.taper(start,start+ray.rotated(Vector3.BACK,(k-2)*.099)*(.58-.073*abs(k-2)),.07,.043,LIGHT)
	statue=g.finish(self)
	_gild(statue)
	for side in [-1,1]:
		g=Geometry.new()
		g.cushion(Vector3.ZERO,Vector3(.64,2.19,1.89),Vector3(.31,.43,.48),GOLD)
		# L’axe Y du maillage suit les doigts, Z le bord du pouce.
		for j in 4:
			var joint=Vector3(0,.82,(j-1.5)*.443)
			var tip=joint+Vector3(-side*.087,2.24-abs(j-1.92)*.285,.036*(j-1))
			for part in 3:
				var a=joint.lerp(tip,[0.,.44,.74][part])
				var b=joint.lerp(tip,[.44,.74,1.][part])
				var radius=.24-part*.013
				g.cushion((a+b)*.5,Vector3(radius*2.18,b.y-a.y+.012,radius*1.93),Vector3(radius,.124,radius),GOLD)
				if part<2:g.taper(b-Vector3.UP*.042,b+Vector3.UP*.042,radius*.949,radius*.949,BRONZE,1.,10)
			g.cushion(tip-Vector3.UP*.18+Vector3.RIGHT*side*.229,Vector3(.028,.29,.26),Vector3(.013,.1,.11),LIGHT)
		g.taper(Vector3(0,-.54,.59),Vector3(-side*.14,.16,1.22),.39,.29,GOLD)
		g.cushion(Vector3(-side*.14,.53,1.27),Vector3(.56,1.15,.52),Vector3(.23,.24,.22),GOLD)
		for j in 3:
			g.bar(Vector3(side*.321,.67,(j-1)*.39),Vector3(side*.326,-.44,(j-1)*.12),.034,LIGHT)
		for y in [-.9,-1.13]:
			g.taper(Vector3(0,y,0),Vector3(0,y-.16,0),.54,.59,LIGHT,1.62,14)
		var hand=g.finish(self)
		_gild(hand)
		palms.append(hand)
		g=Geometry.new()
		g.taper(Vector3.ZERO,Vector3.UP,.76,.44,GOLD,1.,12)
		var arm=g.finish(self)
		_gild(arm)
		arms.append(arm)
		g=Geometry.new()
		g.taper(Vector3.ZERO,Vector3.UP,.62,.42,GOLD,1.,12)
		for y in [.21,.27,.87,.94]:
			g.taper(Vector3.UP*y,Vector3.UP*(y+.032),.66-.18*y,.66-.18*y,LIGHT if y>.22 else BRONZE,1.,12)
		var lower=g.finish(self)
		_gild(lower)
		forearms.append(lower)


func _gild(mesh):
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not gold_material:
		gold_material=ShaderMaterial.new()
		gold_material.shader=preload("res://art/gold.gdshader")
	mesh.material_override=gold_material

func _process(dt):
	elapsed+=dt
	var t=clampf(elapsed/delay,0.,1.)
	var fade=1.-smoothstep(delay+.26,delay+.78,elapsed)
	# Même repère pour les sept maillages. Le fondu de laque ne change
	# ni la longueur des segments, ni leurs points d’attache après le choc.
	scale=Vector3.ONE*(.36+.64*smoothstep(0.,.42,t))
	gold_material.set_shader_parameter("coverage",fade)
	for i in 2:
		var side=i*2-1
		var origin=Vector3(side*1.84,4.39,0.)
		var rebound=.26*sin(PI*clampf((elapsed-delay)/.18,0.,1.))
		var gap=4.4*sin(PI*pow(t,1.6))+.317+rebound
		var dest=origin.lerp(target,smoothstep(0.,.91,t))+Vector3(side*gap,.14*t,.43*t)
		var hand=palms[i]
		hand.position=dest
		hand.rotation=Vector3(-PI*.5,side*.37*(1.-t),0.)
		var wrist=dest-hand.basis.y*.93
		var elbow=origin.lerp(wrist,.49)+Vector3(side*2.65,-1.23,.1)
		var axis=elbow-origin
		var arm=arms[i]
		arm.position=origin
		arm.basis=Basis(Quaternion(Vector3.UP,axis.normalized()))*Basis.from_scale(Vector3(1.,axis.length(),1.))
		axis=wrist-elbow
		forearms[i].position=elbow
		forearms[i].basis=Basis(Quaternion(Vector3.UP,axis.normalized()))*Basis.from_scale(Vector3(1.,axis.length(),1.))
	if not struck and t>=1.:
		struck=true
		var fx=get_parent()
		var point=to_global(target)
		fx.ring(point,4.6,Color("fffde3"),global_basis.x,.33)
		fx.ring(point,4.4,Color("ffcc55"),global_basis.z,.34)
		fx.ring(point,5.9,Color("fff4b6"),Vector3.UP,.41)
		fx.ring(point,4.8,Color("fffde2"),Vector3.UP,.43,0,.068)
		var floor_hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point,point-Vector3.UP*2.8,1))
		if not floor_hit.is_empty():
			fx.ring(floor_hit.position+Vector3.UP*.07,5.8,Color("fff9dc"),Vector3.UP,.38)
			for k in 14:
				var ray=Vector3.RIGHT.rotated(Vector3.UP,TAU*k/14)
				var dust=MeshInstance3D.new()
				dust.mesh=BANK.meshes[7]
				fx.add_child(dust)
				dust.position=floor_hit.position+ray*.68
				dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var tw=dust.create_tween().set_parallel()
				tw.tween_property(dust,"position",dust.position+ray*(3.+k%3*.45)+Vector3.UP*.27,.39).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(dust,"scale",Vector3.ONE*.01,.36).set_delay(.04)
				tw.chain().tween_callback(dust.queue_free)
		var wave=MeshInstance3D.new()
		wave.mesh=QuadMesh.new()
		wave.mesh.size=Vector2.ONE*11.0
		wave.material_override=ShaderMaterial.new()
		wave.material_override.shader=preload("res://art/clap.gdshader")
		wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(wave)
		wave.global_position=point
		var tween=wave.create_tween()
		tween.tween_method(func(tick):wave.material_override.set_shader_parameter("age",tick),0.,1.,.51)
		tween.tween_callback(wave.queue_free)
		var arena=fx.get_parent()
		if arena.get("camera") and arena.camera.position.distance_to(point)<24.:arena.kick=maxf(arena.kick,.78)
		fx.burst(to_global(target),Color(GOLD),62,4.7)
		# Le claquement part au contact. La source 3D survit à la disparition des mains.
		if arena.has_method("palm_contact"):arena.palm_contact(point)
		else:fx.emit_at(point,preload("res://art/audio/paume_contact.ogg"),-1.6,1.,0.,16.,3)
	if fade<=0.:queue_free()
