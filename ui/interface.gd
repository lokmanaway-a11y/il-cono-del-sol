extends Control
const B=preload("res://art/OpenSans-Bold.ttf")
const I=preload("res://art/OpenSans-ExtraBoldItalic.ttf")
const R=preload("res://art/OpenSans-Regular.ttf")
const JP=preload("res://art/Signs.otf")
const Cover=preload("res://art/cover.png")
const P=preload("res://art/powers.gd")
const S=preload("res://sim/spells.gd")
const Actor=preload("res://art/actor.gd")
const W=Color("fff1d2")
const RED=Color("f33626")
const HOT=Color("ff6853")
const GOLD=Color("ffc16e")
const FADE=Color("b8b7b9")
const INK=Color("0d111e")
const SHADE=Color("0c1020ed")
const PANEL=Color("202232e6")
const SCREEN=Rect2(0,0,1440,810)
var game
var areas=[]
var fields={}
var index=0
var cursor=Vector2(-1,-1)
var clock=0.
var preview
var doll
var sound
var select_slot=0
var click_fx=preload("res://art/fx.gd").new()

func _ready():
	size=SCREEN.size
	add_child(click_fx)
	sound=AudioStreamPlayer.new()
	add_child(sound)
	sound.volume_db=-17
	sound.stream=click_fx.sound(15)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func show_page(dest):
	index=0
	areas.clear()
	for l in fields.values():l.queue_free()
	fields.clear()
	if is_instance_valid(preview):preview.queue_free()
	preview=null
	doll=null
	if dest in ["join","create"]:
		field("nick",game.cfg.nick,214,24)
		field("code",game.code,304,12)
		field("port",str(game.port),394,5)
		if dest=="join":field("address",game.address,484,128)
	if dest=="loadout":
		index=game.kit[0]+1
		select_slot=0
		preview=SubViewport.new()
		preview.transparent_bg=true
		preview.own_world_3d=true
		preview.size=Vector2i(250,307)
		preview.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(preview)
		var cam=Camera3D.new()
		preview.add_child(cam)
		cam.position=Vector3(0,1.08,3.55)
		cam.fov=34
		var light=DirectionalLight3D.new()
		preview.add_child(light)
		light.rotation_degrees=Vector3(-30,32,0)
		light.light_energy=1.55
		var rim=DirectionalLight3D.new()
		preview.add_child(rim)
		rim.rotation_degrees=Vector3(-12,176,0)
		rim.light_color=Color("ff7343")
		rim.light_energy=2.
		new_doll()
	queue_redraw()

func new_doll():
	if is_instance_valid(doll):doll.queue_free()
	doll=Actor.new()
	preview.add_child(doll)
	doll.build(game.cfg.skin)
	doll.rotation.y=2.65
	doll.limbs[2].rotation.z=-.2
	doll.limbs[3].rotation.z=.22
	doll.limbs[2].rotation.x=.34

func field(key,value,y,limit):
	var l=LineEdit.new()
	l.text=value
	l.max_length=limit
	l.position=Vector2(101,y)
	l.size=Vector2(516,52)
	l.add_theme_font_override("font",B)
	l.add_theme_font_size_override("font_size",22)
	l.add_theme_color_override("font_color",W)
	var style=StyleBoxFlat.new()
	style.bg_color=PANEL
	style.content_margin_left=14
	style.border_width_bottom=2
	style.border_color=FADE
	l.add_theme_stylebox_override("normal",style)
	l.text_submitted.connect(func(_value):connect_room())
	add_child(l)
	fields[key]=l

func connect_room():
	if !fields.has("nick"):return
	game.cfg.nick=fields.nick.text.strip_edges()
	game.code=fields.code.text.strip_edges()
	game.port=int(fields.port.text)
	game.solo=false
	if fields.has("address"):
		game.address=fields.address.text.strip_edges()
		if game.net.join_room(game.address,game.port,game.code,game.cfg.nick,game.cfg.skin):
			game.save()
			game.go("waiting")
	elif game.net.host(game.port,game.code,game.cfg.nick,game.cfg.skin):game.save()

func _process(dt):
	clock+=dt
	if is_instance_valid(doll):
		doll.rotation.y=2.66+sin(clock*.9)*.35
		doll.limbs[1].rotation.y=.24*cos(clock*.87)
	queue_redraw()

