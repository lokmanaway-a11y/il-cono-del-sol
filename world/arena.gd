extends Node3D
const City=preload("res://world/kasumi.gd")
const Actor=preload("res://art/actor.gd")
const FX=preload("res://art/fx.gd")
const G=preload("res://art/geometry.gd")
const Barrage=preload("res://art/barrage.gd")
var barrages={}
const Rika=preload("res://art/rika.gd")
const RikaPose=preload("res://art/rika_pose.gd")
var rikas={}
var rika_gestures={}
var rika_hands:Node3D
const Portal=preload("res://art/seuil.gd")
var portals={}
var last_beat=4
var camera=Camera3D.new()
var fx=FX.new()
var ink=preload("res://art/impact_ultime.gd").new()
var traces=preload("res://art/traces.gd").new()
var city=City.new()
var actors={}
var boxes=[]
var contact_shadows=preload("res://world/appuis.gd").new()
var hands=[]
var hand_glows=[]
var punch_arms={}
var streaks={}
var game
var wave=0.
var kick=0.
var hand_move=0.
var warp=0.
var elapsed=0.
var fold
var foley={}
var first=true
var first_props=true
var up=1.62
var displayed=Vector3.ZERO
var step_origin:=Vector3.INF
var step_motion:=Vector3.ZERO
var step_hit:=KinematicCollision3D.new()
var box_mesh
var models=[]
var cam_probe=PhysicsShapeQueryParameters3D.new()
var boom=4.2
var bank=0.0
var crosshair=Vector2(720,405)

var spare_actors: Array = []
var staging:SubViewport
var samples:Node3D
var preview_gate:Node3D
var preview_sphere:Node3D

# Le menu et la partie partagent les mêmes instances. Le rendu
# hors écran prépare les matériaux du monde avant de capturer la souris.
func prepare(controller,background:bool):
	game=controller
	cam_probe.shape=SphereShape3D.new()
	cam_probe.shape.radius=.24
	cam_probe.collision_mask=1
	cam_probe.margin=.045
	add_child(city)
	add_child(contact_shadows)
	add_child(fx)
	add_child(traces)
	city.shutters.shatter.connect(func(point):
		FX.Efx.scatter(fx,point,1.3)
		fx.play_at(point,17,-6))
	if background:
		staging=SubViewport.new()
		staging.size=Vector2i(128,72)
		staging.render_target_update_mode=SubViewport.UPDATE_DISABLED
		staging.msaa_3d=Viewport.MSAA_2X if game.cfg.shadow else Viewport.MSAA_DISABLED
		add_child(staging)
		staging.add_child(camera)
		city.sun.shadow_enabled=game.cfg.shadow
		camera.position=Vector3(0,1.63,10)
	else:
		add_child(camera)
	camera.near=.04
	camera.far=170.
	camera.fov=78
	camera.current=true
	Rika.prewarm(self)
	for i in [-1,1]:
		var hand=Actor.hand(camera,i,game.cfg.skin)
		hands.append(hand)
		var glow=Actor.PunchCharge.new()
		hand.add_child(glow)
		glow.position=Vector3(0.,.042,-.067)
		glow.scale=Vector3.ONE*.57
		glow.build(true)
		hand_glows.append(glow)
	var layer=CanvasLayer.new()
	add_child(layer)
	fold=ColorRect.new()
	fold.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fold.size=Vector2(1440,810)
	fold.material=ShaderMaterial.new()
	fold.material.shader=preload("res://art/fold.gdshader")
	layer.add_child(fold)
	layer.add_child(ink)
	ink.setup(self)
	fold.visible=false
	var bank=load("res://world/mobiles.res")
	for surface in bank.props:
		var model=MeshInstance3D.new()
		model.mesh=surface
		model.material_override=City.Materials.surface(mini(4,models.size()+1))
		model.hide()
		add_child(model)
		models.append(model)
	box_mesh=models[0]

	for i in City.PROPS.size():
		var at=City.PROPS[i]
		_add_box(i,at.at if at is Dictionary else at)

func _add_box(i:int,point:Vector3):
	var box=models[i-13 if City.prop_kind(i)==City.Prop.Kind.CAR else City.prop_kind(i)].duplicate()
	add_child(box)
	box.position=point
	box.visible=true
	boxes.append(box)

func reserve_actor(skin:int):
	var a=Actor.new()
	add_child(a)
	a.build(skin)
	a.tusk_pose.prepare_world(a)
	a.position=Vector3((skin-2)*1.24,.025,5.5)
	spare_actors.append(a)

func warm_draw():
	if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled:return
	# Même cible que le combat pour les variantes de profondeur et de copie
	# de l'écran. Le fond opaque du menu (calque 5) recouvre ces dessins.
	quality(game.cfg.shadow)
	contact_shadows.update({}, {}, boxes)
	camera.reparent(self,false)
	camera.make_current()
	samples=preload("res://world/preparation_effets.gd").new()
	add_child(samples)
	samples.build(self)
	preview_gate=Portal.new()
	add_child(preview_gate)
	preview_gate.open(Vector3(0,0,6.2),spare_actors[0])
	preview_gate.ink.set_shader_parameter("age",.48)
	# Compiler la lecture du décor et de la profondeur hors combat, sans
	# appeler le chemin des événements (aucun son ou dégât dans le menu).
	preview_sphere=FX.Sphere.new()
	add_child(preview_sphere)
	preview_sphere.open(Vector3(2.6,2.0,4.),6.5,1.)
	preview_sphere.scale=Vector3.ONE*.38
	preview_sphere.pose(.42)


