extends Node3D
const City=preload("res://world/kasumi.gd")
const Actor=preload("res://art/actor.gd")
const FX=preload("res://art/fx.gd")
const G=preload("res://art/geometry.gd")
var camera=Camera3D.new()
var fx=FX.new()
var city=City.new()
var actors={}
var boxes=[]
var hands=[]
var hand_glows=[]
var punch_arms={}
var game
var wave=0.
var kick=0.
var hand_move=0.
var warp=0.
var elapsed=0.
var fold
var foley={}
var first=true
var up=1.62
var displayed=Vector3.ZERO
var box_mesh
var models=[]
var cam_probe=PhysicsShapeQueryParameters3D.new()
var boom=4.2
var bank=0.0
var crosshair=Vector2(720,405)

func setup(controller):
	game=controller
	cam_probe.shape=SphereShape3D.new()
	cam_probe.shape.radius=.24
	cam_probe.collision_mask=1
	cam_probe.margin=.045
	add_child(city)
	add_child(fx)
	city.shutters.shatter.connect(func(point):
		FX.Efx.scatter(fx,point,1.3)
		fx.play_at(point,17,-6))
	add_child(camera)
	camera.near=.04
	camera.far=170.
	camera.fov=78
	camera.current=true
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
	fold.visible=false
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

func effect(e):
	if e.kind=="deny":return
	fx.effect(e)
	if e.kind=="cast" and e.spell in [0,2,5,11,12,13,14]:city.wind.disturb(e.b,2.7)
	if e.kind=="punch" and e.value>.6:city.wind.disturb(e.b,.85)
	if e.kind=="kill" and actors.has(e.target):
		actors[e.target].collapse(self,(e.b-e.a).normalized()*6.)
	if e.kind=="hit":
		if actors.has(e.target):actors[e.target].recoil=1.
		if e.target==game.mine:kick=.74
	var spoken=e.kind=="warn" or (e.spell>=0 and e.spell<12 and (e.kind in ["cast","shot"] or (e.kind=="miss" and FX.S.SPEED[e.spell]==0.)))
	if spoken and actors.has(e.id) and e.msg not in ["Réapparition","Ricochet"]:
		var caster=actors[e.id]
		caster.incant()
		fx.cue(caster.position+Vector3.UP*1.5,"cloth_1" if caster.sideways else "cloth_3",-12.)
	if e.kind=="punch":
		var side: int = punch_arms.get(e.id, 1)
		punch_arms[e.id]=1-side
		if actors.has(e.id):actors[e.id].release_punch(side,e.value)
		if e.id==game.mine:
			hand_move=0.
			kick=.26+.32*e.value
		return
	var instant_miss=e.kind=="miss" and FX.S.SPEED[e.spell]==0.
	if (e.kind in ["cast","shot"] or instant_miss) and e.msg!="Réapparition":
		if e.id==game.mine:
			hand_move=1.
			kick=.4
			if e.spell in [0,3]:warp=.62 if e.spell==0 else 1.

func avatar(key,id,p,dt):
	if !actors.has(key):
		var a=Actor.new()
		add_child(a)
		a.build(game.skin_of(id))
		a.position=p.pos
		a.rotation.y=p.yaw
		actors[key]=a
	var actor=actors[key]
	actor.visible=p.get("respawn",0)<=0
	var factor=1.-exp(-22*dt)
	if id==game.mine or actor.position.distance_squared_to(p.pos)>8.:factor=1.
	actor.position=actor.position.lerp(p.pos,factor)
	actor.rotation.y=lerp_angle(actor.rotation.y,p.yaw,factor)
	actor.rotation.z=lerp_angle(actor.rotation.z,PI if p.get("inv",0)>0 else 0.,factor)
	if p.has("hp"):
		actor.next_fist=punch_arms.get(id,1)
		actor.pose(p,dt)
		movement_audio(key,p,dt)
		if id>0 and id!=game.mine:game.voice.locate(id,actor.position+Vector3.UP*1.35)
	else:
		actor.pose({"vel":Vector3.RIGHT*5,"stun":0.,"crouch":false,"pitch":0.,"charge":0.,"anchor":0.,"shield":0.,"reflect":0.,"silence":0.},dt)

