extends Node
const Session=preload("res://net/session.gd")
const Voice=preload("res://voice/voice.gd")
const Arena=preload("res://world/arena.gd")
const Simulation=preload("res://sim/sim.gd")
const Powers=preload("res://art/powers.gd")
const Interface=preload("res://ui/interface.gd")
const S=preload("res://sim/spells.gd")
const DEFAULT_KIT=[0,2,4,5,13]
const PORT=7777
var prediction
var points=[]
const MATCH_SECONDS=360.
var survival=preload("res://sim/survie.gd").new()

func last_standing()->bool:return not solo and net.one_life
func duration()->float:return survival.DURATION if last_standing() else MATCH_SECONDS

func new_round():
	if not playing or not last_standing() or net.phase!="game":return
	if net.round_over:
		arena.fx.cue(arena.camera.position,"bong_001",-6.,.84)
		return
	if net.round_no==survival.number:return
	survival.begin(net.match_seed,net.round_no)
	remaining=duration()+survival.INTRO
	tick=0
	aim=Vector2.ZERO
	state={}
	personal={}
	cast=-1
	jump=false
	dash=false
	fist_held=false
	fist_tap=false
	feed.clear()
	damage_numbers.clear()
	series.clear()
	marker=0.
	flash=0.
	taken_end=0
	result_end=0
	focus_end=0
	word=""
	arena.reset_round()
	if prediction:
		remove_child(prediction)
		prediction.queue_free()
		_setup_prediction()

func _setup_prediction():
	prediction=preload("res://net/prediction.gd").new()
	add_child(prediction)
	prediction.setup(mine)

var net=Session.new()
var voice=Voice.new()
var ui=Interface.new()
var dances=preload("res://art/dance_director.gd").new()
var arena
var sim
var screen="title"
var previous="title"
var solo=false
var playing=false
var mine=1
var kit=DEFAULT_KIT.duplicate()
var binding_voice:=false
var cfg={"ptt":int(KEY_V),"dance_gain":.25,"bgm":.65,"sfx":.80,"music":true,"ink":true,"skin":0,"nick":"Corbeau","azerty":true,"speed":.45,"shake":.68,"shadow":true,"volume":.75,"sens":.65,"voice":2,"chat":false,"talk":true,"device":"Default","third":true,"fullscreen":false}
var address="127.0.0.1"
var remaining=MATCH_SECONDS
var aim=Vector2.ZERO
var state={}
var personal={}
var scores={}
var muted={}
var jump=false
var fist_held=false
var fist_tap=false
var result_line=""
var result_end=0
var result_color=Color.WHITE
var focus_id=0
var focus_end=0
var taken=""
var taken_end=0
var damage_numbers=[]
var series={}
var dash=false
var cast=-1
var tick=0
var join_error=""
var toast=""
var toast_end=0
var word=""
var word_end=0
var flash=0.
var marker=0.
var feed=[]
var selection=0

var opening:=false
var preparation=preload("res://world/preparation.gd").new()
func _exit_tree():
	preparation.close()