func _input(e):
	if game.screen=="game":return
	if e is InputEventMouse:
		cursor=get_local_mouse_position()
		for i in areas.size():
			if !areas[i][0].has_point(cursor):continue
			index=i
			if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
				var fn=areas[i][1]
				get_viewport().set_input_as_handled()
				sound.play()
				fn.call()
			return
	if e is InputEventKey and e.pressed and !areas.is_empty() and !get_viewport().gui_get_focus_owner():
		if e.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			index=posmod(index+(1 if e.keycode in [KEY_DOWN,KEY_RIGHT] else -1),areas.size())
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and !e.echo and index<areas.size():
			sound.play()
			areas[index][1].call()
			get_viewport().set_input_as_handled()

func active(rect,fn):
	areas.append([rect,fn])
	return index==areas.size()-1

func rect(x,y,w,h,c):draw_rect(Rect2(x,y,w,h),c)
func text(t,x,y,size_px=20,col=W,font=B,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),str(t),align,width,size_px,col)
func mid(t,x,y,size_px=20,col=W,font=B,width=400):
	text(t,x-width*.5,y,size_px,col,font,width,HORIZONTAL_ALIGNMENT_CENTER)
func right(t,x,y,size_px=20,col=W,font=B,width=400):
	text(t,x-width,y,size_px,col,font,width,HORIZONTAL_ALIGNMENT_RIGHT)
func slash(x,y,w,h,c,s=12.):
	draw_colored_polygon(PackedVector2Array([Vector2(x+s,y),Vector2(x+w+s,y),Vector2(x+w,y+h),Vector2(x,y+h)]),c)
func btn(t,x,y,w,fn,primary=false,h=52):
	var over=active(Rect2(x,y,w,h),fn)
	slash(x,y,w,h,RED if primary else (W if over else PANEL))
	text(t,x+20,y+h*.67,21,INK if over and !primary else W,I,w-29)
	if over:slash(x-9,y,5,h,W if primary else RED)
func toggle(t):return "OUI" if t else "NON"

func _draw():
	areas.clear()
	var page=game.screen
	if page=="game":hud()
	else:
		if !game.playing:draw_texture_rect(Cover,SCREEN,false)
		if page=="title":title()
		else:
			draw_rect(SCREEN,Color("080b16df") if page in ["lobby","loadout","settings","pause","results"] else Color("060b18b5"))
			slash(76,54,9,47,RED)
			match page:
				"create","join","waiting":connection()
				"lobby":lobby()
				"loadout":loadout()
				"settings":settings()
				"pause":pause()
				"results":ranking(game.scores,false)
	if Time.get_ticks_msec()<game.toast_end and game.toast!="":
		var w=minf(B.get_string_size(game.toast,0,-1,18).x+58,1370.)
		var y=137 if page=="game" else 749
		slash(720-w*.5,y,w,39,SHADE)
		mid(game.toast,720,y+26,18,GOLD,B,w)

func title():
	for j in 108:
		rect(j*8,0,8,810,Color(.02,.04,.08,.56*pow((108.-j)/108.,.9)))
	for j in 22:
		var x=fposmod(j*273.34+clock*(12+j%11),1490)-25
		var y=fposmod(j*127.1-clock*(11+j%17),850)-20
		slash(x,y,2+j%6,2+j%4,Color(1,.26,.12,.58) if j%3 else Color(1,.83,.5,.75),4)
	text("言 霊",102,60,26,RED,JP)
	rect(186,49,52,2,RED)
	text("K A S U M I     /     1 8   H   0 4",256,56,14,W)
	draw_set_transform(Vector2(82,185),-.055,Vector2(.97,1.08))
	for j in 2:
		var label="IL CONO" if j==0 else "DEL SOL"
		var left=2 if j==0 else 34
		text(label,left+5,j*94+6,115,INK,I)
		text(label,left,j*94,115,W,I)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([Vector2(70,314),Vector2(634,269),Vector2(548,292)]),RED)
	var labels=["Entraînement","Créer un salon","Rejoindre un salon","Réglages","Quitter"]
	for j in labels.size():
		var y=346+j*65
		var over=active(Rect2(87,y,412,60),Callable(self,"title_click").bind(j))
		if over:
			slash(86,y,359,54,RED,18)
			slash(454,y,7,54,RED,18)
			slash(467,y,3,54,RED,18)
			text("›",410,y+39,37,W,I)
		text(labels[j].to_upper(),117 if over else 104,y+37,27 if over else 25,W if over else Color("e6dfd6"),I)
	rect(101,733,34,3,RED)
	text("FFA   /   2 – 8 JOUEURS",150,740,14,W)
	right("ALPHA    0.2",1377,755,14,W)