func warm_light():
	if samples:
		samples.illuminate()


func finish_draw():
	if samples:
		samples.free()
		samples=null
		camera.reparent(staging,false)

var eclipse
func reset_round():
	ink.reset()
	step_origin=Vector3.INF
	step_motion=Vector3.ZERO
	city.shutters.apply_masks([0,0,0,0])
	for group in [portals,barrages,rikas]:
		for node in group.values():
			if is_instance_valid(node):node.queue_free()
		group.clear()
	for id in rika_gestures.keys():_clear_rika_gesture(id)
	for a in actors.values():
		a.punch_time=0.
		a.ultimate_time=-1.
	first_props=true
	last_beat=4
	foley.clear()
	local_casts.clear()
	fx.queue_free()
	fx=FX.new()
	add_child(fx)
	kick=0.
	warp=0.
	up=1.62
	boom=4.2

func activate():
	finish_draw()
	if staging:
		staging.render_target_update_mode=SubViewport.UPDATE_DISABLED
		camera.reparent(self,false)
		camera.position=Vector3.ZERO
		camera.make_current()
		staging.queue_free()
		staging=null
		if preview_gate:preview_gate.free()
		if preview_sphere:preview_sphere.free()
		for a in spare_actors:a.hide()
		# La tenue a pu changer après la préparation.
		for i in hands.size():
			hands[i].mesh=load(Actor.ACCESSORIES).meshes[12+game.cfg.skin*2+i]
		process_mode=Node.PROCESS_MODE_INHERIT
	if game.last_standing():
		eclipse=preload("res://art/eclipse.gd").new()
		add_child(eclipse)
	if FX.S.RIKA in game.kit:_build_rika_hands()
	quality(game.cfg.shadow)
	if game.solo or FX.S.TUSK in game.kit:
		for a in spare_actors:
			if a.skin==game.cfg.skin:
				a.tusk_pose.prepare_view(a,hands[0])
				break

func _borrow_actor(skin:int):
	for a in spare_actors:
		if a.skin==skin:
			spare_actors.erase(a)
			return a
	var a=Actor.new()
	add_child(a)
	a.build(skin)
	a.tusk_pose.prepare_world(a)
	return a

# Génération hors partie par tools/bake_mobiles.gd.
func sculpt_models():
	var g=G.new()
	g.box(Vector3.ZERO,Vector3.ONE*.746,"995538")
	for j in 3:
		for i in [-1,1]:
			var n=[Vector3.RIGHT,Vector3.UP,Vector3.BACK][j]*i
			var a=[Vector3.UP,Vector3.BACK,Vector3.RIGHT][j]
			var b=a.cross(n)
			for k in [-1,1]:
				g.box(n*.37+a*.31*k,n.abs()*.03+a*.09+b.abs()*.745,"e9a963")
				g.box(n*.38+b*.32*k,n.abs()*.025+b.abs()*.08+a*.75,"49363a")
			g.bar(n*.372-a*.29-b*.29,n*.372+a*.29+b*.29,.047,"f8c071")
	box_mesh=g.finish(self)
	box_mesh.visible=false
	models=[box_mesh,ball_model(),barrel_model()]
	for color in ["b74b4d","ede2bf","536887","d89946"]:
		models.append(City.car_model(self,color))

func ball_model():
	var g=G.new()
	g.smooth_skin=true
	for i in 10:
		var a=-PI*.5+PI*i/10.
		var b=a+PI/10.
		g.taper(Vector3.UP*.21*sin(a),Vector3.UP*.21*sin(b),.21*cos(a),.21*cos(b),"f87d30",1.,14)
	for k in 3:
		var rot=Basis(Vector3.RIGHT,PI*.5) if k==2 else Basis(Vector3.UP,k*PI*.5)
		for j in 28:
			var start=rot*Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/28.)
			var end=rot*Vector3.RIGHT.rotated(Vector3.BACK,TAU*(j+1)/28.)
			g.bar(start*.212,end*.212,.012,"301926")
	var m=g.finish(self)
	m.visible=false
	return m

func barrel_model():
	var g=G.new()
	g.taper(Vector3.DOWN*.46,Vector3.UP*.46,.328,.328,"b7352d",1.,14)
	for y in [-.45,-.21,.21,.45]:
		g.taper(Vector3.UP*(y-.016),Vector3.UP*(y+.016),.341,.341,"393347",1.,14)
	g.taper(Vector3.DOWN*.11,Vector3.UP*.11,.332,.332,"f6a846",1.,14)
	for i in 14:
		var rot=Basis(Vector3.UP,TAU*(i+.5)/14.)
		g.box(rot*Vector3(0,0,.325),Vector3(.080,.215,.014),"2a2634",rot*Basis(Vector3.FORWARD,.36))
	var m=g.finish(self)
	m.visible=false
	return m

