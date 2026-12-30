extends Node3D
# Réplique visuelle locale, sans collision ni autorité de combat. Seules les
# confirmations d'impact du simulateur déclenchent les étincelles et les sons.
const Actor=preload("res://art/actor.gd")
const Pose=preload("res://art/barrage_pose.gd")
const S=preload("res://sim/spells.gd")
const PHANTOM=preload("res://art/barrage.gdshader")
const GOLD=Color("ffb747")
const SKY=Color("9ad4ff")
const LIGHT=Color("fffce0")
const END=1.60
const ECHO_SCALE:=1.4
const CRI=preload("res://art/audio/barrage_ora.ogg")
const DEPART_CRI:=.05
var cri:=AudioStreamPlayer3D.new()
var cri_lance:=false
var age:=0.
var actor=Actor.new()
var caster_id:int
var materials:Array[ShaderMaterial]=[]
var gloves:Array[MeshInstance3D]=[]
var tip=Vector3.ZERO
var contact_time:=-1.
var out:=false
var marks=ImmediateMesh.new()
var last_swing:=-1
var target_id:=0

func summon(skin:int,who:int):
	caster_id=who
	# Une source par invocation. Le double porte son cri même si ses coups ratent.
	add_child(cri)
	cri.stream=CRI
	cri.unit_size=9.
	cri.max_distance=38.
	cri.volume_db=-1.
	add_child(actor)
	actor.build(skin)
	var surface:MeshInstance3D=actor.rig.surface
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in surface.mesh.get_surface_count():
		var origin=surface.get_active_material(i)
		var tex
		if origin is BaseMaterial3D:tex=origin.albedo_texture
		elif skin==Actor.POLLY and origin is ShaderMaterial:tex=origin.get_shader_parameter("atlas")
		var mat=ShaderMaterial.new()
		mat.shader=PHANTOM
		if tex:
			mat.set_shader_parameter("atlas",tex)
			mat.set_shader_parameter("textured",true)
		surface.set_surface_override_material(i,mat)
		materials.append(mat)
	for i in 6:
		var hand=Actor.hand(self,1 if i%2==0 else -1,skin)
		var ink=ShaderMaterial.new()
		ink.shader=PHANTOM
		ink.set_shader_parameter("glove",true)
		hand.material_override=ink
		gloves.append(hand)
		hand.hide()
	var streaks=MeshInstance3D.new()
	streaks.mesh=marks
	var glow=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo=true
	glow.cull_mode=BaseMaterial3D.CULL_DISABLED
	glow.render_priority=2
	streaks.material_override=glow
	streaks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streaks)
	actor.hide()

func vertex(v:Vector3,c:Color):
	marks.surface_set_color(c)
	marks.surface_add_vertex(v)

func slash(a:Vector3,b:Vector3,across:Vector3,col:Color,alpha:float):
	vertex(a-across,Color(col,alpha))
	vertex(a+across,Color(LIGHT,alpha))
	vertex(b,Color(col,.02))

func contact(e,world):
	tip=e.b+e.a.direction_to(e.b)*.205
	contact_time=age
	target_id=e.target
	var axis=e.a.direction_to(e.b)
	var strong=e.value>S.BARRAGE_DIRECTS
	var fx=world.fx
	var pitch=.98+.085*(int(e.value)%4)
	fx.cue(tip,"direct_"+str(1+int(e.value)%3),-2. if strong else -9.,.73 if strong else pitch)
	fx.emit_at(e.b,fx.sound(16),-3. if strong else -13.,.73 if strong else pitch)
	if strong:
		fx.ring(tip,1.9,LIGHT,axis,.245)
		fx.ring(tip,1.65,GOLD,axis,.26,0,.052)
		fx.ring(tip,2.1,GOLD,Vector3.UP,.27)
		fx.burst(tip,GOLD,27,1.66)
		world.city.wind.disturb(tip,1.48)
	elif int(e.value)%3==1:
		fx.ring(tip,.46,LIGHT,axis,.125)
	if world.game.mine in [e.id,e.target]:
		world.kick=maxf(world.kick,.7 if strong else .11)