func title_click(j):
	match j:
		0:
			game.solo=true
			game.go("loadout")
		1,2:
			game.code=str(randi_range(100000,999999)) if j==1 else ""
			game.go("create" if j==1 else "join")
		3:options()
		4:
			game.save()
			get_tree().quit()

func options():
	game.previous=game.screen
	game.go("settings")

func header(t,tag=""):
	text(t,110,97,49,W,I)
	right(tag,1350,90,17,GOLD)
	rect(82,126,1272,1,Color("62606b"))

func connection():
	var create=game.screen=="create"
	if game.screen=="waiting":
		header("CONNEXION…")
		text("Recherche du salon sur "+game.address,102,205,23)
		btn("ANNULER",102,285,220,game.leave)
		return
	header("CRÉER UN SALON" if create else "REJOINDRE UN SALON","TOUS CONTRE TOUS   /   KASUMI")
	for j in (3 if create else 4):text(["PSEUDO","CODE PRIVÉ","PORT UDP","ADRESSE DE L’HÔTE"][j],102,200+j*90,16,GOLD)
	text("Communique ton adresse IP et ce code à tes amis." if create else "Sur le même PC, utilise 127.0.0.1.",102,589,18,W,R)
	btn("OUVRIR LE SALON" if create else "REJOINDRE",101,633,322,connect_room,true)
	btn("RETOUR",449,633,163,game.back)

func lobby():
	var net=game.net
	if !net.roster.has(net.mine):return
	header("SALON PRIVÉ","KASUMI    /    6 MIN    /    %d SUR 8"%net.roster.size())
	text("CODE   /   "+game.code,88,189,29,GOLD,I)
	text("UDP   "+str(game.port),448,187,17,FADE)
	var y=219
	for id in net.roster:
		var d=net.roster[id]
		rect(88,y,690,51,PANEL)
		rect(88,y,5,51,Color(Actor.ACCENTS[d.skin]))
		text(d.nick+("  ·  HÔTE" if id==1 else ""),110,y+33,20,W,B,480)
		right("PRÊT" if d.ready else "EN ATTENTE",757,y+33,17,GOLD if d.ready else FADE)
		y+=56
	var ready=net.roster[net.mine].ready
	text("TON ÉQUIPEMENT",878,189,23,W,I)
	text("Les autres joueurs ne voient pas tes choix.",878,222,18,FADE,R)
	btn("MODIFIER MES CHOIX" if ready else "CHOISIR MES POUVOIRS",878,265,430,edit_kit,true)
	if net.hosting:btn("LANCER LA PARTIE",878,343,430,net.launch)
	elif ready:text("L’hôte lancera la partie.",878,386,19,GOLD)
	btn("RÉGLAGES",878,486,430,options)
	btn("QUITTER LE SALON",878,559,430,game.leave)
func edit_kit():
	game.net.unready()
	game.go("loadout")