func quality(full):
	city.sun.shadow_enabled=full
	var view=get_viewport()
	view.msaa_3d=Viewport.MSAA_2X if full else Viewport.MSAA_DISABLED
	view.scaling_3d_scale=1.0 if full else 0.67

var local_casts={}

# Retour visuel dès le pas d'entrée. Seul le serveur décide des impacts.
func anticipate(input,p,personal):
	var id=input.cast
	if id<0 or (id>=16 and id not in [FX.S.RIKA,FX.S.CELESTIAL,FX.S.ASTRE]) or not actors.has(game.mine) or not personal.has("cd"):return
	if p.get("astre_locked",false) or p.get("barrage_locked",false) or p.respawn>0 or p.stun>0 or p.pin>0 or p.silence>0 or p.rewind>0:return
	var ultimate=id in FX.S.ULTIMATES
	if id>=personal.cd.size() or personal.cd[id]>0 or (ultimate and personal.ult<100.):return
	var now=Time.get_ticks_msec()
	if now-local_casts.get(id,-2000)<850:return
	local_casts[id]=now
	if id==FX.S.RIKA:
		_rika_gesture(game.mine,p.pos+Vector3.UP*1.35)
		return
	if id in [FX.S.CELESTIAL,FX.S.ASTRE]:
		actors[game.mine].start_ultimate(id)
		kick=.36
		return
	if id not in [13,15]:actors[game.mine].incant()
	hand_move=1.
	kick=.36
	var eye=p.pos+Vector3.UP*(.92 if p.crouch else 1.62)*(-1 if p.inv>0 else 1)
	var dir=-Basis.from_euler(Vector3(input.pitch,input.yaw,0.)).z
	if FX.S.SPEED[id]>0:
		fx.effect({"kind":"shot","spell":id,"id":game.mine,"a":eye,"b":eye+dir*FX.S.RANGE[id],"value":FX.S.SPEED[id]})
	else:
		fx.ring(fx.hand_origin(eye,eye+dir),.3,Color(FX.P.COLORS[id]),dir,.13)

# Sous latence, montrer immédiatement le geste prédit par le contrôleur.
# La confirmation ne rejoue pas le bras. Seul un "hit" envoyé par l'hôte
# déclenche les réactions, les sons d'impact et l'affichage des dégâts.
var punches_in_flight:Array[int]=[]

func expire_punches():
	while !punches_in_flight.is_empty() and Time.get_ticks_msec()-punches_in_flight.front()>1500:
		punches_in_flight.pop_front()

func wind_punch(id:int,strength:float,rasengan:=false):
	var side:int=punch_arms.get(id,1)
	punch_arms[id]=1-side
	if actors.has(id):actors[id].release_punch(side,strength,rasengan)
	if id==game.mine:
		hand_move=0.
		kick=maxf(kick,.26+.32*strength)

func anticipate_punch(strength:float):
	expire_punches()
	punches_in_flight.append(Time.get_ticks_msec())
	wind_punch(game.mine,strength)

func _rika_gesture(id:int, origin:Vector3):
	if rika_gestures.has(id):return
	rika_gestures[id]={"age":0.,"ring":null}
	fx.cue(origin,"cloth_1",-13.,1.15)
	if id==game.mine:
		hand_move=0.
		kick=.09

func _rika_effect(e, anticipated:bool):
	match e.kind:
		"cast":_rika_gesture(e.id,e.a)
		"deny":
			if anticipated:_clear_rika_gesture(e.id)
		"shot":
			if rikas.has(e.id):rikas[e.id].queue_free()
			var companion=Rika.new()
			rikas[e.id]=companion
			add_child(companion)
			companion.appear(self,e.a,e.b,e.id,e.value)
			if e.id==game.mine:traces.pulse=maxf(traces.pulse,1.9)
		"focus":
			if rikas.has(e.id):rikas[e.id].focus_id=e.target
		"impact":
			if rikas.has(e.id):rikas[e.id].contact(e,self)
		"hit":
			if rikas.has(e.id):rikas[e.id].confirm(e)
		"miss":
			if rikas.has(e.id):rikas[e.id].disappear(self)
		"kill":
			if actors.has(e.target):actors[e.target].collapse(self,e.a.direction_to(e.b)*6.)

func _clear_rika_gesture(id:int):
	if not rika_gestures.has(id):return
	var ring=rika_gestures[id].ring
	if is_instance_valid(ring):ring.queue_free()
	rika_gestures.erase(id)

func _advance_rika(state,dt:float):
	for id in rikas.keys():
		var companion=rikas[id]
		companion.advance(self,state.players.get(id,{}),dt,state.players.get(companion.focus_id,{}))
		if companion.ended:
			companion.queue_free()
			rikas.erase(id)
	for id in rika_gestures.keys():
		var data=rika_gestures[id]
		data.age+=dt
		if not state.players.has(id) or state.players[id].respawn>0 or (data.age>RikaPose.END+.22 and not rikas.has(id)):
			_clear_rika_gesture(id)
			continue
		if not actors.has(id):continue
		var actor=actors[id]
		if not is_instance_valid(data.ring):
			data.ring=RikaPose.make_ring()
			actor.add_child(data.ring)
		RikaPose.actor_pose(actor,data.ring,data.age)

