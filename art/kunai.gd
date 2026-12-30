extends RefCounted

# Le même maillage sert aux vues FPS et TPS, au projectile et à la balise.
# Le centre de la poignée est l'origine et la pointe est orientée selon +Y.
const G=preload("res://art/geometry.gd")
const GOLD=Color("ffb338")
const LIGHT=Color("fff3a7")
const INK=Color("202039")
const TIP=.355
static var steel:ArrayMesh
static var seal:ArrayMesh

static func _build_mesh(g)->ArrayMesh:
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	g.st.set_material(mat)
	g.st.index()
	return g.st.commit()

static func _radial(angle:float)->Vector3:
	return Vector3(cos(angle),0,sin(angle))

static func _blade()->ArrayMesh:
	var g=G.new()
	var tip=Vector3.UP*TIP
	var base=Vector3.UP*.096
	for side in [-1,1]:
		var edge=Vector3(.073*side,.167,0)
		var bevel=Vector3(.056*side,.168,0)
		for face in [-1,1]:
			var ridge=Vector3(0,.177,.029*face)
			var inside=bevel+Vector3.BACK*(.009*face)
			g.triangle(tip,edge,inside,LIGHT if side==face else Color("effbff"))
			g.triangle(base,edge,inside,"91abbf")
			g.triangle(ridge,inside,tip,Color("52668d") if side==face else INK)
			g.triangle(ridge,inside,base,"30324c" if side==face else "7586a3")
			# Filet central, éclat et écusson doré en relief sur les deux faces.
			var crest=Vector3(.012*side,.177,.025*face)
			g.triangle(ridge,crest,tip,GOLD if side>0 else LIGHT)
			g.triangle(ridge,crest,base,"d16b29")
			var wing=Vector3(.039*side,.173,.018*face)
			var boss=Vector3(0,.177,.036*face)
			g.triangle(wing,boss,Vector3(0,.216,.025*face),GOLD)
			g.triangle(wing,boss,Vector3(0,.143,.019*face),"b65331")
	# Soie laquée, garnitures et anneau ouvert à l'arrière.
	g.taper(Vector3.DOWN*.108,Vector3.UP*.104,.018,.021,INK,1.,10)
	for i in 8:
		var y=-.086+.021*i
		g.taper(Vector3.UP*y,Vector3.UP*(y+.017),.020,.021,"c92a32",1.,10)
	for side in [-1,1]:
		g.taper(Vector3.UP*(.083*side),Vector3.UP*(.106*side),.027,.023,GOLD,1.,10)
		g.taper(Vector3.UP*(.087*side),Vector3.UP*(.092*side),.029,.029,LIGHT,1.,10)
	for i in 16:
		var start=Vector3.DOWN*.146+Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/16.)*.044
		var end=Vector3.DOWN*.146+Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/16.)*.044
		g.bar(start,end,.016,LIGHT if i%8<3 else GOLD,.014)
	return _build_mesh(g)

static func model(parent:Node3D)->MeshInstance3D:
	if steel==null:steel=_blade()
	var blade=MeshInstance3D.new()
	blade.name="Kunai"
	blade.mesh=steel
	blade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(blade)
	return blade

# Ce sceau tourne autour de la lame fichée dans le décor. Il reste visible
# de loin mais les murs l'occultent, comme le reste de la scène.
static func _seal()->ArrayMesh:
	var g=G.new()
	for i in 48:
		var start=_radial(TAU*i/48.)
		var end=_radial(TAU*(i+1)/48.)
		if i%12 in [0,11]:continue
		g.bar(start*.33,end*.33,.018,GOLD)
		if i%12 in [3,4,5,6,7,8]:
			g.bar(start*.28,end*.28,.009,LIGHT)
	for i in 4:
		var axis=_radial(TAU*i/4.)
		var wing=axis.cross(Vector3.UP)*.061
		var center=axis*.33
		for side in [-1,1]:
			g.triangle(center+wing*side,axis*.223,axis*.467,GOLD if side==1 else LIGHT)
	return _build_mesh(g)

static func _aligned(direction:Vector3)->Basis:
	if direction.is_zero_approx():direction=Vector3.FORWARD
	return Basis(Quaternion(Vector3.UP,direction.normalized()))