func icon(id,x,y,rad,c):
	draw_set_transform(Vector2(x,y),0.,Vector2.ONE*rad/20.)
	var paths=[
		[[-18,14,-3,-5,-5,2,17,-16,3,5,5,-2,-18,14]],
		[[6,-19,-12,2,-1,2,-6,19,13,-4,2,-4,6,-19]],
		[[-17,-10,-6,0,-17,10],[-5,-14,9,0,-5,14],[9,-11,19,0,9,11]],
		[[-19,-7,16,-7,6,-16],[19,7,-16,7,-6,16]],
		[[-17,-18,-17,-5,-4,-5],[0,-9,0,1,7,7]],
		[[-13,-11,0,2,13,-11],[-13,0,0,13,13,0],[-18,18,18,18]],
		[[-12,13,-12,-12,-19,-4],[-12,-12,-5,-4],[12,-13,12,12,19,4],[12,12,5,4]],
		[[0,-16,0,16],[-10,-7,10,-7],[-16,4,-13,12,0,16,13,12,16,4]],
		[[-16,16,16,-16],[-18,2,-18,-3,-12,-3,-3,-12,-3,-1],[-3,8,-3,13,-9,8],[9,0,9,6],[16,-6,16,11]],
		[[-17,14,0,-13,18,14,5,10],[18,14,19,1],[-18,-17,18,-17]],
		[[-6,-15,8,-15,8,5,-13,5,-13,-15,-6,-15],[-7,12,15,12,15,-9]],
		[[-18,-18,-5,-5,-5,-15],[-5,-5,-15,-5],[18,18,5,5,5,15],[5,5,15,5]],
		[[-15,18,-4,1,-11,2,12,-18,4,0,13,-2,-15,18]],
		[[-18,5,-6,10,7,7,18,-4]],
		[[-18,0,-15,-6,-8,-8,8,8,15,6,18,0,15,-6,8,-8,-8,8,-15,6,-18,0]]]
	for stroke in paths[id]:
		var points=PackedVector2Array()
		for j in range(0,stroke.size(),2):points.append(Vector2(stroke[j],stroke[j+1]))
		draw_polyline(points,c,3.2,true)
	if id in [4,12,13,14]:draw_arc(Vector2.ZERO,16,-2.75,3.05,32,c,2.,true)
	if id==13:draw_circle(Vector2.ZERO,6,c)
	draw_set_transform(Vector2.ZERO)

func choose(i):
	game.selection=i
	if i>=12:game.kit[4]=i
	elif i in game.kit:select_slot=game.kit.find(i)
	else:
		game.kit[select_slot]=i
		select_slot=(select_slot+1)%4

func change_skin(d):
	game.cfg.skin=posmod(game.cfg.skin+d,4)
	new_doll()
func validate():
	game.save()
	if game.solo:game.begin(true)
	elif game.net.ready_up(game.kit,game.cfg.skin,game.cfg.pact):game.go("lobby")

func loadout():
	header("INCANTATIONS")
	text("ENTRAÎNEMENT" if game.solo else "SÉLECTION SECRÈTE",569,89,17,GOLD)
	btn(["CLAVIER SEUL","VOIX   /   TENIR V","VOIX   /   AUTO"][game.cfg.voice],1086,54,252,Callable(self,"adjust").bind("voice",1),false,48)
	var advice=["Lance tes sorts avec 1 à 4 et F.","En jeu, maintiens V et prononce le nom du sort.","En jeu, prononce le nom du sort. Écoute locale automatique."]
	text(advice[game.cfg.voice],85,117,16,GOLD,R)
	text("POUVOIRS    /    CASE %d"%(select_slot+1),85,164,18,W,I)
	right("Choisis un sort numéroté puis sa nouvelle technique.",919,164,16,FADE,R,630)
	for i in 15:
		var ult=i>=12
		var w=271 if ult else 201
		var h=83 if ult else 106
		var x=84+(i-12)*(w+11) if ult else 84+(i%4)*(w+11)
		var y=575 if ult else 183+floori(i/4.)*115
		var over=active(Rect2(x,y,w,h),Callable(self,"choose").bind(i))
		var c=Color(P.COLORS[i])
		var slot=game.kit.find(i)
		rect(x,y,w,h,PANEL if slot<0 else Color("373649"))
		if slot>=0:
			rect(x,y,w,3,c)
			slash(x+w-38,y+1,28,26,c,10)
			mid(("F" if game.cfg.voice==0 else "U") if ult else str(slot+1),x+w-20,y+20,16,INK,I,32)
		if over or slot==select_slot:draw_rect(Rect2(x,y,w,h),W if over else c,false,2.)
		for j in 5:slash(x+10+15*j,y+8,5,h-19,Color(c,.065),27)
		if ult:
			icon(i,x+38,y+41,25,c)
			text(P.NAMES[i],x+71,y+37,18,W,I)
			text(P.DAMAGE[i],x+71,y+61,14,c,B)
		else:
			icon(i,x+w*.5,y+30,20,c)
			mid(P.NAMES[i].to_upper(),x+w*.5,y+72,18,W,I,w)
			mid(P.DAMAGE[i],x+w*.5,y+95,14,c,B,w)
		if over:game.selection=i
	text("01   /   TECHNIQUE ULTIME",85,555,18,W,I)
	var id=game.selection
	var col=Color(P.COLORS[id])
	text(P.NAMES[id].to_upper(),970,183,30,col,I)
	var distance=("   /   %d m"%S.RANGE[id]) if S.RANGE[id]>0 else ""
	text(("Recharge %.1f s"%S.CD[id]).replace(".",",")+distance,970,213,17,FADE)
	var speed=("   /   %d m/s"%S.SPEED[id]) if S.SPEED[id]>0 else ""
	text(P.MODE[id]+speed,970,239,17,col)
	draw_multiline_string(R,Vector2(970,270),P.DESC[id],HORIZONTAL_ALIGNMENT_LEFT,373,17,3,W)
	if preview:draw_texture_rect(preview.get_texture(),Rect2(1036,311,242,297),false)
	btn("‹",995,471,53,Callable(self,"change_skin").bind(-1),false,49)
	btn("›",1264,471,53,Callable(self,"change_skin").bind(1),false,49)
	mid(["REI","SORA","KAI","MIKA"][game.cfg.skin],1155,647,25,W,I)
	btn("ENTRER À KASUMI" if game.solo else "VALIDER EN SECRET",966,691,373,validate,true)
	btn("RETOUR",84,691,182,game.back)
	var p=game.cfg.pact
	btn(["SANS PACTE","SACRIFICE","DERNIER SOUFFLE","IMMOBILE"][p]+"   ›",297,691,231,func():game.cfg.pact=(game.cfg.pact+1)%4)
	var hint=["Aucune contrainte. Clique pour choisir un pacte.","80 PV. Dégâts infligés +20 %.","Dégâts −10 %. À 35 PV ou moins, +30 %.","Vitesse −15 %. Sort lancé à l’arrêt, recharge −22 %."][p]
	draw_multiline_string(R,Vector2(558,711),hint,HORIZONTAL_ALIGNMENT_LEFT,380,16,2,GOLD)