func advance(world,p,dt:float):
	var caster=world.actors[caster_id]
	var up:Vector3=caster.basis.y
	var eye:Vector3=caster.position+up*(.92 if p.crouch else 1.62)
	var forward:Vector3=-Basis.from_euler(Vector3(p.pitch,p.yaw,0.)).z
	var side:Vector3=caster.basis.x
	var end=eye+forward*S.RANGE[S.BARRAGE]
	var ray=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,end,1))
	if !ray.is_empty():end=ray.position
	if target_id!=0 and age-contact_time<.145:
		end=tip
	var distance=eye.distance_to(end)
	var launch=smoothstep(.00,.158,age)
	var vanish=smoothstep(1.34,1.56,age)
	var weight=launch*(1.-vanish)
	var finish=smoothstep(1.205,1.3,age)*(1.-vanish)
	var behind=clampf(distance-1.10*ECHO_SCALE,.28,2.49)
	var lead=lerpf(.18,behind,launch)+finish*.18
	var offset=side*(-.58+.12*finish)*weight
	var chest=eye+forward*lead+offset+up*(.34+.045*sin(age*12.)-.12*finish)
	cri.position=chest
	if out:
		if cri.playing:
			cri.volume_db-=dt*900.
			if cri.volume_db < -45.:cri.stop()
	elif not cri_lance and age>=DEPART_CRI:
		cri_lance=true
		cri.play(age-DEPART_CRI)
	actor.position=chest-up*1.35*ECHO_SCALE
	actor.basis=caster.basis*Basis(Vector3.UP,-.22*weight)*ECHO_SCALE
	actor.preview("Idle_Loop",0.)
	Pose.rush(actor,age)
	actor.visible=weight>.01 and distance>.42
	for mat in materials:mat.set_shader_parameter("opacity",weight*.83)
	Pose.command(caster,-1. if out else age)
	# Poings décalés d'une fraction de période et sillages rabattus sur le
	# contact. Le double suit le viseur et ne choisit jamais une cible.
	marks.clear_surfaces()
	for glove in gloves:glove.hide()
	var visible_arc=actor.visible and age>.089 and age<1.46 and not out
	if visible_arc:
		var aim=chest.direction_to(end)
		var across=aim.cross(up).normalized()
		if across.length_squared()<.01:across=side
		var vertical=across.cross(aim).normalized()
		marks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 6:
			var sign_arm=1 if i%2==0 else -1
			var start=Pose.shoulder(actor,1 if i%2==0 else 0)
			var time=(age-S.BARRAGE_DELAY)/S.BARRAGE_INTERVAL
			var cycle=fposmod((time-float(i%2))*.5+floori(i*.5)*.337+.5,1.)
			var strike=1.-absf(cycle*2.-1.)
			var power=smoothstep(.07,.96,strike)
			var recoil=smoothstep(1.14,1.212,age)
			var strength=(1.-recoil)+float(i==0)*finish
			var alpha=(.48+power*.43)*weight*strength
			var dir=across*(.09*sign_arm)+vertical*(.3-i*.117)
			var split=across*(.16+.105*(i%3))*sign_arm
			var dest=end+dir*(1.-finish)
			var from=start+aim*.32+split+vertical*(.41-i*.16)
			var at=from.lerp(dest,.24+power*.76)
			at+=split*sin(PI*power)
			at=at.lerp(dest,finish)
			var glove=gloves[i]
			glove.visible=alpha>.018
			if glove.visible:
				var norm=start.direction_to(at)
				var axis=Basis(Quaternion(Vector3.FORWARD,norm))*Basis(Vector3.FORWARD,sign_arm*(.31+.3*cycle))
				var scale_f=ECHO_SCALE*(.76+.35*power+.47*finish)*(.9+.1*weight)
				glove.transform=Transform3D(axis.scaled(Vector3.ONE*scale_f),at)
				glove.material_override.set_shader_parameter("opacity",alpha)
			var tail=start.lerp(from,.53)
			var width=vertical*.089*ECHO_SCALE
			slash(at,tail,width,SKY,alpha*.67)
			for j in 3:
				var shift=vertical*(j-1)*.059
				slash(at+shift,tail+shift-aim*.13*j,vertical*.013,LIGHT if j==2 else GOLD,alpha*.88)
		# Étoiles, traits d'impact et copeaux à l'intérieur de la zone touchée.
		var flash=age-contact_time
		if flash<.14:
			var radius=1.67 if age>=1.29 else .84
			var facing=tip.direction_to(world.get_viewport().get_camera_3d().position)
			var edge=facing.cross(up).normalized()
			for i in 16:
				var radial=edge.rotated(facing,TAU*i/16.+contact_time*24.)
				var far=(.39+.61*absf(sin(i*47.+contact_time*12.)))*radius
				var inner=tip+facing*.13+radial*flash*far*2.
				slash(inner,tip+radial*far*(.75+flash*4.),radial.cross(facing)*(.034 if i%3 else .084),LIGHT if i%3 else GOLD,1.-flash/.14)
		marks.surface_end()
	var index=clampi(floori((age-.132)/S.BARRAGE_INTERVAL),-1,11)
	if age>1.21:index=12
	if index!=last_swing and !out:
		last_swing=index
		if index%2==0:world.fx.cue(chest,"cloth_1",-16.,1.61 if index<12 else .88)
	age+=dt