func _ready():
	preparation.start()
	var config=ConfigFile.new()
	if config.load("user://apercu_parkour.cfg")==OK:
		for k in cfg:
			var v=config.get_value("profil",k,cfg[k])
			if typeof(v)==typeof(cfg[k]):cfg[k]=v
		# Mise à niveau unique des anciens profils bloqués sur le maintien de V.
		if cfg.voice==1 and not config.has_section_key("profil","voice_revision"):
			cfg.voice=2
		var spells=config.get_value("profil","kit",[])
		if spells is Array and spells.size()==5:
			var seen=[]
			for i in 5:
				if spells[i] is int and spells[i] not in seen and spells[i] in (range(12)+[S.HIRAISHIN,S.BARRAGE,S.CELESTIAL,S.TUSK,S.RASENGAN] if i<4 else S.ULTIMATES):seen.append(spells[i])
			if seen.size()==5:kit=seen
	if cfg.skin not in Session.SKINS:cfg.skin=0
	cfg.voice=clampi(cfg.voice,0,2)
	if cfg.ptt==0 or cfg.ptt==KEY_ESCAPE:cfg.ptt=int(KEY_V)
	mix_levels()
	add_child(net)
	if not OS.has_feature("editor") and (OS.get_name()=="Windows" or (OS.get_name()=="Linux" and DisplayServer.get_name()!="headless")):
		net.prepare_cloud()
	add_child(voice)
	var canvas=CanvasLayer.new()
	canvas.layer=5
	add_child(canvas)
	ui.game=self
	canvas.add_child(ui)
	dances.setup(self,canvas)
	net.changed.connect(lobby_change)
	net.started.connect(func():begin(false))
	net.ended.connect(results)
	net.round_changed.connect(new_round)
	net.returned.connect(func():go("lobby"))
	net.problem.connect(func(msg):
		if screen in ["waiting","join"]:
			join_error=msg
			if screen=="waiting":go("join")
			return
		if net.phase=="idle" and screen not in ["create","join","title"]:
			dispose_match()
			go("title")
		notify(msg))
	net.dropped.connect(func(id):
		if sim!=null:sim.remove_player(id)
		if playing and net.hosting:
			var left=net.roster.keys()
			if left.size()<2 or (team_play() and left.all(func(pid):return net.teams[pid]==net.teams[1])):
				finish.call_deferred())
	net.frame.connect(receive)
	net.effect.connect(event)
	net.speech.connect(voice.receive)
	voice.packet.connect(net.send_voice)
	voice.feedback.connect(func(message):
		if screen=="settings":word=message)
	voice.recognized.connect(func(id,text):
		word=text
		word_end=Time.get_ticks_msec()+480
		if playing and screen=="game":cast=id)
	if cfg.fullscreen:DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	go("title")
func mix_levels():
	for pair in [["Musique","bgm"],["Danses","dance_gain"],["Effets","sfx"]]:
		var bus:=AudioServer.get_bus_index(pair[0])
		if bus<0:
			AudioServer.add_bus()
			bus=AudioServer.bus_count-1
			AudioServer.set_bus_name(bus,pair[0])
		var level:=clampf(cfg[pair[1]],0.,1.)
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(.001,level)))
		AudioServer.set_bus_mute(bus,level<=0. or (pair[1] in ["bgm","dance_gain"] and not cfg.music))

func ptt_name()->String:
	if cfg.ptt<0:
		return {MOUSE_BUTTON_MIDDLE:"Molette",MOUSE_BUTTON_XBUTTON1:"Souris 4",MOUSE_BUTTON_XBUTTON2:"Souris 5"}.get(-cfg.ptt,"Souris")
	return OS.get_keycode_string(cfg.ptt)

func ptt_held()->bool:
	if binding_voice or screen not in ["game","settings"]:return false
	return Input.is_mouse_button_pressed(-cfg.ptt) if cfg.ptt<0 else Input.is_key_pressed(cfg.ptt)

func bind_voice(event):
	# Capturer avant les commandes du menu, y compris les raccourcis clavier.
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode!=KEY_ESCAPE and event.keycode!=KEY_NONE:cfg.ptt=int(event.keycode)
		binding_voice=false
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]:
		cfg.ptt=-int(event.button_index)
		binding_voice=false
	if not binding_voice:save()

func save():
	var file=ConfigFile.new()
	for k in cfg:file.set_value("profil",k,cfg[k])
	file.set_value("profil","kit",kit)
	file.set_value("profil","voice_revision",2)
	file.save("user://apercu_parkour.cfg")

func notify(msg):
	toast=msg
	toast_end=Time.get_ticks_msec()+2450

func nick(id):
	if id<=0:return ["Kasumi","Mannequin","Hibari","Minato"][clampi(-id,0,3)]
	if solo:return cfg.nick
	return net.roster.get(id,{}).get("nick","Parti")

func skin_of(id):
	if id==-1:return 4
	if id<0:return -id
	if solo:return cfg.skin
	return net.roster.get(id,{}).get("skin",0)