func adjust(k,d):
	var c=game.cfg
	match k:
		"device":
			var devices=AudioServer.get_input_device_list()
			if !devices.is_empty():c.device=devices[posmod(devices.find(c.device)+d,devices.size())]
		"voice":c.voice=posmod(c.voice+d,3)
		"shadow":
			c.shadow=!c.shadow
			if game.arena!=null:game.arena.quality(c.shadow)
		"azerty","chat","talk":c[k]=!c[k]
		_:c[k]=clampf(c[k]+d*.05,0.,1.)
	if k in ["voice","device"]:game.word=""
	game.mic()

func settings():
	header("RÉGLAGES","F11    /    PLEIN ÉCRAN")
	var c=game.cfg
	var names=["Clavier","Sensibilité souris","Secousses et déformation","Qualité du décor","Microphone","Incantations","Sensibilité micro","Chat de proximité","Émettre ma voix","Volume des voix"]
	var keys=["azerty","speed","shake","shadow","device","voice","sens","chat","talk","volume"]
	var values=["AZERTY" if c.azerty else "QWERTY","%d %%"%roundi(c.speed*100),"%d %%"%roundi(c.shake*100),"Élevée" if c.shadow else "Éco","Par défaut" if c.device=="Default" else c.device,["Clavier seul","Maintenir V","Automatiques"][c.voice],"%d %%"%roundi(c.sens*100),toggle(c.chat),toggle(c.talk),"%d %%"%roundi(c.volume*100)]
	for i in 10:
		var y=149+i*52
		rect(86,y,741,46,PANEL)
		text(names[i],100,y+30,19)
		mid(values[i],625,y+30,18,GOLD,B,296)
		for d in [-1,1]:
			var x=608+d*174
			var over=active(Rect2(x-5,y,47,45),Callable(self,"adjust").bind(keys[i],d))
			mid("−" if d<0 else "+",x+17,y+32,24,HOT if over else W,B,47)
	var mic=game.voice
	text("TEST DU MICRO",886,179,26,W,I)
	right("LOCAL   /   VOSK FR",1314,177,14,FADE)
	draw_multiline_string(B,Vector2(888,212),mic.status,HORIZONTAL_ALIGNMENT_LEFT,450,16,2,GOLD)
	var level=clampf(sqrt(mic.meter_peak)*1.45,0.,1.)
	for k in 45:
		rect(889+k*9.5,250,7,13,Color("65dfbe") if k<level*45 else PANEL)
	var detail=mic.mic_detail
	if c.voice==0:detail="Choisis « Automatiques » pour lancer tes sorts à la voix."
	elif c.voice==1 and !Input.is_key_pressed(KEY_V):detail="Maintiens V pour tester une incantation. Relâche pour valider."
	draw_multiline_string(R,Vector2(888,290),detail,HORIZONTAL_ALIGNMENT_LEFT,437,16,5,W)
	btn("CALIBRER LE BRUIT AMBIANT",886,397,420,mic.calibrate)
	text("Garde le silence pendant le calibrage.",888,475,16,FADE,R)
	rect(884,509,441,138,PANEL)
	text("ESSAI   /   15 INCANTATIONS",902,541,15,FADE)
	text("Dis « Effacement »" if c.voice!=1 else "Maintiens V et dis « Effacement »",902,576,21,W,I)
	draw_multiline_string(B,Vector2(902,609),game.word if game.word else "En attente d’une incantation…",HORIZONTAL_ALIGNMENT_LEFT,410,17,2,GOLD)
	text("Aucun sort lancé. Chat coupé pendant le test.",888,677,16,FADE,R)
	btn("ENREGISTRER ET REVENIR",87,690,360,game.back,true)

