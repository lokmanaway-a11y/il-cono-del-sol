extends Node3D
const CelestialWave=preload("res://art/celestial_wave.gd")
const G=preload("res://art/geometry.gd")
const P=preload("res://art/powers.gd")
const S=preload("res://sim/spells.gd")
const BANK=preload("res://art/reserve.res")
const COMBAT_BUS := &"Combat"
const AMBIENT_VOICE_LIMIT := 15
const VOICE_LIMIT := 22
const CUE_PRIORITY := {"rika_eveil": 3, "rika_griffe": 1, "rika_impact": 3,
	"poing_charge": 3, "sort_impact": 2, "parkour_propulsion": 0, "cloth_belt": 0}
const CUE_INTERVAL_MS := {"sort_impact": 50, "poing_charge": 30, "rika_griffe": 32, "rika_impact": 35}
var rng=RandomNumberGenerator.new()
const Astre=preload("res://art/astre.gd")
var astres:Dictionary={}
var voices: Dictionary = {}
var recent_cues: Dictionary = {}

func _ready():
	rng.seed=12135
	CelestialWave.prepare()
	Astre.prepare()
	if AudioServer.get_bus_index(COMBAT_BUS) < 0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, COMBAT_BUS)
		AudioServer.set_bus_send(index,&"Effets")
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
# Banque préparée hors partie par tools/bake_impacts.gd.
static var _pcm:Dictionary=preload("res://art/sons_brefs.res").get_meta("clips")
var clips=_pcm.duplicate()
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
	if id==S.CELESTIAL:
		cue(p,"space_trash_1",vol-4.,.58)
		cue(p,"parkour_propulsion",vol-6.,.74)
		emit_at(p,sound(2),vol-3.,.69,.025,12.,2)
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
	if stream is AudioStreamOggVorbis:
		stream = _pcm.get(stream.resource_path.get_file().get_basename(),stream)
	player.stream=stream
	player.volume_db=vol
	player.max_db = -3.0
	player.max_distance=42
	player.unit_size=unit_size
	player.pitch_scale=pitch*randf_range(1.-variation,1.+variation)
	voices[player] = priority
	player.finished.connect(_release_sound.bind(player))
	player.play()
	return player

func _release_sound(player: AudioStreamPlayer3D) -> void:
	voices.erase(player)
	player.stop()
	player.queue_free()

static var hoop:TorusMesh
static var ring_colors:Dictionary={}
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
	if not ring_colors.has(col):
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=col
		ring_colors[col]=mat
	m.material_override=ring_colors[col]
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

# Les rayons partagent une primitive. Chaque impact fournit uniquement
# ses transformations et ses couleurs, sans rebâtir les triangles.
static var rod:BoxMesh

func rods(count:int)->MultiMeshInstance3D:
	if not rod:
		rod=BoxMesh.new()
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		rod.material=mat
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=rod
	batch.instance_count=count
	var rays=MultiMeshInstance3D.new()
	rays.multimesh=batch
	rays.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rays)
	return rays

static func segment(batch:MultiMesh,index:int,a:Vector3,b:Vector3,width:float,tint:Color):
	var axis=b-a
	var rot=Basis(Quaternion(Vector3.UP,axis.normalized())) if axis.length_squared()>.000001 else Basis()
	var size=Vector3(width,axis.length(),width)
	batch.set_instance_transform(index,Transform3D(rot.scaled_local(size),(a+b)*.5))
	batch.set_instance_color(index,tint)