static func launch(fx,e,key:Vector2i):
	fx.stop_shot(key)
	var flight=Node3D.new()
	fx.add_child(flight)
	fx.shots[key]=flight
	var dir:Vector3=(e.b-e.a).normalized()
	flight.position=fx.hand_origin(e.a,e.b)
	flight.basis=_aligned(dir)
	model(flight).position=Vector3.DOWN*TIP
	var g=G.new()
	for i in 4:
		var fin=_radial(TAU*i/4.)
		g.triangle(fin*.076-Vector3.UP*.19,fin*.157-Vector3.UP*.38,
			fin*.103-Vector3.UP*(1.12+.41*(i%2)),GOLD if i%2 else LIGHT)
	g.taper(Vector3.DOWN*.52,Vector3.DOWN*1.93,.041,.002,LIGHT,1.,5)
	g.finish(flight,false)
	var travel=maxf(.01,e.a.distance_to(e.b)/maxf(1.,e.value))
	var tween=flight.create_tween()
	var offset=flight.position-e.a
	var orientation=flight.basis
	# Rattraper le rayon de visée dès les premiers mètres, avant l'impact.
	tween.tween_method(func(t):
		flight.position=e.a.lerp(e.b,t/travel)+offset*(1.-smoothstep(0.,minf(.077,travel),t))
		flight.basis=orientation*Basis(Vector3.UP,t*17.),0.,travel,travel)
	tween.tween_callback(func():
		if fx.shots.get(key)==flight:fx.stop_shot(key))
	fx.cue(e.a,"knife_slice",-3.,1.24)
	fx.cue(e.a,"draw_knife_2",-8.,1.44)

static func plant(fx,e)->Node3D:
	var root=Node3D.new()
	fx.add_child(root)
	root.position=e.b
	root.basis=_aligned(e.a)
	model(root).position=Vector3.DOWN*(TIP-.036)
	if seal==null:seal=_seal()
	var sigil=MeshInstance3D.new()
	sigil.mesh=seal
	sigil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sigil.position=Vector3.DOWN*.14
	root.add_child(sigil)
	var tw=sigil.create_tween().set_loops()
	tw.tween_property(sigil,"rotation:y",TAU,4.).from(0.)
	fx.ring(e.b,.62,LIGHT,e.a,.17)
	fx.burst(e.b,GOLD,12,.57)
	fx.cue(e.b,"metal_latch",-4.,1.27)
	return root

static func warp(fx,origin:Vector3,destination:Vector3):
	# Les deux prises sont déclenchées par le même échange confirmé. La seconde
	# garde une amorce un peu plus longue, sans retard de simulation.
	fx.emit_at(origin,preload("res://art/audio/hiraishin_depart.ogg"),-5.,1.,0.)
	fx.emit_at(destination,preload("res://art/audio/hiraishin_arrivee.ogg"),-4.,1.,0.)
	for point in [origin,destination]:
		fx.burst(point,GOLD,21,1.,point==origin)
		for i in 3:
			var axis=Vector3.UP.rotated(Vector3.FORWARD,.34*(i-1))
			fx.ring(point+axis*(i-1)*.52,.98-.09*i,LIGHT if i==1 else GOLD,axis,
				.22,1 if point==origin else 0,.037*i)

# Débris cosmétiques purement locaux, hors des couches personnages et objets.
# Le signal d'entrée de contact provoque un son par rebond, pas par frame.
class LooseBlade extends RigidBody3D:
	var strikes=0
	var last_frame=-1000
	func clink(_body):
		var frame=Engine.get_physics_frames()
		if frame-last_frame<5 or strikes>=4:return
		last_frame=frame
		get_parent().cue(position,"metal_click",-4.-strikes*3.,1.17+.08*strikes)
		strikes+=1

static func drop(fx,point:Vector3,rotation:Basis):
	var body=LooseBlade.new()
	body.collision_layer=0
	body.collision_mask=1
	body.mass=.21
	body.continuous_cd=true
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.bounce=.52
	body.physics_material_override.friction=.47
	body.max_contacts_reported=3
	body.contact_monitor=true
	body.body_entered.connect(body.clink)
	var hitbox=CollisionShape3D.new()
	hitbox.shape=BoxShape3D.new()
	hitbox.shape.size=Vector3(.121,.55,.051)
	hitbox.shape.margin=.006
	body.add_child(hitbox)
	model(body).position=Vector3.DOWN*.079
	body.position=point
	body.basis=rotation
	body.linear_velocity=Vector3(0,.57,0)-rotation.y*.61
	body.angular_velocity=rotation*Vector3(4.,2.,-7.)
	fx.add_child(body)
	var tw=body.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(body.get_node("Kunai"),"scale",Vector3.ONE*.005,.24)
	tw.tween_callback(body.queue_free)
	return body