# À deux joueurs identiques, le plus petit identifiant conserve la tenue
# originale. Figer les teintes au lancement évite tout changement en cas de départ.
var match_dyes={}
func lobby_dye(id:int,skin:int)->int:
	var count=0
	for other in net.roster:
		if other<id and net.roster[other].skin==skin:count+=1
	return count

func lobby_change():
	if net.phase=="lobby" and screen in ["create","join","waiting","results"]:
		go("lobby")
	elif net.phase=="idle" and screen in ["lobby","results"]:
		go("title")

func mic():
	var active=screen in ["game","settings"]
	# Le banc d’essai comprend les dix-neuf noms et ne lance aucun sort.
	var vocabulary=range(Powers.NAMES.size()) if screen=="settings" or solo else kit
	voice.configure(vocabulary,cfg.device,cfg.sens,cfg.voice==2,playing and screen=="game" and !solo and cfg.chat,active and cfg.voice>0,cfg.volume,cfg.voice>0 and screen in ["loadout","lobby","pause"])
	voice.set_transmit(cfg.talk and screen=="game")

func go(dest):
	if dest!="game":
		dances.wheel.cancel()
		if screen=="game" and playing and dances.local_active():dances.request(-1)
	if screen=="settings":
		voice.cancel_calibration()
	binding_voice=false
	screen=dest
	word=""
	word_end=0
	fist_tap=false
	fist_held=false
	jump=false
	dash=false
	cast=-1
	voice.hold(false)
	if dest!="game":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif get_window().has_focus() or DisplayServer.get_name()=="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if dest=="loadout":selection=kit[0]
	ui.show_page(dest)
	mic()

func back():
	ui.sound.stream=preload("res://art/audio/back_002.ogg")
	ui.sound.play()
	match screen:
		"game":go("pause")
		"pause":go("game")
		"gallery":go("title")
		"settings":
			save()
			go(previous)
		"loadout":go("title" if solo else "lobby")
		"waiting","lobby","results":leave()
		"create","join":go("title")

func leave():
	dispose_match()
	net.leave()
	muted.clear()
	voice.clear_peers()
	go("title")

func dispose_match():
	dances.clear()
	playing=false
	for node in [sim,arena,prediction]:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	prediction=null
	sim=null
	arena=null
	state={}
	personal={}
	voice.clear_peers()

func team_play()->bool:
	return not solo and net.team_mode

func begin(training):
	dispose_match()
	solo=training
	if solo:net.stop_preparation()
	mine=1 if solo else net.mine
	match_dyes.clear()
	if !solo:
		for id in net.roster:match_dyes[id]=lobby_dye(id,skin_of(id))
	arena=preparation.take(self)
	remaining=duration()+(0. if solo else 3.)
	if last_standing():survival.begin(net.match_seed,1)
	tick=0
	aim=Vector2.ZERO
	flash=0
	marker=0
	feed.clear()
	damage_numbers.clear()
	series.clear()
	focus_end=0
	result_end=0
	taken_end=0
	word=""
	toast=""
	points=Arena.City.SPOTS.duplicate()
	if solo:points[1]=Vector3(0,.1,3.)
	else:
		var rng=RandomNumberGenerator.new()
		rng.seed=net.match_seed
		for i in range(points.size()-1,0,-1):
			var j=rng.randi_range(0,i)
			var tmp=points[j]
			points[j]=points[i]
			points[i]=tmp
	if solo or net.hosting:
		sim=Simulation.new()
		add_child(sim)
		sim.one_life=last_standing()
		if team_play():sim.teams=net.teams.duplicate()
		sim.start({1:{}} if solo else net.roster,{1:kit} if solo else net.kits,points,Arena.City.PROPS,solo)
		sim.shutters=arena.city.shutters
		if solo:
			sim.fx.connect(event)
			sim.players[1].ult=100.
			sim.bots_active=false
		else:
			if net.bots:
				sim._add_player(-2,[0,1,2,7,13],sim.players.size())
				sim._add_player(-3,[0,2,4,8,12],sim.players.size())
			sim.fx.connect(net.send_fx)
	else:
		_setup_prediction()
	playing=true
	dances.begin()
	for id in muted:voice.mute(id,muted[id])
	go("game")