func palm_contact(point:Vector3):
	ink.strike(FX.S.PALM,point)

func effect(e):
	if e.spell in FX.S.ULTIMATES:ink.receive(e)
	if e.spell==FX.S.ASTRE:
		if e.kind=="miss" and actors.has(e.id) and actors[e.id].ultimate_spell==e.spell:
			actors[e.id].ultimate_time=-1.
		if e.kind=="impact" and camera.position.distance_squared_to(e.b)<400.:
			kick=maxf(kick,.78)
			city.wind.disturb(e.b,7.5)
	var local=e.id==game.mine and local_casts.has(e.spell)
	var anticipated=local and Time.get_ticks_msec()-local_casts[e.spell]<1400
	if local and e.kind in ["cast","shot","miss","deny"]:
		local_casts.erase(e.spell)
	if e.spell==FX.S.RIKA:
		_rika_effect(e,anticipated)
		return
	if e.kind=="deny":
		if anticipated:fx.stop_shot(Vector2i(e.id,e.spell))
		return
	if e.spell>=0 and e.spell!=FX.S.RASENGAN and e.kind in ["cast","shot"] and e.msg not in ["Réapparition","Ricochet"]:
		traces.technique(e.spell,e.a,e.b,Color(FX.P.COLORS[e.spell]),e.id==game.mine)
	if e.kind=="hit" and e.value>0:
		var punch=e.msg=="Coup de poing"
		var finisher=e.spell!=FX.S.BARRAGE or e.value>7.
		var col=Color(FX.P.COLORS[e.spell]) if e.spell>=0 else Color("ff7137")
		var point=e.b+Vector3.UP*.33 if punch else e.b
		traces.impact(point,e.a.direction_to(point),col,finisher and (punch or e.value>20.))
		if finisher and e.id==game.mine:traces.pulse=maxf(traces.pulse,3.8 if punch else 2.45)
	if e.spell==FX.S.BARRAGE and e.kind in ["cast","impact","miss","hit"]:
		if e.kind=="cast":
			if barrages.has(e.id):barrages[e.id].queue_free()
			var echo=Barrage.new()
			barrages[e.id]=echo
			add_child(echo)
			echo.summon(game.skin_of(e.id),e.id)
			var dye=game.match_dyes.get(e.id,0)
			if dye:
				for mat in echo.materials:mat.set_shader_parameter("team_dye",Actor.accent(game.skin_of(e.id),dye))
			if actors.has(e.id):actors[e.id].gesture=0.
			fx.cue(e.a,"apparition",-7.,1.32)
			fx.ring(e.a,.61,Color("ffe994"),e.a.direction_to(e.b),.19)
			if e.id==game.mine:
				hand_move=1.
				kick=.25
		elif e.kind=="impact" and barrages.has(e.id):
			barrages[e.id].contact(e,self)
		elif e.kind=="hit" and actors.has(e.target):
			actors[e.target].recoil=.55 if e.value<7. else 1.
		elif e.kind=="miss" and barrages.has(e.id):
			barrages[e.id].age=1.44
			barrages[e.id].out=true
		return
	if e.spell==FX.S.TUSK and e.kind in ["cast","shot","impact","miss"]:
		var muzzle:=Vector3.INF
		if e.kind=="shot" and actors.has(e.id):
			var remaining:int=game.state.get("players",{}).get(e.id,{}).get("tusk",0)
			if e.id==game.mine and not game.cfg.third:muzzle=actors[e.id].tusk_fps_muzzle(hands[0],remaining)
			else:muzzle=actors[e.id].tusk_muzzle(remaining)
			if e.id==game.mine:
				kick=maxf(kick,.12)
		fx.tusk_event(e,muzzle)
		return
	if e.spell==FX.S.RASENGAN and e.kind=="cast":
		fx.effect(e)
		return
	if e.spell==13:fx.distortion=clampf(game.cfg.shake/.68,0.,1.)
	if not (anticipated and e.kind=="shot"):fx.effect(e)
	if e.kind=="cast" and e.spell in [0,2,5,11,12,13,14,15,FX.S.CELESTIAL]:city.wind.disturb(e.b,2.7)
	if e.kind=="punch" and e.value>.6:city.wind.disturb(e.b,.85)
	if e.kind=="kill" and actors.has(e.target):
		actors[e.target].collapse(self,(e.b-e.a).normalized()*6.)
	if e.kind=="hit":
		if actors.has(e.target) and e.value>0:
			var victim=actors[e.target]
			if e.msg=="Coup de poing":
				victim.melee.receive(victim.basis.inverse()*e.b.direction_to(e.a),e.value,punch_arms.get(e.id,1))
				victim.recoil=.32
				if e.id==game.mine:kick=.68
			else:victim.recoil=1.
		if e.target==game.mine:kick=.74
	var spoken=(e.spell>=0 and (e.kind in ["cast","shot"] or (e.kind=="miss" and FX.S.SPEED[e.spell]==0.)))
	if e.kind=="cast" and e.spell in [13,15,FX.S.CELESTIAL,FX.S.ASTRE] and actors.has(e.id) and not (e.spell in [FX.S.CELESTIAL,FX.S.ASTRE] and anticipated):
		actors[e.id].start_ultimate(e.spell)
	elif e.kind=="shot" and e.spell==16 and actors.has(e.id):
		actors[e.id].release_punch(1,.2)
	elif spoken and e.spell!=FX.S.ASTRE and not anticipated and actors.has(e.id) and e.msg not in ["Réapparition","Ricochet"]:
		var caster=actors[e.id]
		caster.incant()
		fx.cue(caster.position+Vector3.UP*1.5,"cloth_1" if caster.sideways else "cloth_3",-12.)
	if e.kind=="punch":
		expire_punches()
		if e.spell==FX.S.RASENGAN:wind_punch(e.id,e.value,true)
		elif e.id==game.mine and not punches_in_flight.is_empty():
			punches_in_flight.pop_front()
		else:wind_punch(e.id,e.value)
		return
	var instant_miss=e.kind=="miss" and FX.S.SPEED[e.spell]==0.
	if (e.kind in ["cast","shot"] or instant_miss) and e.msg!="Réapparition":
		if e.id==game.mine:
			if e.spell==FX.S.CELESTIAL:kick=.54
			elif not anticipated and e.spell not in [13,15]:
				hand_move=1.
				kick=.4
			if e.spell==3:
				warp=1.