func change_mute(id):
	game.muted[id]=!game.muted.get(id,false)
	game.voice.mute(id,game.muted[id])
func practice_change():
	game.dispose_match()
	game.go("loadout")
func pause():
	header("PAUSE" if game.solo else "MENU","LE COMBAT CONTINUE" if !game.solo else "ENTRAÎNEMENT")
	btn("REPRENDRE",88,179,340,game.back,true)
	btn("RÉGLAGES",88,253,340,options)
	if game.solo:btn("CHANGER DE POUVOIRS",88,327,340,practice_change)
	btn("QUITTER LA PARTIE",88,421,340,game.leave)
	text("COMMANDES",493,208,26,W,I)
	var keys=["ZQSD" if game.cfg.azerty else "WASD","Maj","Espace","Ctrl ou C","E","Clic gauche","Clic droit",["1 à 4  /  F","Tenir V","Voix"][game.cfg.voice],"M","Tab","R" if game.solo else "Échap"]
	var desc=["Se déplacer","Courir","Sauter","S’accroupir ou glisser","Esquiver","Poing 18 PV · maintenir pour 36 PV","Forcer Ancrage sur soi","Sorts et ultime" if game.cfg.voice==0 else "Prononcer le nom du sort","Couper / activer le chat sortant","Classement","Tout recharger" if game.solo else "Reprendre"]
	for j in keys.size():
		text(keys[j],493,259+38*j,17,GOLD)
		text(desc[j],634,259+38*j,17,W,R)
	if game.solo:
		text("T",493,677,17,GOLD)
		text("Activer ou suspendre les bots",634,677,17,W,R)
	else:
		text("VOIX REÇUES",982,208,26,W,I)
		var y=233
		for id in game.net.roster:
			if id!=game.mine:
				btn(("×   " if game.muted.get(id,false) else "♫   ")+game.nick(id),980,y,344,Callable(self,"change_mute").bind(id),false,45)
				y+=56

func ranking(data,live):
	if live:draw_rect(SCREEN,Color("090c17e8"))
	header("CLASSEMENT" if live else "FIN DE PARTIE","KASUMI    /    TOUS CONTRE TOUS")
	var ids=data.keys()
	ids.erase(-1)
	ids.sort_custom(func(a,b):
		return data[a].kills>data[b].kills if data[a].kills!=data[b].kills else data[a].deaths<data[b].deaths)
	text("JOUEUR",281,182,17,FADE)
	right("ÉLIMINATIONS",992,182,17,FADE)
	right("MORTS",1190,182,17,FADE)
	for i in ids.size():
		var id=ids[i]
		var y=201+56*i
		slash(168,y,1068,49,RED if i==0 else PANEL)
		text("%02d"%(i+1),195,y+34,23,W,I)
		text(data[id].get("nick",game.nick(id)),281,y+34,22)
		right(data[id].kills,992,y+34,23,W,I)
		right(data[id].deaths,1190,y+34,22)
	if !live:
		if game.solo:btn("REJOUER",175,688,320,func():game.go("loadout"),true)
		elif game.net.hosting:btn("ROUVRIR LE SALON",175,688,320,game.net.rematch,true)
		else:text("L’hôte peut rouvrir le salon.",175,716,20)
		btn("MENU PRINCIPAL",919,688,307,game.leave)