func finish():
	if !playing:return
	if solo:results(state.players)
	elif net.hosting:
		if team_play():net.update_team_scores(sim.team_scores)
		net.finish(sim.snapshot().players)

func results(data):
	scores={}
	for id in data:
		if id==-1:continue
		scores[id]={"nick":data[id].get("nick",nick(id)),"kills":data[id].kills,"deaths":data[id].deaths}
	dispose_match()
	go("results")

func receive(s,personal_data):
	if !playing:return
	state=s
	personal=personal_data
	if !solo and !net.hosting:
		remaining=s.time
		prediction.receive(s,mine,personal_data.ack)
		if s.has("walls"):arena.city.shutters.apply_masks(s.walls)

func combat_line(msg,col,duration=1100):
	result_line=msg
	result_color=col
	result_end=Time.get_ticks_msec()+duration

func event(e):
	if !playing:return
	arena.effect(e)
	var now=Time.get_ticks_msec()
	var spell=Powers.NAMES[e.spell] if e.spell>=0 else ""
	var color=Color(Powers.COLORS[e.spell]) if e.spell>=0 else Interface.W
	match e.kind:
		"deny","miss":
			if e.id!=mine:return
			if e.spell==S.RIKA and e.kind=="miss":
				combat_line("Rika disparaît · Limite atteinte" if e.msg=="Rika disparaît" else e.msg,Interface.GOLD)
			elif e.spell==S.TUSK and e.kind=="miss":return
			else:combat_line(spell+"   /   "+e.msg,Interface.GOLD)
		"warn":notify(nick(e.id)+"   /   "+spell.to_upper())
		"shot":
			if e.id==mine and e.spell!=S.TUSK:combat_line("Rika   /   6 s" if e.spell==S.RIKA else spell+"   /   En vol",color,800)
		"cast","impact":
			if e.id!=mine or e.spell<0:return
			if e.spell==S.ASTRE:
				combat_line("Astre   /   Élévation" if e.kind=="cast" else "Astre   /   Implosion",color,1000)
				return
			if e.spell==S.BARRAGE:
				if e.kind=="cast":series.clear()
				return
			if e.spell==S.RIKA:
				if e.kind=="cast":combat_line("Rika   /   Invocation",color,650)
				elif e.target!=0:
					focus_id=e.target
					focus_end=now+1000
				return
			if e.spell==16 and e.kind=="impact":
				if e.msg=="Planté":combat_line("Kunai planté",color,650)
				return
			if e.target!=0 and e.target!=mine:
				focus_id=e.target
				focus_end=now+1950
			if e.target==mine and e.spell in [0,1,3,5,6,8]:
				combat_line(spell+"   /   Renvoyé !",Interface.HOT)
			elif e.spell==0 and e.target!=0 and e.value>0:
				combat_line("Attiré   /   Frappe !",color,roundi(e.value*1000))
			elif e.spell==1 and e.target!=0 and e.value>0:
				combat_line("Paralysie   /   Étourdi",color,roundi(e.value*1000))
			elif e.spell in [2,S.CELESTIAL,S.RASENGAN] and e.msg=="Plaqué au mur":
				combat_line(spell+"   /   Plaqué au mur",color,roundi(e.value*1000))
			elif e.spell==5 and e.msg=="Plaqué au sol":
				combat_line("Gravité   /   Plaqué au sol",color,1000)
			elif e.spell==5 and e.target!=0:
				combat_line("Gravité   /   Chute forcée",color,700)
			elif e.msg=="Double dissipé":
				combat_line("Double dissipé",Interface.W)
				focus_end=0
			elif e.spell!=2 and (e.spell!=S.CELESTIAL or e.kind=="cast"):
				combat_line(spell+"   /   "+Powers.STATUS[e.spell],color)
		"hit":
			if e.value<=0:
				if e.id==mine:combat_line(e.msg,Interface.W)
				return
			var amount=str(snappedf(e.value,.1)).replace(".",",")
			if e.target==mine:
				flash=.6
				taken="−"+amount+" PV   /   "+("Astre divin" if e.spell==S.ASTRE else e.msg)
				taken_end=now+1600
			elif e.id==mine:
				marker=.24
				focus_id=e.target
				focus_end=now+1950
				# Les PV proviennent exclusivement du simulateur, après plafonnement.
				if e.spell==S.BARRAGE:
					var hits=series.get(e.target,[0.,0])
					hits[0]+=e.value
					hits[1]+=1
					series[e.target]=hits
					for entry in damage_numbers:
						if entry.size()==4 and entry[3]==e.target:damage_numbers.erase(entry);break
					damage_numbers.push_front([str(snappedf(hits[0],.1)).trim_suffix(".0").replace(".",","),"Barrage  ×%d"%hits[1],now,e.target])
				else:damage_numbers.push_front([amount,e.msg,now])
				if damage_numbers.size()>3:damage_numbers.pop_back()
		"kill":
			feed.push_front([nick(e.id)+"   ×   "+nick(e.target),Time.get_ticks_msec()+3800])
			if feed.size()>4:feed.pop_back()