func avatar(key,id,p,dt):
	if !actors.has(key):
		var a=_borrow_actor(game.skin_of(id))
		a.recolor(game.match_dyes.get(id,0))
		a.position=p.pos
		a.rotation.y=p.yaw
		actors[key]=a
	var actor=actors[key]
	actor.visible=p.get("respawn",0)<=0
	var factor=1.
	if game.solo and id!=game.mine and actor.position.distance_squared_to(p.pos)<=8.:
		factor=1.-exp(-22*dt)
	actor.position=actor.position.lerp(p.pos,factor)
	var pin_normal:Vector3=p.get("pin_normal",Vector3.ZERO)
	if pin_normal!=Vector3.ZERO:
		actor.rotation.y=atan2(-pin_normal.x,-pin_normal.z)
	else:
		actor.rotation.y=lerp_angle(actor.rotation.y,p.yaw,factor)
	actor.rotation.z=lerp_angle(actor.rotation.z,PI if p.get("inv",0)>0 else 0.,factor)
	if p.has("hp"):
		actor.next_fist=punch_arms.get(id,1)
		if game.remaining<=game.duration():
			game.dances.pose(actor,id)
			actor.pose(p,dt,rika_gestures.has(id) and rika_gestures[id].age<RikaPose.END)
			movement_audio(key,p,dt)
			if foley.has(key):traces.fist(actor,foley[key])
		if id>0 and id!=game.mine:game.voice.locate(id,actor.position+Vector3.UP*1.35)
	else:
		actor.pose({"vel":Vector3.RIGHT*5,"stun":0.,"crouch":false,"pitch":0.,"charge":0.,"anchor":0.,"shield":0.,"reflect":0.,"silence":0.},dt)

func entrances(state,dt):
	var left=game.remaining-game.duration()
	var beat=maxi(0,ceili(left))
	if beat!=last_beat and (beat or last_beat==1):
		fx.cue(camera.position,"confirmation_002" if beat==0 else "metal_click",-9.,1.36-beat*.13)
		last_beat=beat
	for id in portals.keys():
		if !state.players.has(id) or left<=0:
			portals[id].queue_free()
			portals.erase(id)
	if left<=0:return
	for id in state.players:
		var a=actors[id]
		var point=state.players[id].pos
		if !portals.has(id):
			var portal=Portal.new()
			add_child(portal)
			portal.open(point,a)
			portals[id]=portal
		portals[id].appear(self,a,point,3.-left,id==game.mine,dt)
		if id==game.mine and boom<.92:a.visible=false

# Entre deux pas de la prédiction locale (60 Hz), dessiner la fraction
# déjà écoulée du pas suivant. Le balayage se fait une fois par pas physique.
# L'état envoyé, la visée et les positions de collision ne sont jamais modifiés.
func prepare_camera_step(body:CharacterBody3D,p:Dictionary,dt:float):
	var previous:=step_origin
	step_origin=p.pos
	step_motion=Vector3.ZERO
	if p.respawn>0. or p.pin>0. or p.rewind>0. or p.barrage_locked or p.mantle>0.:
		return
	var travel:Vector3=p.vel*dt
	if p.grounded and absf(p.vel.y)<1.:travel.y=0.
	# Inclure les petites corrections déjà appliquées sur le pas précédent.
	# Les grands écarts (saut, changement de direction, téléportation)
	# doivent prendre la nouvelle vitesse sans reproduire l'ancienne.
	if previous.is_finite():
		var delta_pos:=step_origin-previous
		if delta_pos.distance_squared_to(travel)<.0025 and delta_pos.dot(travel)>0.:
			travel=delta_pos
	if travel.length_squared()<.000001:return
	# Ne pas anticiper une arrivée de téléportation ni traverser les murs.
	travel=travel.limit_length(.32)
	if body.test_move(body.global_transform,travel,step_hit,.003):
		travel=step_hit.get_travel().limit_length(travel.length())
	step_motion=travel

