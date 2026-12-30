extends Node3D
const G=preload("res://art/geometry.gd")
const P=preload("res://art/powers.gd")
const S=preload("res://sim/spells.gd")
const BANK=preload("res://art/reserve.res")
const COMBAT_BUS := &"Combat"
const AMBIENT_VOICE_LIMIT := 15
const VOICE_LIMIT := 22
const CUE_PRIORITY := {"rika_bague": 2, "rika_eveil": 3, "rika_griffe": 1, "rika_impact": 3,
	"poing_charge": 3, "sort_impact": 2, "parkour_propulsion": 0, "cloth_belt": 0}
const CUE_INTERVAL_MS := {"sort_impact": 50, "poing_charge": 30, "rika_griffe": 32, "rika_impact": 35}
var rng=RandomNumberGenerator.new()
var voices: Dictionary = {}
var recent_cues: Dictionary = {}

func _ready():
	rng.seed=12135
	if AudioServer.get_bus_index(COMBAT_BUS) < 0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, COMBAT_BUS)
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -4.5
		limiter.release = 0.06
		AudioServer.add_bus_effect(index, limiter)

func sound(id):
	return BANK.voices[id]

# Compilation hors jeu des transitoires et balayages de fréquence.
func synthesize(id):
	var frequency=[820,2200,124,610,407,88,344,126,1010,1610,540,95,162,69,758,164,92,58,385,68][id]
	var len_s=[.37,.32,.4,.32,.58,.54,.49,.3,.38,.32,.47,.59,.78,1.34,1.05,.15,.19,.56,.58,.085][id]
	var total=int(len_s*22050)
	var data=PackedByteArray()
	data.resize(total*2)
	var ph=0.
	var noise=0.
	for i in total:
		var t=float(i)/total
		var modulate_f=(.16+1.6*t*t) if id in [0,4,6,11,13,18] else (1.3-t)
		if id in [3,10,12,14]:modulate_f+=.33*sin(t*21.)
		ph+=frequency*TAU*modulate_f/22050
		noise=lerpf(noise,rng.randf_range(-1,1),.16 if id!=1 else .9)
		var pulse=.62+.38*cos(t*36) if id in [1,8,10,14,18] else 1.
		var sample=(sin(ph)*.39+sin(ph*1.52)*.17+noise*(1.9 if id in [0,1,2,12,15,16,19] else .74))*pulse
		sample*=minf(1.,t*80)*pow(1.-t,1.65)
		data.encode_s16(i*2,int(clampf(sample,-1,1)*29800))
	var audio=AudioStreamWAV.new()
	audio.format=AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate=22050
	audio.data=data
	return audio

# Une couche enregistrée par sort, en complément de sa signature synthétique.
const LAYERS=["phase_jump_4","zap_1","space_trash_1","phase_jump_1","phaser_down_3","low_down","phaser_up_2","metal_latch","phaser_down_1","draw_knife_2","power_up_5","power_up_9","space_trash_4","zap_2","bong_001","knife_slice","chop","book_close","metal_click"]
const STEPS=["footstep_0","footstep_1","footstep_3","footstep_5","footstep_8"]
var clips={}
func cue(p: Vector3, name_id: String, vol: float, pitch := 1.0):
	if CUE_INTERVAL_MS.has(name_id):
		var now := Time.get_ticks_msec()
		var previous: Dictionary = recent_cues.get(name_id, {})
		if not previous.is_empty() and now - previous.at < CUE_INTERVAL_MS[name_id] and p.distance_squared_to(previous.position) < 0.64:
			return
		recent_cues[name_id] = {"at": now, "position": p}
	if not clips.has(name_id):
		clips[name_id] = load("res://art/audio/" + name_id + ".ogg")
	var priority: int = CUE_PRIORITY.get(name_id, 0 if name_id in STEPS else 1)
	emit_at(p, clips[name_id], vol, pitch, .06, 8.0, priority)

func play_at(p,id,vol=0.):
	if id==0:
		emit_at(p,preload("res://art/audio/effacement.ogg"),vol-1.,1.)
		return
	if id in [6,7,10]:
		var cast={6:"renversement",7:"ancrage",10:"apparition"}[id]
		cue(p,cast,vol-3.)
		emit_at(p,sound(id),vol-12.,1.)
		return
	if id==19:
		cue(p,STEPS.pick_random(),vol+5.)
		return
	if id<0 or id>=LAYERS.size():return
	cue(p,LAYERS[id],vol-7.,.74 if id in [2,5,11,12,13,16,17] else 1.)
	emit_at(p,sound(id),vol-4.,1.)