func _input(e):
	if opening:return
	if screen=="game" and playing and dances.wheel.consume(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_ESCAPE:
			back()
			get_viewport().set_input_as_handled()
			return
		if e.keycode==KEY_F8:
			cfg.music=not cfg.music
			mix_levels()
			save()
			notify("Musique activée" if cfg.music else "Musique coupée")
			return
		if e.keycode==KEY_F11:
			cfg.fullscreen=!cfg.fullscreen
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if cfg.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
			save()
	if screen!="game":return
	if last_standing() and e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_SPACE and survival.watching!=0:
		survival.follow(self,state.players,true)
		return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		fist_held=e.pressed
		if e.pressed:fist_tap=true
	if e is InputEventMouseMotion:
		aim-=e.relative*(.00045+cfg.speed*.0038)*(.62 if aiming() else 1.)
		aim.x=wrapf(aim.x,-PI,PI)
		aim.y=clampf(aim.y,-1.52,1.52)
	if e is InputEventKey and e.pressed and !e.echo:
		if (cfg.voice==0) and e.physical_keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:cast=kit[e.physical_keycode-KEY_1]
		match e.keycode:
			KEY_SPACE:jump=true
			KEY_B:
				cfg.third=!cfg.third
				notify("Caméra à l’épaule" if cfg.third else "Caméra subjective")
				save()
			KEY_E:dash=true
			KEY_X:
				if S.HIRAISHIN in kit or solo:cast=S.THROW_KUNAI
			KEY_F:
				if cfg.voice==0:cast=kit[4]
			KEY_M:
				cfg.talk=!cfg.talk
				mic()
				notify("Chat désactivé dans les réglages" if !cfg.chat else ("Émission active" if cfg.talk else "Émission coupée"))
			KEY_G:practice_run()
			KEY_T:
				if solo and sim!=null:
					sim.bots_active=!sim.bots_active
					notify("Adversaires actifs" if sim.bots_active else "Adversaires passifs")
			KEY_R:
				if solo and sim!=null:
					sim.players[1].ult=100.
					sim.players[1].cd.fill(0.)
					sim.players[1].kunai_stock=3
					notify("Techniques rechargées")

func practice_run():
	if !solo or sim==null:return
	var runner=sim.players[mine]
	var start=Vector3(8.4,.08,9.3)
	if !sim.can_place(runner,start):
		notify("Le départ est occupé")
		return
	runner.reset_to(start)
	runner.spawn_guard=0.
	runner.ult=100.
	runner.cd.fill(0.)
	runner.kunai_stock=3
	aim=Vector2(0,.08)
	arena.boom=4.2
	damage_numbers.clear()
	series.clear()
	focus_end=0
	notify("Avance + Espace aux rebords   /   Maj + saut pour passer la rue")
	toast_end=Time.get_ticks_msec()+3800

func aiming():
	return screen=="game" and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

func controls():
	var f=screen=="game"
	var movement=Vector2.ZERO
	if f:
		movement.x=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_Q if cfg.azerty else KEY_A))
		movement.y=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_Z if cfg.azerty else KEY_W))
	var data={"move":movement.limit_length(),"yaw":aim.x,"pitch":aim.y,"jump":jump,"climb":f and Input.is_key_pressed(KEY_SPACE),"run":f and Input.is_key_pressed(KEY_SHIFT),"crouch":f and (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)),"punch":f and (fist_held or fist_tap),"alt":f and Input.is_key_pressed(KEY_ALT),"cast":cast,"dash":dash}
	var has_pose=state.has("players") and state.players.has(mine)
	var shooting=has_pose and data.punch and (state.players[mine].get("tusk",0)>0 or state.players[mine].get("rasengan",0.)>0. or cast in [S.TUSK,S.RASENGAN])
	if has_pose and (cast>=0 or shooting or (arena and arena.barrages.has(mine))):
		var direction=arena.shot_direction(state,data.crouch)
		data.yaw=atan2(-direction.x,-direction.z)
		data.pitch=asin(clampf(direction.y,-1.,1.))
	cast=-1
	fist_tap=false
	jump=false
	dash=false
	return data