func render(state,dt,fraction:float=Engine.get_physics_interpolation_fraction()):
	if !state.players.has(game.mine):return
	if eclipse:eclipse.display(game.survival,game.remaining)
	traces.advance(dt)
	fx.advance_spirals(state.players,dt)
	var existing={}
	for id in state.players:
		avatar(id,id,state.players[id],dt)
		existing[id]=true
	for id in barrages.keys():
		var echo=barrages[id]
		if echo.age>=Barrage.END or not state.players.has(id) or state.players[id].respawn>0:
			if actors.has(id):Barrage.Pose.command(actors[id],-1.)
			echo.queue_free()
			barrages.erase(id)
		else:echo.advance(self,state.players[id],dt)
	_advance_rika(state,dt)
	for i in state.clones.size():
		var clone=state.clones[i]
		var key="double%d"%i
		avatar(key,clone.id,clone,dt)
		existing[key]=true
	for k in actors.keys():
		if !existing.has(k):
			actors[k].queue_free()
			actors.erase(k)
			foley.erase(k)
			if streaks.has(k):
				streaks[k].queue_free()
				streaks.erase(k)
	var prop_blend:=1.-exp(-24.*dt)
	for i in state.props.size():
		var data=state.props[i]
		if i>=boxes.size():
			_add_box(i,data.pos)
		var b=boxes[i]
		var distance:float=b.position.distance_squared_to(data.pos)
		var f:=prop_blend if not first_props and distance<12. else 1.
		if distance>.00000001 or first_props:b.position=b.position.lerp(data.pos,f)
		var orientation:=Quaternion.from_euler(data.rot)
		if first_props or absf(b.quaternion.dot(orientation))<.9999999:
			b.quaternion=b.quaternion.slerp(orientation,f)
	contact_shadows.update(state.players,actors,boxes)
	first_props=false
	var p=state.players[game.mine]
	var speed=Vector2(p.vel.x,p.vel.z).length()
	var run=clampf(speed*.12,0.,1.) if abs(p.vel.y)<.2 else 0.
	elapsed+=dt
	wave+=dt*minf(17,speed*1.55)
	kick=move_toward(kick,0.,dt*2.7)
	hand_move=move_toward(hand_move,0.,dt*4.6)
	warp=move_toward(warp,0.,dt*3.35)
	var impact=game.cfg.shake
	fold.visible=warp*impact>.01
	if fold.visible:
		fold.material.set_shader_parameter("strength",warp*impact)
	var shake=(kick+minf(1,p.stun*5))*impact
	var aim=game.aim
	var feet=p.pos
	displayed=feet
	if step_motion!=Vector3.ZERO and feet==step_origin and p.respawn<=0. and p.pin<=0. and p.rewind<=0. and not p.barrage_locked and p.mantle<=0.:
		displayed+=step_motion*clampf(fraction,0.,1.)
	first=false
	var ground_pin:bool=p.get("pin",0.)>0 and p.get("pin_normal",Vector3.ZERO)==Vector3.ZERO
	var height=(.92 if p.crouch or ground_pin else 1.62)*(-1 if p.inv>0 else 1)
	if p.respawn>0:height=.45
	up=move_toward(up,height,dt*13.)
	camera.position=displayed+Vector3.UP*(up+.031*sin(wave*2.)*run*impact)
	camera.rotation=Vector3(aim.y+shake*.036*cos(elapsed*58.),aim.x,shake*.041*sin(elapsed*51.)+run*.009*sin(wave)*impact)
	crosshair=Vector2(720,405)
	var third=game.cfg.third or p.get("rewind",0.)>0 or game.remaining>game.duration()
	if third:chase(dt,displayed+Vector3.UP*up,state,p)
	else:actors[game.mine].visible=false
	if !game.solo:
		entrances(state,dt)
		if game.remaining>game.duration():
			var intro=smoothstep(.08,.92,game.remaining-game.duration())
			camera.rotation.x-=.31*intro*game.cfg.shake

	# Une impulsion optique sans modifier la direction du tir ni la visée précise.
	var lens=44. if third else 52.
	if !game.aiming():
		camera.rotation.z+=traces.tilt*impact
		lens=(62. if third else 78.)+impact*(clampf((speed-6.)*1.3,0.,10.)+warp*16.+traces.pulse)
	camera.fov=lerpf(camera.fov,lens,minf(1.,dt*12.))
	traces.draw_marks(camera.position)
	pose_hands(p,run,third)
	for id in state.players:
		var actor=actors[id]
		if actor.punch_time<=0.:
			if streaks.has(id):streaks[id].hide()
			continue
		if not streaks.has(id):
			streaks[id]=preload("res://art/file_direct.gd").new()
			add_child(streaks[id])
		var fps=id==game.mine and not third
		streaks[id].follow(actor,camera,hands[actor.punch_fist] if fps else null)
	# Avant le premier lancer, le choix reste visible uniquement par son propriétaire.
	var me=actors[game.mine]
	var ring_pose=rika_gestures.has(game.mine) and rika_gestures[game.mine].age<RikaPose.END
	var blade=not me.rasengan_active() and not me.tusk_active() and not game.dances.local_active() and me.punch_time<=0. and me.ultimate_time<0. and not ring_pose and p.charge<=0. and not barrages.has(game.mine) and 16 in game.kit and game.personal.get("kunai",0)>0 and p.respawn<=0 and game.remaining<=game.duration()
	actors[game.mine].show_kunai(blade and third)
	Actor.show_kunai_fps(hands[1],blade and not third)
	if eclipse and p.respawn>0. and actors.has(game.survival.watching):
		spectate(actors[game.survival.watching])