func hud():
	if !game.state.has("players") or !game.state.players.has(game.mine):
		draw_rect(SCREEN,INK)
		mid("KASUMI   /   SYNCHRONISATION",720,410,26,W,I,720)
		return
	var players=game.state.players
	var player=players[game.mine]
	var now=Time.get_ticks_msec()
	if game.flash>0:
		for i in 10:draw_rect(SCREEN.grow(-i*7),Color(1,.08,.04,game.flash*(.52-.052*i)),false,7.)
	slash(652,18,123,46,SHADE)
	var sec=ceili(minf(game.remaining,game.MATCH_SECONDS))
	if game.remaining>game.MATCH_SECONDS:
		mid(ceili(game.remaining-game.MATCH_SECONDS),720,339,110,W,I)
	mid("%02d:%02d"%[sec/60,sec%60],720,52,29,W if sec>30 else HOT,I)
	slash(30,27,269,36,SHADE)
	text("KASUMI    /    "+("ENTRAÎNEMENT" if game.solo else "MÊLÉE"),55,51,15,W)
	for j in game.feed.size():
		var line=game.feed[j]
		if now<line[1]:
			slash(1004,26+j*36,390,32,SHADE)
			right(line[0],1389,48+j*36,16,W,B,370)
	if game.solo:
		slash(32,69,267,30,SHADE)
		text("T  /  "+("Suspendre" if game.sim.bots_active else "Activer")+" les bots     R  /  Recharger",50,90,13,FADE)
	if player.respawn<=0:
		combat_feedback(now,players)
	var center=Vector2(720,405)
	var gap=6+player.charge*10
	for i in 4:
		var v=Vector2.RIGHT.rotated(PI*.5*i+(.78 if game.marker>0 else 0.))
		draw_line(center+v*gap,center+v*(gap+9),INK,4)
		draw_line(center+v*gap,center+v*(gap+9),W if !game.marker else HOT,2)
	draw_circle(center,2,Color.WHITE)
	if player.charge>0:draw_arc(center,24,-PI*.5,TAU*player.charge-PI*.5,35,GOLD,3,true)
	if player.respawn>0:
		draw_rect(SCREEN,Color(.07,.05,.1,.4))
		mid("ÉLIMINÉ",720,352,60,W,I)
		mid("Retour dans %.1f s"%player.respawn,720,459,24)
	var effects=[]
	for key in ["stun","inv","anchor","silence","reflect","shield"]:
		if player[key]>.01:effects.append({"stun":"ÉTOURDI","inv":"INVERSION","anchor":"ANCRAGE","silence":"SILENCE","reflect":"RICOCHET","shield":"RÉSISTANCE"}[key])
	if !effects.is_empty():
		slash(495,586,438,34,SHADE)
		mid("   /   ".join(effects),720,609,17,GOLD,I,426)
	slash(54,655,287,32,SHADE,10)
	text("POING    /    18 – 36 PV" if player.charge<=0. else "CHARGE    /    %d %%"%roundi(player.charge*100.),71,677,15,GOLD,I)
	right("CLIC G.",330,677,13,FADE)
	slash(38,695,305,74,SHADE,18)
	text("%d"%ceili(player.hp),69,739,39,W,I)
	text("PV",160,736,15,FADE)
	right("%d ÉLIM."%player.kills,332,733,17,W,I,150)
	slash(58,747,264,9,PANEL,4)
	if player.hp>0:slash(58,747,player.hp*(3.3 if game.cfg.pact==1 else 2.64),9,RED if player.hp<35 else W,4)
	for i in 5:
		var id=game.kit[i]
		var c=Color(P.COLORS[id])
		var cd=game.personal.cd[id]
		var x=421+i*117+(13 if i==4 else 0)
		var locked=cd>.02 or (i==4 and game.personal.ult<100)
		slash(x,668,107,99,SHADE,11)
		slash(x+10,668,107,3,c,1)
		icon(id,x+58,705,21,Color(c,.35) if locked else c)
		if game.cfg.voice==0:text("F" if i==4 else str(i+1),x+16,691,15,W,I)
		elif S.SPEED[id]>0:text("»",x+13,691,21,c,I)
		if locked:mid("%.1f"%cd if cd>.02 else "%d%%"%int(game.personal.ult),x+58,714,23,W,I)
		if " " in P.NAMES[id]:
			var words=P.NAMES[id].split(" ")
			mid(words[0],x+55,740,13,W,B,107)
			mid(words[1],x+55,756,13,W,B,107)
		else:mid(P.NAMES[id],x+55,751,14,W,B,109)
		if i==4 and game.personal.ult>0:slash(x,762,1.07*game.personal.ult,5,c,1)
	slash(1060,704,336,64,SHADE)
	var mic=game.voice
	for j in 5:
		var h=[9,17,26,17,9][j]
		rect(1082+j*6,735-h*.5,3,h,Color("65dfbe") if sqrt(mic.meter_peak)*1.45>j*.17 else FADE)
	var status=mic.status
	if game.cfg.voice==0:status="Clavier   /   1 à 4 et F"
	elif status=="Prêt à incanter":status="Maintiens V pour incanter"
	elif status.begins_with("Signal continu"):status="Bruit continu · calibre le micro"
	elif status.begins_with("Vosk FR introuvable"):status="Dossier voice_runtime absent"
	elif B.get_string_size(status,0,-1,15).x>263:status="Erreur vocale · voir Réglages"
	text(status,1125,730,15,W,B,264)
	text("CHAT   /   "+("COUPÉ" if !game.cfg.chat or game.solo else ("ACTIF" if game.cfg.talk else "MUET")),1125,753,12,FADE)
	if now<game.word_end:
		slash(1069,650,329,46,SHADE)
		draw_multiline_string(B,Vector2(1089,671),game.word,HORIZONTAL_ALIGNMENT_LEFT,303,16,1,GOLD)
	elif game.cfg.voice>0 and mic.input_warning() and (game.cfg.voice==2 or Input.is_key_pressed(KEY_V)):
		slash(1069,662,329,34,SHADE)
		text("Vérifie le micro dans les réglages",1087,685,15,GOLD)
	if Input.is_key_pressed(KEY_TAB):ranking(players,true)