func emit_at(p: Vector3, stream: AudioStream, vol: float, pitch: float, variation := .06, unit_size := 8.0, priority := 1):
	if stream == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and (global_transform * p).distance_squared_to(camera.global_position) > 42.0 ** 2:
		return
	priority = maxi(priority, 2 if unit_size >= 12.0 else 0)
	if priority == 0 and voices.size() >= AMBIENT_VOICE_LIMIT:
		return
	if voices.size() >= VOICE_LIMIT:
		var replaced: AudioStreamPlayer3D
		var lowest := priority
		for playing: AudioStreamPlayer3D in voices:
			if voices[playing] < lowest:
				replaced = playing
				lowest = voices[playing]
		if replaced == null:
			return
		_release_sound(replaced)
	var player := AudioStreamPlayer3D.new()
	player.bus = COMBAT_BUS
	add_child(player)
	player.position=p
	player.stream=stream
	player.volume_db=vol
	player.max_db = -3.0
	player.max_distance=42
	player.unit_size=unit_size
	player.pitch_scale=pitch*randf_range(1.-variation,1.+variation)
	voices[player] = priority
	player.finished.connect(_release_sound.bind(player))
	player.play()

func _release_sound(player: AudioStreamPlayer3D) -> void:
	voices.erase(player)
	player.stop()
	player.queue_free()

static var hoop:TorusMesh
static func make_hoop():
	var torus=TorusMesh.new()
	torus.rings=46
	torus.ring_segments=4
	torus.inner_radius=.966
	torus.outer_radius=1.
	return torus