func spectate(subject):
	# Suivi d'un survivant. La caméra s'arrête sur le premier mur.
	var pivot=subject.position+Vector3.UP*1.50
	var offset=Basis.from_euler(Vector3(clampf(game.aim.y,-1.16,.5),game.aim.x,0.))*Vector3(0.,.66,4.05)
	cam_probe.transform=Transform3D(Basis.IDENTITY,pivot)
	cam_probe.motion=offset
	var fractions=get_world_3d().direct_space_state.cast_motion(cam_probe)
	camera.position=pivot+offset*maxf(.015,fractions[0]-.02)
	camera.look_at(pivot)
	camera.fov=67.

func _build_rika_hands():
	rika_hands=RikaPose.new()
	camera.add_child(rika_hands)
	rika_hands.setup(game.cfg.skin)

func pose_hands(p,run,third):
	var me=actors[game.mine]
	var ring_pose=not third and rika_gestures.has(game.mine) and rika_gestures[game.mine].age<RikaPose.END
	var punching: bool = me.punch_time>0.
	var active: int = me.punch_fist if punching else me.next_fist
	var winding: float = me.punch_windup()
	var charge_light: float = me.punch_charge_light()
	var burst: float = me.punch_burst()
	var extension: float = me.punch_extension()
	for i in 2:
		var side=i*2-1
		var m=hands[i]
		m.visible=p.respawn<=0 and !third and not ring_pose and not game.dances.local_active()
		var reach=extension*1.24 if punching and i==me.punch_fist else (sin(hand_move*PI) if i==1 and not punching else 0.)
		if barrages.has(game.mine) and i==1:
			var t=barrages[game.mine].age
			reach=smoothstep(.04,.19,t)*(1.-smoothstep(1.30,1.56,t))
		var loaded=winding if i==active else 0.
		var guard=maxf(winding,extension) if i!=active else 0.
		m.position=Vector3(side*(.375-reach*.235-.037*loaded-.071*guard),
			-.316+reach*.151+.117*loaded+.035*guard+.019*side*sin(wave)*run+.006*sin(elapsed*2.),
			-.511-reach*.25+.031*loaded-.082*guard)
		m.rotation=Vector3(.24+reach*.18-.36*loaded,side*(.24+.19*guard),-side*(.28+.61*loaded-.12*guard))
		if not third:me.ultimate_hands(m,i)
		me.tusk_hands(m,i,m.visible and not barrages.has(game.mine))
		me.rasengan_hands(m,i,m.visible and not barrages.has(game.mine))
		hand_glows[i].show_charge(charge_light if m.visible and i==active else 0.,
			burst if m.visible and not me.rasengan_active() and i==me.punch_fist else 0.,elapsed)
	if ring_pose:
		if not rika_hands:_build_rika_hands()
		rika_hands.first_person(rika_gestures[game.mine].age)
	elif rika_hands:
		rika_hands.hide()

# Réticule fixe. On converge des yeux vers le point sous le pixel central
# seulement au lancement. Le rayon du combattant reste bloqué par les murs.
func shot_direction(state,lowering:=false):
	var p=state.players[game.mine]
	var eye=p.pos+Vector3.UP*(.92 if p.crouch or lowering else 1.62)*(-1 if p.inv>0 else 1)
	# Le personnage avance pendant le pas du tir. Conserver le point affiché
	# sous le réticule lorsque la sortie du sort se déplace avec lui.
	eye+=p.vel.limit_length(15.)/Engine.physics_ticks_per_second
	var basis_aim=Basis.from_euler(Vector3(game.aim.y,game.aim.x,0.))
	var dir=-basis_aim.z
	if first:return dir
	var target=line_of_sight(camera.position,dir,state)
	if (target-eye).dot(dir)<.03:return dir
	return (target-eye).normalized()

func line_of_sight(from,dir,state):
	var end=from+dir*54.
	var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,end,1))
	if !hit.is_empty():end=hit.position
	for id in state.players:
		if id==game.mine:continue
		if game.team_play() and game.net.teams.get(id)==game.net.teams.get(game.mine):continue
		var other=state.players[id]
		if other.respawn>0:continue
		var vertical=Vector3.UP*(-1. if other.inv>0 else 1.)
		var points=Geometry3D.get_closest_points_between_segments(from,end,other.pos+vertical*.34,other.pos+vertical*(.74 if other.crouch else 1.44))
		# Projeter la profondeur au centre de la visée, sans diriger la
		# caméra vers le joueur. Le serveur vérifie encore murs et portée.
		if points[0].distance_to(points[1])<=.34+FX.S.RAY_MARGIN:end=points[0]
	for i in boxes.size():
		var b=boxes[i]
		var inv=b.transform.affine_inverse()
		var point=City.Prop.intersect_local(City.prop_kind(i),inv*from,inv*end)
		if point!=null:end=b.transform*point
	return end