func combat_feedback(now,players):
	if now<game.focus_end and players.has(game.focus_id):
		var victim=players[game.focus_id]
		var hp=snappedf(maxf(0.,victim.hp),.1)
		slash(558,79,314,46,SHADE)
		text(game.nick(game.focus_id).to_upper(),579,103,16,W,I,191)
		right(str(hp).replace(".",",")+" PV",853,103,16,HOT if hp<35 else W,I,76)
		rect(578,111,276,5,PANEL)
		rect(578,111,2.76*minf(100.,victim.hp),5,HOT)
		if victim.stun>0:
			slash(616,184,199,30,SHADE)
			mid(("ÉTOURDI   %.1f s"%victim.stun).replace(".",","),720,205,15,GOLD,I)
	for i in game.damage_numbers.size():
		var hit=game.damage_numbers[i]
		var age=(now-hit[2])/1250.
		if age>=1.:continue
		var opacity=clampf((1.-age)*4.,0.,1.)
		var y=390-27*age-43*i
		slash(767,y-29,240,37,Color(SHADE,opacity*.85),9)
		text("−"+hit[0],782,y,24,Color(GOLD,opacity),I,92)
		text(hit[1].to_upper(),867,y-3,14,Color(W,opacity),B,136)
	if now<game.result_end and game.result_line!="":
		var w=clampf(B.get_string_size(game.result_line,0,-1,18).x+51.,176.,650.)
		slash(715-w*.5,472,w,35,SHADE)
		mid(game.result_line,720,496,18,game.result_color,B,w)
	if now<game.taken_end:
		slash(53,604,290,38,SHADE)
		text(game.taken,71,630,18,HOT,I,268)