func render(state,dt):
	if !state.players.has(game.mine):return
	var existing={}
	for id in state.players:
		avatar(id,id,state.players[id],dt)
		existing[id]=true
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
	for i in state.props.size():
		var data=state.props[i]
		if i>=boxes.size():
			var box=models[City.prop_kind(i)].duplicate()
			box.visible=true
			add_child(box)
			box.position=data.pos
			boxes.append(box)
		var b=boxes[i]
		var f=1.-exp(-24*dt) if b.position.distance_squared_to(data.pos)<12 else 1.
		b.position=b.position.lerp(data.pos,f)
		b.quaternion=b.quaternion.slerp(Quaternion.from_euler(data.rot),f)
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
	if fold.visible:fold.material.set_shader_parameter("strength",warp*impact)
	var shake=(kick+minf(1,p.stun*5))*impact
	var aim=game.aim
	var feet=p.pos
	# La caméra suit directement la simulation locale. Les clients lissent les corrections réseau.
	if first or displayed.distance_squared_to(feet)>5 or game.solo or game.net.hosting:
		displayed=feet
	else:
		displayed=displayed.lerp(feet,1.-exp(-34*dt))
	first=false
	var height=(.92 if p.crouch or p.get("pin",0.)>0 else 1.62)*(-1 if p.inv>0 else 1)
	if p.respawn>0:height=.45
	up=move_toward(up,height,dt*13.)
	camera.position=displayed+Vector3.UP*(up+.031*sin(wave*2.)*run*impact)
	camera.rotation=Vector3(aim.y+shake*.036*cos(elapsed*58.),aim.x,shake*.041*sin(elapsed*51.)+run*.009*sin(wave)*impact)
	crosshair=Vector2(720,405)
	var third=game.cfg.third or p.get("rewind",0.)>0
	if third:chase(dt,displayed+Vector3.UP*up,state,p)
	else:actors[game.mine].visible=false
	camera.fov=lerpf(camera.fov,(62. if third else 78.)+impact*(clampf((speed-6.)*1.3,0.,10.)+warp*16.),minf(1.,dt*12.))
	pose_hands(p,run,third)

func pose_hands(p,run,third):
	var me=actors[game.mine]
	var punching: bool = me.punch_time>0.
	var active: int = me.punch_fist if punching else me.next_fist
	var winding: float = me.punch_windup()
	var charge_light: float = me.punch_charge_light()
	var burst: float = me.punch_burst()
	var extension: float = me.punch_extension()
	for i in 2:
		var side=i*2-1
		var m=hands[i]
		m.visible=p.respawn<=0 and !third
		var reach=extension*1.24 if punching and i==me.punch_fist else (sin(hand_move*PI) if i==1 and not punching else 0.)
		var loaded=winding if i==active else 0.
		var guard=maxf(winding,extension) if i!=active else 0.
		m.position=Vector3(side*(.375-reach*.235-.037*loaded-.071*guard),
			-.316+reach*.151+.117*loaded+.035*guard+.019*side*sin(wave)*run+.006*sin(elapsed*2.),
			-.511-reach*.25+.031*loaded-.082*guard)
		m.rotation=Vector3(.24+reach*.18-.36*loaded,side*(.24+.19*guard),-side*(.28+.61*loaded-.12*guard))
		hand_glows[i].show_charge(charge_light if m.visible and i==active else 0.,
			burst if m.visible and i==me.punch_fist else 0.,elapsed)

# Le tir conserve son origine au niveau des yeux. Le réticule suit sa projection
# dans la caméra décalée, y compris au contact d’une cible ou d’un mur.
func line_of_sight(from,dir,state):
	var end=from+dir*24.
	var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,end,1))
	if !hit.is_empty():end=hit.position
	for id in state.players:
		if id==game.mine:continue
		var other=state.players[id]
		if other.respawn>0:continue
		var vertical=Vector3.UP*(-1. if other.inv>0 else 1.)
		var points=Geometry3D.get_closest_points_between_segments(from,end,other.pos+vertical*.34,other.pos+vertical*(.74 if other.crouch else 1.44))
		if points[0].distance_to(points[1])<=.34:end=points[0]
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
	var length=4.24 if retro else 4.12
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
	camera.look_at(eye+dir*8.6-basis_aim.y*1.03,basis_aim.y)
	camera.rotation.z+=game.cfg.shake*(bank+kick*.019*cos(elapsed*48.)-p.get("mantle",0.)*.017)
	var ray=line_of_sight(eye,dir,state)
	if !camera.is_position_behind(ray):
		crosshair=camera.unproject_position(ray).clamp(Vector2(22,22),Vector2(1418,788))
	var me=actors[game.mine]
	me.visible=p.respawn<=0 and boom>.92
	me.position=displayed
	me.rotation.y=game.aim.x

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
	if f.wall!=0 and not wall and p.vel.y>3.5:
		fx.cue(pos,"drop_leather",volume+3.,.93)
		fx.cue(pos,"knife_slice",volume,1.38)
	elif f.floor and not on_floor and p.vel.y>3.:
		fx.cue(pos,"cloth_3",volume,1.12)
	elif not f.floor and on_floor and f.vy < -2.:
		fx.cue(pos,"drop_leather",volume+minf(4.,-f.vy*.31),.82)
	if p.get("dashing",false) and not f.dash:fx.cue(pos,"knife_slice",volume,1.27)
	if sliding and not f.slide:fx.cue(pos,"cloth_belt",volume,.64)
	if p.charge>.42 and f.charge<=.42:fx.cue(pos,"metal_latch",volume,.74)
	if wall or (on_floor and speed>1.3 and not sliding):
		f.phase+=dt*(clampf(speed/1.625,3.7,6.4) if wall==1 else (3.4 if wall==2 else speed/1.93))
		if f.phase>=1.:
			f.phase=fmod(f.phase,1.)
			f.step=(f.step+1)%FX.STEPS.size()
			fx.cue(pos,FX.STEPS[f.step],volume-2. if not wall else volume+2.,1.16 if wall else .98)
	else:f.phase=.6
	f.floor=on_floor
	f.wall=wall
	f.slide=sliding
	f.charge=p.charge
	f.dash=p.get("dashing",false)
	f.vy=p.vel.y
	foley[key]=f