func ring(p,r,col,axis,duration,mode=0,delay=0.):
	var m=MeshInstance3D.new()
	if not hoop:hoop=make_hoop()
	m.mesh=hoop
	m.material_override=StandardMaterial3D.new()
	m.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override.albedo_color=col
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position=p
	m.basis=Basis(Quaternion(Vector3.UP,axis.normalized())) if axis.length_squared()>.001 else Basis()
	m.scale=Vector3.ONE*r*(1. if mode else .04)
	m.visible=delay==0.
	var tween=m.create_tween()
	if delay:
		tween.tween_interval(delay)
		tween.tween_callback(m.show)
	tween.tween_property(m,"scale",Vector3.ONE*(.03 if mode==1 else r),duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(m.queue_free)

func burst(point,color,count,radius,reverse=false):
	var g=G.new()
	for i in count:
		var d=Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()
		var p=d*randf_range(.25,1.)
		g.bar(p,p+d*randf_range(.08,.38),.017,Color("fffddb") if i%3==0 else color)
	var rays=g.finish(self,false)
	rays.position=point
	rays.scale=Vector3.ONE*(radius if reverse else .05)
	var tw=rays.create_tween()
	tw.tween_property(rays,"scale",Vector3.ONE*(.03 if reverse else radius),.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(rays.queue_free)

func bolt(a,b,color,ragged,width:=1.):
	var g=G.new()
	for n in (3 if ragged else 1):
		var last=a
		for i in range(1,14):
			var p=a.lerp(b,i/13.)
			if ragged and i!=13:p+=Vector3(randf_range(-.34,.34),randf_range(-.25,.25),randf_range(-.34,.34))
			g.bar(last,p,(.041 if !n else .016)*width,color if n!=1 else Color.WHITE)
			last=p
	var beam=g.finish(self,false)
	var tween=beam.create_tween()
	tween.tween_interval(.12)
	tween.tween_callback(beam.queue_free)

# Le serveur décide de la collision. Seul le trajet visuel est interpolé ici.
var shots={}

func hand_origin(a,b):
	var dir=(b-a).normalized()
	var side=dir.cross(Vector3.UP).normalized()
	return a+side*.26+dir*.36-Vector3.UP*.21

func stop_shot(key):
	if shots.has(key):
		shots[key].queue_free()
		shots.erase(key)

func projectile(e,col,key):
	stop_shot(key)
	var g=G.new()
	var dir=(e.b-e.a).normalized()
	var side=dir.cross(Vector3.UP).normalized()
	var up=side.cross(dir)
	var white=Color("fff9d6")
	g.bar(-dir*.26,dir*.14,.175,col)
	g.bar(-side*.19,side*.19,.043,white)
	g.bar(-up*.19,up*.19,.043,white)
	g.bar(-dir*.32,dir*.19,.121,white)
	for j in 6:
		var arm=side*cos(TAU*j/6.)+up*sin(TAU*j/6.)
		g.bar(arm*.09-dir*.09,arm*.16-dir*(.46+.47*(j%2)),.037,col)
		g.bar(arm*.09-dir*.09,dir*.122,.028,white)
	var mesh=g.finish(self,false)
	if S.PROJECTILE_RADIUS.has(e.spell):
		mesh.scale=Vector3.ONE*(S.PROJECTILE_RADIUS[e.spell]/.107)
	shots[key]=mesh
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position=hand_origin(e.a,e.b)
	var tw=mesh.create_tween()
	tw.tween_property(mesh,"position",e.b,e.a.distance_to(e.b)/e.value)
	tw.tween_callback(stop_shot.bind(key))
	ring(mesh.position+dir*.8,.33,col,dir,.16)
	play_at(e.a,e.spell)

const Rift=preload("res://art/rift.gd")
func tear(e, col: Color):
	var pull:bool=e.msg=="Attraction"
	var start:Vector3=e.b if pull else e.a
	var end:Vector3=e.a if pull else e.b
	play_at(e.a,0)
	var rift=Rift.new()
	add_child(rift)
	rift.open(start,end)
	burst(start,col,14,.78,true)
	var tw=rift.create_tween()
	tw.tween_interval(rift.travel)
	tw.tween_callback(burst.bind(end,col,16,.91,false))

const Efx=preload("res://art/effekseer.gd")
const Kunai=preload("res://art/kunai.gd")
var anchors={}

# Une prédiction refusée n'annule pas la balise déjà validée par l'hôte.
func kunai_effect(e):
	var key=Vector2i(e.id,16)
	if e.kind=="shot":
		Kunai.launch(self,e,key)
		return
	if e.kind=="deny":
		stop_shot(key)
		return
	if e.kind=="impact" and e.msg=="Planté":
		stop_shot(key)
		if anchors.has(e.id):anchors[e.id].queue_free()
		anchors[e.id]=Kunai.plant(self,e)
		return
	var warp=e.kind=="cast" and e.msg=="Hiraishin"
	if not warp and e.kind!="miss" and not (e.kind=="impact" and e.msg=="Chute"):return
	var rotation=Basis(Vector3.RIGHT,-1.2)
	var point:Vector3=e.a if warp else e.b
	if anchors.has(e.id) and e.kind!="miss":
		var anchor=anchors[e.id]
		rotation=anchor.basis
		if not warp:point-=rotation.y*.30
		anchor.queue_free()
		anchors.erase(e.id)
	else:
		stop_shot(key)
	if warp:Kunai.warp(self,e.a,e.b)
	Kunai.drop(self,point,rotation)

func effect(e):
	var id=e.spell
	if id==16:
		kunai_effect(e)
		return
	var col=Color(P.COLORS[id]) if id>=0 else Color("ffdca1")
	var p=e.b
	var axis=e.b-e.a
	var key=Vector2i(e.id,id)
	if id==0 and e.kind=="cast" and e.msg in ["Attraction","Effacement aérien"]:
		tear(e,col)
		return
	if e.kind in ["cast","miss"] and id==2:
		Efx.shockwave(self,e.a.lerp(p,.56),axis,2.1,Color("ffb377"))
	if e.kind in ["miss","impact"]:stop_shot(key)
	match e.kind:
		"shot":projectile(e,col,key)
		"miss":
			if S.SPEED[id]<=0.:
				play_at(e.a,id)
				if id==2:
					for i in 5:ring(e.a.lerp(p,(i+1)*.2),1.2+i*.68,col,axis,.26,0,i*.04)
				else:bolt(hand_origin(e.a,p),p,col,id==1)
				if id in [0,3]:
					for i in 5:ring(e.a.lerp(p,(i+1)/5.),.87,col,axis,.22,1,i*.024)
			burst(p,col,9,.58)
			ring(p,.44,col,axis,.19)
		"hit":
			if e.value>0:
				burst(p,col,17,.92)
				if e.msg=="Coup de poing":
					var contact=p+Vector3.UP*.33
					ring(contact,.65,col,axis,.105)
					ring(contact,.88,Color("ff6336"),axis,.16,0,.026)
					if e.value >= 26.0:
						cue(contact, "poing_charge", -4.5)
					else:
						play_at(p, 16, -6.0)
						cue(contact, "book_close", -9.0, 1.04)
				elif e.spell not in [13, 15]:
					cue(p, "sort_impact", -9.0 if e.spell >= 0 else -12.0)
			else:burst(p,Color("92bfff"),7,.45)
		"punch":
			play_at(e.a,15,-9.0 if e.value >= .62 else -5.0)
			if e.value>=.62:Efx.shockwave(self,p,axis,.6+e.value*.44,Color("ffc169"))
		"kill":
			play_at(p,17)
			burst(p+Vector3.UP,Color("ff3936"),32,1.7)
		"cast","impact":
			if id<0:
				burst(p+Vector3.UP,Color("ffffdb"),13,1.3,true)
				return
			if id==15:
				var guardian=preload("res://art/palms.gd").new()
				add_child(guardian)
				guardian.summon(e.a,p,e.value)
				cue(e.a,"bong_001",-5.,.61)
				cue(e.a,"apparition",-8.,1.64)
				return
			if id==5 and e.msg=="Plaqué au sol":
				play_at(p,17,-3)
				burst(p+Vector3.UP*.15,col,38,1.8)
				for k in 3:ring(p+Vector3.UP*.07,1.8+k*.24,col,Vector3.UP,.24,0,.065*k)
				return
			if id==4:
				play_at(e.a,id)
				burst(e.a,col,16,.91)
				for k in 4:ring(p-Vector3.UP*.85,1.18,col,Vector3.UP,.38,1,.28+k*.09)
				return
			if id==13:
				# Le son accompagne le centre du champ. La fin de l’aspiration
				# coïncide avec l’expulsion à 1,22 s, sans variation de hauteur.
				emit_at(p,preload("res://art/audio/sphere_infini.ogg"),0.,1.,0.,14.)
			elif e.kind=="cast":play_at(e.a,id)
			else:cue(p, "sort_impact", -9.0 if e.target != 0 else -13.0)
			burst(p,col,22 if id<12 else 50,1.15 if id<12 else 4.2,id in [0,4,11,13])
			match id:
				0,3,4:
					bolt(hand_origin(e.a,p),p,col,false)
					for i in 6:ring(e.a.lerp(p,(i+1)/6.),1.3,col,axis,.25,1,(5-i if id==0 else i)*.025)
				5,6:
					var d=Vector3.UP*(1. if id==6 else -1.)
					for i in 7:
						var v=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7.)
						var start=p+v*.74-d
						bolt(start,start+d*2.7,col,false,2.4 if id==5 else 1.)
						ring(p+d*(i*.5-.9),1.2,col,d,.23,1 if id==5 else 0,i*.027)
				1,7,8,9:
					if id!=8:bolt(hand_origin(e.a,p),p,col,id==1)
					for i in 3:
						ring(p+Vector3.UP*(i-1)*.52,.88,col,Vector3.UP,.38,1 if id==8 else 0,i*.05)
					if id==1:bolt(p+Vector3.UP*5,p,col,true)
				2:
					for i in 5:ring(e.a.lerp(p,(i+1)*.2),1.2+i*.68,col,axis,.26,0,i*.04)
				10:ring(p+Vector3.UP,.94,col,axis,.4)
				13:infinite_space(p,S.ULT_RADIUS[1])
				11,12,14:
					var r=S.ULT_RADIUS[id-12] if id>=12 else 5.
					var period=[.38,.33,1.23,1.12][id-11]
					for i in (3 if id in [12,14] else 1):
						for j in 6:
							var direction=Vector3.UP.rotated(Vector3.FORWARD,j*.53)
							if id==14:direction=Vector3.UP
							ring(p+Vector3.UP*((j-2.5)*.49 if id==14 else 0.),r,col,direction,period,1,i*period+j*.025)

# L’aspiration dure 1,22 s côté serveur. Les débris suivent des spirales
# inclinées dans l’espace et l’anneau s’ouvre au moment de l’expulsion.
func infinite_space(center:Vector3, radius:float):
	var disk=MeshInstance3D.new()
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE*radius*2.1
	disk.mesh=quad
	disk.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material=ShaderMaterial.new()
	material.shader=preload("res://art/infinite.gdshader")
	disk.material_override=material
	add_child(disk)
	disk.position=center
	var sequence=disk.create_tween()
	sequence.tween_method(func(t): material.set_shader_parameter("age",t),0.,1.54,1.54)
	sequence.tween_callback(disk.queue_free)
	var streaks=MultiMeshInstance3D.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	var shard=BoxMesh.new()
	var glow=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color("d4edff")
	shard.material=glow
	batch.mesh=shard
	batch.instance_count=76
	streaks.multimesh=batch
	streaks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streaks)
	streaks.position=center
	var spin=streaks.create_tween()
	spin.tween_method(func(t:float):
		for i in batch.instance_count:
			var a=i*2.39+t*(3.+i%4)
			var r=radius*(.21+.91*fposmod(i*.347-t*1.1,1.))
			var tilt=Basis(Vector3.RIGHT,1.47+.63*sin(i*1.52))
			var turn=tilt*Basis(Vector3.UP,a)
			var scale3=Vector3(.022,.02,.08+.14*(i%3))*sin(PI*t*.81)
			batch.set_instance_transform(i,Transform3D(turn.scaled_local(scale3),turn.x*r)),0.,1.22,1.22)
	spin.tween_callback(streaks.queue_free)
	for i in 3:
		ring(center,radius,Color("d4f4ff"),Vector3.UP.rotated(Vector3.RIGHT,i*1.02),.3,0,1.21)