func commands_step(dt,data):
	var commands={1:data} if solo else net.take_inputs()
	dances.check_commands(commands)
	if remaining<=duration():sim.step(dt,commands)

func _physics_process(dt):
	if !playing or (solo and screen!="game"):return
	if last_standing() and net.round_over:
		if net.hosting:survival.advance(self,dt)
		return
	var data=controls()
	if !solo and !net.hosting:
		if remaining<=duration() and state.has("players") and state.players.has(mine):
			prediction.predict(dt,data,state.players[mine],net.serial+1)
			arena.prepare_camera_step(prediction.body,state.players[mine],dt)
			if prediction.body.release_charge>=0.:
				if state.players[mine].get("rasengan",0.)<=0.:
					arena.anticipate_punch(prediction.body.release_charge)
				prediction.body.release_charge=-1.
			if data.cast>=0:arena.anticipate(data,state.players[mine],personal)
		net.send_input(data)
		return
	if !solo:net.send_input(data)
	# Les points de réapparition sont surélevés pour les tests de capsule.
	# Poser les pieds au sol avant la première image du décompte.
	if !solo and tick==0:
		for player in sim.players.values():
			player.velocity=Vector3.DOWN*18.
			player.move_and_slide()
			player.suppress_floor=false
			player.velocity=Vector3.ZERO
	commands_step(dt,data)
	if last_standing():survival.tick(self,dt)
	if team_play():net.update_team_scores(sim.team_scores)
	remaining=maxf(0.,remaining-dt)
	tick+=1
	var snap=sim.snapshot()
	snap.time=remaining
	if !solo and net.bots and tick%4==0:
		net.broadcast_enemies({-2:snap.players[-2],-3:snap.players[-3]})
	if solo:receive(snap,sim.private_state(mine))
	else:
		var individual={}
		for id in net.roster:individual[id]=sim.private_state(id)
		net.broadcast(snap,individual)
	if remaining<=0 and not last_standing():finish()

func _process(dt):
	if not preparation.pending.is_empty():preparation.advance()
	voice.hold(ptt_held())
	if !playing:
		if opening and preparation.fraction()>=1.:opening=false
		if screen in ["title","loadout","lobby","create","join","waiting"]:preparation.warm(self)
		return
	flash=move_toward(flash,0.,dt*1.6)
	marker=move_toward(marker,0.,dt)
	if !state.is_empty() and state.players.has(mine):
		if last_standing():survival.follow(self,state.players)
		dances.update(dt)
		arena.render(prediction.interpolate(state,mine) if prediction else state,dt)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_IN and screen=="game" and playing:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and screen=="game" and playing:go("pause")