func chase(dt,eye,state,p):
	var basis_aim=Basis.from_euler(Vector3(game.aim.y,game.aim.x,0))
	var dir=-basis_aim.z
	var retro=p.get("rewind",0.)>0
	var length=4.24 if retro else (2.65 if game.aiming() else 4.12)
	var offset=basis_aim.x*1.12+basis_aim.y*.50-dir*length
	# Sur une course parallèle, décaler le bras de caméra côté rue.
	var wall:Vector3=p.get("wall_normal",Vector3.ZERO)
	var running:bool=p.get("wall_mode",0)==1
	var lean:float=basis_aim.x.dot(wall) if running else 0.
	if running and offset.dot(wall)<.56:
		offset+=wall*(.56-offset.dot(wall))
	bank=lerpf(bank,lean*.09,1.-exp(-dt*12.))
	cam_probe.transform=Transform3D(Basis.IDENTITY,eye)
	cam_probe.motion=offset
	var fractions=get_world_3d().direct_space_state.cast_motion(cam_probe)
	var space=fractions[0] if fractions.size() else 1.
	var max_len=maxf(0.,space*offset.length()-.05)
	boom=minf(max_len,lerpf(boom,max_len,1.-exp(-10.*dt)))
	camera.position=eye+offset.normalized()*boom
	camera.basis=basis_aim
	camera.rotation.z+=game.cfg.shake*(bank+kick*.019*cos(elapsed*48.)-p.get("mantle",0.)*.017)
	var me=actors[game.mine]
	me.visible=p.respawn<=0 and boom>.92
	me.position=displayed
	if p.get("pin_normal",Vector3.ZERO)==Vector3.ZERO:me.rotation.y=game.aim.x

# Les transitions utilisent les mêmes états pour le joueur local et les autres.
func movement_audio(key,p,dt):
	if p.respawn>0.:
		foley.erase(key)
		return
	var on_floor=bool(p.get("grounded",false))
	var wall=int(p.get("wall_mode",0))
	var sliding=bool(p.get("sliding",false))
	var speed=Vector2(p.vel.x,p.vel.z).length()
	var volume=-10. if key==game.mine else -13.
	var f=foley.get(key,{"floor":on_floor,"wall":wall,"slide":false,"vy":0.,"phase":0.,"charge":0.,"dash":false,"step":0})
	var pos=p.pos
	if wall!=0 and f.wall==0:
		fx.cue(pos,"cloth_belt",volume,1.22)
		f.phase=.88
	var air=p.get("air_jump",false)
	if air and !f.get("air",false):
		fx.cue(pos,"knife_slice",volume+3.,1.54)
		fx.burst(pos,Color("d4f7ff"),14,.68)
		for j in 3:
			fx.ring(pos-Vector3.UP*j*.14,.83-.16*j,Color("dcfbff"),Vector3.UP,.23,0,j*.025)
		if key==game.mine:kick=.28
	if f.wall!=0 and not wall and p.vel.y>3.5:
		fx.burst(pos,Color("fff3db"),10,.58)
		if key==game.mine:kick=.31
		fx.cue(pos,"drop_leather",volume+3.,.93)
		fx.cue(pos,"knife_slice",volume-4.,1.38)
		fx.cue(pos,"parkour_propulsion",volume-1.,1.1)
	elif f.floor and not on_floor and p.vel.y>3.:
		fx.cue(pos,"cloth_3",volume,1.12)
	elif not f.floor and on_floor and f.vy < -2.:
		fx.cue(pos,"drop_leather",volume+minf(4.,-f.vy*.31),.82)
		if f.vy < -7.:
			fx.ring(pos+Vector3.UP*.05,.88,Color("eac2a4"),Vector3.UP,.14)
			if key==game.mine:kick=clampf(-f.vy*.026,.19,.68)
	if p.get("dashing",false) and not f.dash:
		fx.cue(pos,"knife_slice",volume-4.,1.27)
		fx.cue(pos,"parkour_propulsion",volume-2.)
	if sliding and not f.slide:fx.cue(pos,"cloth_belt",volume,.64)
	if p.charge>.42 and f.charge<=.42:fx.cue(pos,"metal_latch",volume,.74)
	var step=false
	if wall or (on_floor and speed>1.3 and not sliding):
		f.phase+=dt*(clampf(speed/1.625,3.7,6.4) if wall==1 else (3.4 if wall==2 else speed/1.93))
		if f.phase>=1.:
			f.phase=fmod(f.phase,1.)
			step=true
			f.step=(f.step+1)%FX.STEPS.size()
			fx.cue(pos,FX.STEPS[f.step],volume-2. if not wall else volume+2.,1.16 if wall else .98)
	else:f.phase=.6
	traces.sample(actors[key],p,f,step,key==game.mine,dt)
	f.air=air
	f.floor=on_floor
	f.wall=wall
	f.slide=sliding
	f.charge=p.charge
	f.dash=p.get("dashing",false)
	f.vy=p.vel.y
	foley[key]=f
