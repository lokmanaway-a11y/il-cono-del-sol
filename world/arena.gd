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
var game
var wave=0.
var kick=0.
var hand_move=0.
var arm=1
var next_arm=1
var is_punch=false
var warp=0.
var elapsed=0.
var fold
var next_step=0.
var first=true
var up=1.62
var displayed=Vector3.ZERO
var box_mesh

func setup(controller):
	game=controller
	add_child(city)
	add_child(fx)
	add_child(camera)
	camera.near=.04
	camera.far=170.
	camera.fov=78
	camera.current=true
	for i in [-1,1]:hands.append(Actor.hand(camera,i,game.cfg.skin))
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

func quality(full):
	city.sun.shadow_enabled=full
	var view=get_viewport()
	view.msaa_3d=Viewport.MSAA_2X if full else Viewport.MSAA_DISABLED
	view.scaling_3d_scale=1.0 if full else 0.67

func effect(e):
	if e.kind=="deny":return
	fx.effect(e)
	if e.kind=="kill" and actors.has(e.target):
		actors[e.target].collapse(self,(e.b-e.a).normalized()*6.)
	if e.kind=="hit":
		if actors.has(e.target):actors[e.target].recoil=1.
		if e.target==game.mine:kick=.74
	var instant_miss=e.kind=="miss" and FX.S.SPEED[e.spell]==0.
	if (e.kind in ["cast","punch","shot"] or instant_miss) and e.msg!="Réapparition":
		if e.id==game.mine:
			hand_move=1.
			is_punch=e.kind=="punch"
			arm=next_arm if is_punch else 1
			if is_punch:next_arm=1-arm
			kick=(.26+.32*e.value) if is_punch else .4
			if e.spell in [0,3,4]:warp=.62 if e.spell==0 else 1.
		elif actors.has(e.id):actors[e.id].strike=1.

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
	if actor.position.distance_squared_to(p.pos)>8.:factor=1.
	actor.position=actor.position.lerp(p.pos,factor)
	actor.rotation.y=lerp_angle(actor.rotation.y,p.yaw,factor)
	actor.rotation.z=lerp_angle(actor.rotation.z,PI if p.get("inv",0)>0 else 0.,factor)
	if p.has("hp"):
		actor.pose(p,dt)
		if id>0:game.voice.locate(id,actor.position+Vector3.UP*1.35)
	else:
		actor.pose({"vel":Vector3.RIGHT*5,"stun":0.,"crouch":false,"pitch":0.,"charge":0.,"anchor":0.,"shield":0.,"reflect":0.,"silence":0.},dt)

func render(state,dt):
	if !state.players.has(game.mine):return
	var existing={}
	for id in state.players:
		if id==game.mine:continue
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
	for i in state.props.size():
		var data=state.props[i]
		if i>=boxes.size():
			var box=box_mesh.duplicate()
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
	if run>.35 and wave>=next_step:
		next_step=wave+PI
		fx.play_at(p.pos,19,-15)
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
	var height=(.92 if p.crouch else 1.62)*(-1 if p.inv>0 else 1)
	if p.respawn>0:height=.45
	up=move_toward(up,height,dt*13.)
	camera.position=displayed+Vector3.UP*(up+.031*sin(wave*2.)*run*impact)
	camera.rotation=Vector3(aim.y+shake*.036*cos(elapsed*58.),aim.x,shake*.041*sin(elapsed*51.)+run*.009*sin(wave)*impact)
	camera.fov=lerpf(camera.fov,78.+impact*(clampf((speed-6.)*1.3,0.,10.)+warp*16.),minf(1.,dt*12.))
	for i in 2:
		var side=i*2-1
		var m=hands[i]
		m.visible=p.respawn<=0
		var reach=sin(hand_move*PI) if i==arm else 0.
		if is_punch:reach*=1.24
		var charge=p.charge if i==next_arm else 0.
		m.position=Vector3(side*(.375-reach*.235+.046*charge),-.316+reach*.151+.052*charge+.019*side*sin(wave)*run+.006*sin(elapsed*2.),-.511-reach*.25+charge*.085)
		m.rotation=Vector3(.24+reach*.18,side*.24,-side*(.28+charge*.52))