func burst(point,color,count,radius,reverse=false):
	var rays=rods(count)
	for i in count:
		var d=Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()
		var p=d*randf_range(.25,1.)
		segment(rays.multimesh,i,p,p+d*randf_range(.08,.38),.017,Color("fffddb") if i%3==0 else color)
	rays.position=point
	rays.scale=Vector3.ONE*(radius if reverse else .05)
	var tw=rays.create_tween()
	tw.tween_property(rays,"scale",Vector3.ONE*(.03 if reverse else radius),.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(rays.queue_free)

func bolt(a,b,color,ragged,width:=1.):
	var beam=rods(39 if ragged else 1)
	if ragged:
		for n in 3:
			var last=a
			for i in range(1,14):
				var p=a.lerp(b,i/13.)
				if i!=13:p+=Vector3(randf_range(-.34,.34),randf_range(-.25,.25),randf_range(-.34,.34))
				segment(beam.multimesh,n*13+i-1,last,p,(.041 if !n else .016)*width,color if n!=1 else Color.WHITE)
				last=p
	else:segment(beam.multimesh,0,a,b,.041*width,color)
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

func _astre(e):
	var orb=astres.get(e.id)
	if e.kind=="cast":
		if is_instance_valid(orb):orb.queue_free()
		orb=Astre.new()
		astres[e.id]=orb
		add_child(orb)
		orb.setup(e.a,e.b,e.value)
		emit_at(e.a,preload("res://art/audio/astre_attraction.ogg"),-5.,1.,0.,12.,2)
	elif e.kind=="impact":
		if is_instance_valid(orb):orb.explode()
		astres.erase(e.id)
		burst(e.b,Color("ffd08d"),36,4.6)
		for j in 3:ring(e.b,4.5+2.35*j,Color("ffdaa2"),Vector3.UP,.27+j*.055,0,.026*j)
	elif e.kind=="miss":
		if is_instance_valid(orb):orb.queue_free()
		astres.erase(e.id)
		burst(e.b,Color("f8c892"),12,.7)

func effect(e):
	if e.spell==S.RASENGAN and e.kind in ["cast","hit","punch","impact"]:
		_rasengan_event(e)
		return
	if e.spell==S.ASTRE and e.kind in ["cast","impact","miss"]:
		_astre(e)
		return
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
					var heavy:bool=e.value>=26.
					var sample=preload("res://art/audio/contact_2.ogg") if heavy else preload("res://art/audio/contact_1.ogg")
					emit_at(contact,sample,-11. if heavy else -13.,.92 if heavy else 1.,.04,9.,3)
				elif e.spell not in [13, 15, S.TUSK, S.ASTRE]:
					cue(p, "sort_impact", -9.0 if e.spell >= 0 else -12.0)
			else:burst(p,Color("92bfff"),7,.45)
		"punch":
			cue(e.a,"cloth_1",-16. if e.value>=.62 else -20.,1.17)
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
				return
			if id in [2,S.CELESTIAL] and e.msg=="Plaqué au mur":
				cue(p,"poing_charge",-3.5,.84)
				burst(p,col,32,1.7)
				for k in 3:ring(p,1.12+k*.34,col if k!=1 else Color("ffdda6"),axis,.27,0,.048*k)
				return
			if id==S.CELESTIAL:
				if e.kind=="cast":
					var front=CelestialWave.new()
					add_child(front)
					front.position=e.a
					play_at(e.a,id)
					burst(e.a,col,34,2.25)
					Efx.shockwave(self,e.a,Vector3.UP,2.7,Color("ffdbad"))
				else:
					ring(p,.86,Color("fff1c8"),axis,.14)
					burst(p,col,12,.69)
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
				infinite_space(p,S.ULT_RADIUS[1])
				return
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
				11,12,14:
					var r=S.ULT_RADIUS[id-12] if id>=12 else 5.
					var period=[.38,.33,1.23,1.12][id-11]
					for i in (3 if id in [12,14] else 1):
						for j in 6:
							var direction=Vector3.UP.rotated(Vector3.FORWARD,j*.53)
							if id==14:direction=Vector3.UP
							ring(p+Vector3.UP*((j-2.5)*.49 if id==14 else 0.),r,col,direction,period,1,i*period+j*.025)

const Sphere=preload("res://art/infinite.gd")
var distortion:=1.

func infinite_space(center:Vector3, radius:float):
	var effect=Sphere.new()
	add_child(effect)
	effect.open(center,radius,distortion)

# Plusieurs ongles du même lanceur peuvent être en vol. Le numéro fourni
# par l’hôte rattache l’impact au projectile qui l’a réellement déclenché.
# La torsade est rigide. Même maillage et même matériau pour les cinq
# projectiles, y compris ceux des autres joueurs.
static var _nail_mesh: ArrayMesh
static var _nail_material: StandardMaterial3D

static func tusk_projectile(parent:Node3D) -> MeshInstance3D:
	if _nail_mesh:
		var instance=MeshInstance3D.new()
		instance.mesh=_nail_mesh
		instance.material_override=_nail_material
		parent.add_child(instance)
		return instance
	const CORE=Color("f4ffff")
	const ICE=Color("69dfff")
	const dir=Vector3.FORWARD
	const side=Vector3.RIGHT
	const up=Vector3.UP
	var g=G.new()
	g.taper(-dir*.33,dir*.15,.059,.009,CORE,.66)
	for j in 2:
		var previous=Vector3.ZERO
		for i in 12:
			var a=PI*j+i*.45
			var point=(side*cos(a)+up*sin(a))*(.084+i*.003)-dir*(i*.072)
			if i>0:g.bar(previous,point,.023,ICE if i<8 else Color("498ecf"))
			previous=point
	var mesh=g.finish(parent,false)
	_nail_mesh=mesh.mesh
	_nail_material=mesh.material_override
	return mesh

func tusk_event(e,muzzle:Vector3):
	const ICE=Color("69dfff")
	const CORE=Color("f4ffff")
	if e.kind=="cast":
		emit_at(e.a,preload("res://art/audio/tusk_armement.ogg"),-9.,1.,.01,8.,2)
		return
	var key=Vector3i(e.id,S.TUSK,str(e.msg).get_slice("|",0).to_int())
	if e.kind!="shot":
		stop_shot(key)
		if e.kind=="impact" or e.a.distance_to(e.b)<S.RANGE[S.TUSK]-.01:
			burst(e.b,ICE,11,.57)
			ring(e.b,.38,CORE,e.b-e.a,.135)
			emit_at(e.b,preload("res://art/audio/tusk_contact.ogg"),-13.,1.,.07,6.,2)
		return
	var dir:Vector3=e.a.direction_to(e.b)
	var start:Vector3=muzzle if muzzle.is_finite() and muzzle.distance_to(e.a)<1.9 else hand_origin(e.a,e.b)
	var side=dir.cross(Vector3.UP).normalized()
	if side.is_zero_approx():side=Vector3.RIGHT
	var up=side.cross(dir)
	var orientation=Basis(side,up,-dir)
	var mesh=tusk_projectile(self)
	mesh.basis=orientation
	shots[key]=mesh
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position=start
	var dur:float=e.a.distance_to(e.b)/e.value
	var tw=mesh.create_tween()
	# Rattraper le rayon autoritaire en deux mètres, sans dévier le tir.
	tw.tween_property(mesh,"position",e.a+dir*2.,2./e.value)
	tw.tween_property(mesh,"position",e.b,maxf(.01,dur-2./e.value))
	tw.tween_callback(stop_shot.bind(key))
	mesh.create_tween().tween_method(func(t:float):mesh.basis=Basis(dir,t)*orientation,0.,TAU*13.*dur,dur)
	ring(start+dir*.23,.21,ICE,dir,.12)
	emit_at(start,preload("res://art/audio/tusk_tir.ogg"),-8.,1.,.06,9.,2)

# Le souffle suit son propriétaire, y compris si le message d'armement
# arrive un peu avant le premier état répliqué. Aucun son de contact à vide.
var spirals:Dictionary={}

func advance_spirals(players:Dictionary,dt:float):
	if spirals.is_empty():return
	for id in spirals.keys():
		var entry=spirals[id]
		var state=players.get(id,{})
		if not is_instance_valid(entry.audio) or not voices.has(entry.audio):
			spirals.erase(id)
		elif state.get("rasengan",0.)>0.:
			entry.grace=0.
			entry.audio.position=state.pos+Vector3.UP*(.83 if state.crouch else 1.24)
		else:
			entry.grace-=dt
			if entry.grace<=0.:_end_spiral(id)

func _end_spiral(id:int):
	if spirals.has(id):
		var player=spirals[id].audio
		spirals.erase(id)
		if is_instance_valid(player) and voices.has(player):_release_sound(player)

func _rasengan_event(e):
	var blue=Color(P.COLORS[S.RASENGAN])
	match e.kind:
		"cast":
			_end_spiral(e.id)
			var sound_node=emit_at(e.a,preload("res://art/audio/rasengan_souffle.ogg"),-12.,1.,0.,6.,2)
			if sound_node:spirals[e.id]={"audio":sound_node,"grace":.35}
		"punch":
			_end_spiral(e.id)
			if e.target==0:
				ring(e.a.lerp(e.b,.46),.42,blue,e.b-e.a,.16)
				cue(e.a,"cloth_1",-16.,1.21)
		"hit":
			if e.value<=0.:return
			var contact:Vector3=e.b+Vector3.UP*.27
			var axis:Vector3=e.a.direction_to(contact)
			if axis.is_zero_approx():axis=Vector3.FORWARD
			emit_at(contact,preload("res://art/audio/rasengan_contact.ogg"),-6.,1.,.015,10.,3)
			# Trois filets hélicoïdaux se déploient dans l’axe du direct.
			var coil=rods(3*18)
			coil.position=contact
			coil.basis=Basis(Quaternion(Vector3.BACK,axis))
			for j in 3:
				var prior=Vector3.ZERO
				for i in range(1,19):
					var t=i/18.
					var angle=TAU*(j/3.+t*.88)
					var tip=Vector3(.80*t*cos(angle),.80*t*sin(angle),t*1.12)
					segment(coil.multimesh,j*18+i-1,prior,tip,.029*(1.-t*.82),Color("e2ffff") if j==0 else blue)
					prior=tip
			var alignment=coil.basis
			coil.scale=Vector3.ONE*.15
			var tw=coil.create_tween()
			tw.tween_method(func(t:float):
				var size=Vector3.ONE.lerp(Vector3(1.,1.,1.45),t)*lerpf(.15,1.,1.-(1.-t)*(1.-t))
				coil.basis=alignment*Basis(Vector3.BACK,t*PI)*Basis.from_scale(size)
				,0.,1.,.17)
			tw.tween_callback(coil.queue_free)
			burst(contact,blue,24,1.08)
			ring(contact,.81,Color("d9ffff"),axis,.14)
			ring(contact+axis*.44,1.05,blue,axis,.18,0,.035)
		"impact":
			if e.msg=="Plaqué au mur":
				burst(e.b,blue,18,1.34)
				ring(e.b,.92,blue,e.b-e.a,.23)
				cue(e.b,"poing_charge",-8.,.85)
