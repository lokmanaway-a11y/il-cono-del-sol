extends Control
const Invite = preload("res://net/invite.gd")
var cloud=OS.get_name()=="Windows"
const B=preload("res://art/OpenSans-Bold.ttf")
const I=preload("res://art/OpenSans-ExtraBoldItalic.ttf")
const R=preload("res://art/OpenSans-Regular.ttf")
const JP=preload("res://art/Signs.otf")
const Cover=preload("res://art/cover.png")
const P=preload("res://art/powers.gd")
const S=preload("res://sim/spells.gd")
const Motion=preload("res://art/motion.gd")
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
var group=0
var movement=3
var playhead=0.
var play_rate=1.
var angle=2.06
var paused=false
var preview
var doll
var sound
var music=AudioStreamPlayer.new()
var select_slot=0


func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size=SCREEN.size
	add_child(music)
	music.stream=preload("res://art/audio/kasumi.ogg")
	music.stream.loop=true
	music.volume_db=-17.
	if DisplayServer.get_name()!="headless":music.play()
	sound=AudioStreamPlayer.new()
	add_child(sound)
	sound.volume_db=-17
	sound.stream=preload("res://art/audio/select_003.ogg")
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func show_page(dest):
	index=0
	areas.clear()
	for l in fields.values():l.queue_free()
	fields.clear()
	if is_instance_valid(preview):preview.queue_free()
	preview=null
	doll=null
	if dest in ["join","create"] and !OS.has_feature("web"):
		field("nick",game.cfg.nick,214,24)
		field("code",game.code,304,12)
		field("port",str(game.port),394,5)
		if dest=="join":field("address",game.address,484,256)
	if dest in ["loadout","gallery"]:
		index=0 if dest=="gallery" else game.kit[0]+1
		select_slot=0
		preview=SubViewport.new()
		preview.transparent_bg=true
		preview.own_world_3d=true
		preview.size=Vector2i(960,684) if dest=="gallery" else Vector2i(250,307)
		preview.msaa_3d=Viewport.MSAA_2X
		preview.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(preview)
		var cam=Camera3D.new()
		preview.add_child(cam)
		cam.position=Vector3(0,.96,3.88)
		if dest=="gallery":
			cam.position=Vector3(0,.94,4.35)
			cam.projection=Camera3D.PROJECTION_ORTHOGONAL
			cam.keep_aspect=Camera3D.KEEP_HEIGHT
			cam.size=2.38
			var fill=DirectionalLight3D.new()
			preview.add_child(fill)
			fill.rotation_degrees=Vector3(3,-54,0)
			fill.light_color=Color("acc6f9")
			fill.light_energy=.77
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
	doll.preview("Idle_Loop",0.)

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

func paste_invite():
	if !fields.has("address"):return
	var link=DisplayServer.clipboard_get().strip_edges()
	if Invite.parse(link).is_empty():
		game.join_error="Copie le lien complet envoyé par l’hôte, avec la partie #salon=."
		return
	fields.address.text=link
	connect_room()

func connect_room():
	if !fields.has("nick"):return
	game.join_error=""
	if fields.has("address"):
		var raw=fields.address.text.strip_edges()
		var invite=Invite.parse(raw)
		if !invite.is_empty():
			fields.address.text=invite.address
			fields.code.text=invite.code
		elif raw.contains("github.com") or raw.contains("#"):
			game.join_error="Invitation incomplète ou ancienne. Copie le lien entier de la 0.3.7."
			return
	game.cfg.nick=fields.nick.text.strip_edges()
	game.code=fields.code.text.strip_edges()
	game.port=int(fields.port.text)
	if fields.has("address") and (fields.address.text.contains("://") or fields.address.text.contains(".trycloudflare.com")):
		game.port=game.PORT
	game.solo=false
	if fields.has("address"):
		game.address=fields.address.text.strip_edges()
		if game.net.join_room(game.address,game.port,game.code,game.cfg.nick,game.cfg.skin):
			game.save()
			game.go("waiting")
	elif game.net.host(game.port,game.code,game.cfg.nick,game.cfg.skin,cloud):game.save()

func _process(dt):
	clock+=dt
	music.stream_paused=not game.cfg.music
	var db=-26. if game.screen=="game" else -16.
	if game.screen=="settings" or game.voice.level>.1:db-=8.
	music.volume_db=move_toward(music.volume_db,db,dt*38.)
	if is_instance_valid(doll):
		if game.screen=="gallery":show_movement(dt)
		else:
			doll.rotation.y=2.66+sin(clock*.9)*.35
			doll.preview("Idle_Loop",fposmod(clock/2.5,1.))
	queue_redraw()

func play_click():
	# La sortie immédiate ne laisse pas le temps au mixeur de rendre le clic.
	if game.screen=="title" and index==4:return
	sound.stream=preload("res://art/audio/confirmation_002.ogg") if game.screen=="loadout" else preload("res://art/audio/select_003.ogg")
	sound.pitch_scale=randf_range(.96,1.04)
	sound.play()

func _input(e):
	if game.screen=="game":return
	if game.screen=="title" and e is InputEventKey and e.pressed and e.keycode==KEY_F3:
		open_gallery()
		return
	if game.screen=="gallery" and gallery_input(e):return
	if e is InputEventMouse:
		cursor=get_local_mouse_position()
		for i in areas.size():
			if !areas[i][0].has_point(cursor):continue
			if i!=index and e is InputEventMouseMotion:
				sound.stream=preload("res://art/audio/switch_005.ogg")
				sound.pitch_scale=1.1
				sound.play()
			index=i
			if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
				var fn=areas[i][1]
				get_viewport().set_input_as_handled()
				play_click()
				fn.call()
			return
	if e is InputEventKey and e.pressed and !areas.is_empty() and !get_viewport().gui_get_focus_owner():
		if e.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			index=posmod(index+(1 if e.keycode in [KEY_DOWN,KEY_RIGHT] else -1),areas.size())
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and !e.echo and index<areas.size():
			play_click()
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
			draw_rect(SCREEN,Color("080b16df") if page in ["lobby","loadout","gallery","settings","pause","results"] else Color("060b18b5"))
			slash(76,54,9,47,RED)
			match page:
				"create","join","waiting":connection()
				"lobby":lobby()
				"loadout":loadout()
				"gallery":gallery()
				"settings":settings()
				"pause":pause()
				"results":ranking(game.scores,false)
	if OS.has_feature("web") and page=="game" and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		slash(415,518,610,52,SHADE)
		mid("CLIQUE POUR CAPTURER LA SOURIS",720,553,22,GOLD,I,590)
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
	if OS.has_feature("web"):
		labels=["Entraînement","Rejoindre le salon","Réglages"]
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
	btn("MOUVEMENTS     /     F3",1070,660,291,open_gallery)
	right("APERÇU    0.3.7",1377,755,14,W)
func open_gallery():
	group=0
	movement=3
	playhead=0.
	paused=false
	angle=2.06
	game.go("gallery")

func choose_group(g):
	group=posmod(g,Motion.GROUPS.size())
	choose_move(0)

func choose_move(i):
	movement=posmod(i,Motion.GROUPS[group][1].size())
	playhead=0.
	paused=false

func show_movement(dt):
	var id=Motion.GROUPS[group][1][movement]
	var clip=Motion.LIB.get_animation(id)
	if !paused:playhead=fposmod(playhead+dt*play_rate,clip.length)
	doll.rotation.y=angle
	doll.position.y=.69 if group==5 else 0.
	doll.preview(id,playhead/clip.length)

func gallery_input(e):
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and cursor.x>612:
		angle+=e.relative.x*.012
		return true
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_LEFT:choose_group(group-1)
			KEY_RIGHT:choose_group(group+1)
			KEY_DOWN:choose_move(movement+1)
			KEY_UP:choose_move(movement-1)
			KEY_SPACE:paused=!paused
			_:return false
		return true
	return false

func gallery():
	var names=Motion.GROUPS[group]
	var id=names[1][movement]
	var duration=Motion.LIB.get_animation(id).length
	var library_only=group>3 or id=="Sword_Dash"
	header("MOUVEMENTS","27 ANIMATIONS     /     QUATERNIUS")
	for g in Motion.GROUPS.size():
		var x=84+g*213
		var hot=active(Rect2(x,151,204,49),choose_group.bind(g))
		slash(x,151,200,49,RED if g==group else (W if hot else PANEL))
		mid(Motion.GROUPS[g][0],x+106,183,20,INK if hot and group!=g else W,I,195)
	for i in names[1].size():
		var y=225+i*60
		var hot=active(Rect2(88,y,460,55),choose_move.bind(i))
		var chosen=i==movement
		rect(88,y,460,55,W if chosen else (Color("393849") if hot else SHADE))
		rect(88,y,5,55,RED if hot or chosen else PANEL)
		text("%02d"%(i+1),113,y+35,17,RED if chosen else FADE)
		text(names[2][i],176,y+36,23,INK if chosen else W,I)
		if chosen:text("›",506,y+36,26,RED,I)
	# Le personnage est rendu en direct dans un viewport transparent.
	slash(597,224,731,429,Color("14172af0"),24)
	for i in 12:
		slash(648+47*i,251,1,345,Color("333143"),123)
	draw_circle(Vector2(962,414),159,Color("e44732"))
	for i in 6:
		rect(768,469+i*15,380,2+i,Color("16192a"))
	slash(601,603,725,2,Color("777180"),0)
	for i in 19:slash(645+i*35,605,2,6 if i%5 else 12,Color("777180"),0)
	draw_set_transform(Vector2(966,601),0.,Vector2(1.,.115))
	draw_circle(Vector2.ZERO,111,Color("080914a5"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(preview.get_texture(),Rect2(645,192,640,456),false)
	text("ÉTUDE" if library_only else "EN JEU",635,263,16,GOLD)
	right("%.2f s"%duration,1312,263,16,W)
	rect(611,649,710,4,Color("363950"))
	rect(611,649,710*playhead/duration,4,RED)
	btn("RETOUR",85,694,169,game.back)
	text("Maintiens le clic et glisse pour tourner.",288,728,16,FADE,R)
	btn("LIRE" if paused else "PAUSE",741,694,138,func():paused=!paused)
	btn("× 1" if play_rate==1. else "× 0,4",900,694,125,func():play_rate=.4 if play_rate==1. else 1.)
	btn("SUIVANT    ›",1047,694,270,choose_move.bind(movement+1),true)

func title_click(j):
	if OS.has_feature("web"):
		if j==1:
			game.browser_join()
			return
		if j==2:
			options()
			return
	match j:
		0:
			game.solo=true
			game.go("loadout")
		1,2:
			game.join_error=""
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
		text(game.net.tunnel.status if game.net.tunnel.status else "Recherche du salon…",102,205,23)
		text(game.address,102,246,18,FADE,R,1130)
		btn("ANNULER",102,285,220,game.leave)
		return
	if OS.has_feature("web"):
		header("REJOINDRE LE SALON")
		text(game.join_error if game.join_error else "Ouvre le lien complet reçu de l’hôte.",102,230,21,GOLD)
		btn("RÉESSAYER",102,295,280,game.browser_join,true)
		btn("MENU",414,295,170,game.leave)
		return
	header("CRÉER UN SALON" if create else "REJOINDRE UN SALON","TOUS CONTRE TOUS   /   KASUMI")
	for j in (3 if create else 4):text(["PSEUDO","CODE PRIVÉ" if create else "CODE   /   AUTOMATIQUE AVEC INVITATION","PORT LOCAL" if create and cloud else "PORT UDP","INVITATION, LIEN CLOUDFLARE OU IP"][j],102,200+j*90,16,GOLD)
	if create:
		text("CONNEXION",725,200,16,GOLD)
		btn("CLOUDFLARE",725,218,260,func():cloud=true,cloud)
		btn("DIRECT UDP",1000,218,250,func():cloud=false,!cloud)
		if cloud:
			text("Un lien pour jouer dans Chrome",725,327,25,W,I)
			text("Au premier lancement, le jeu télécharge",725,366,19,W,R)
			text("cloudflared depuis GitHub (56 Mo, Windows).",725,395,19,W,R)
			text("Le jeu et le chat passent par Cloudflare.",725,436,19,FADE,R)
			text("Le tunnel ferme quand tu quittes le salon.",725,464,19,FADE,R)
		else:text("Partage ton IP, le port UDP et le code.",725,333,20,W,R)
	else:
		text("Avec un lien Cloudflare, le port est ignoré.",102,589,18,W,R)
		text("CLOUDFLARE   /   0.3.7",725,200,16,GOLD)
		btn("COLLER ET REJOINDRE",725,220,425,paste_invite,true)
		text("Copie l’invitation de ton ami. Le code est inclus.",725,311,18,W,R)
		text("Pour jouer sans installation, ouvre le lien",725,351,18,FADE,R)
		text("dans Chrome sur ordinateur.",725,378,18,FADE,R)
		if game.join_error:
			draw_multiline_string(B,Vector2(725,445),game.join_error,HORIZONTAL_ALIGNMENT_LEFT,535,21,5,GOLD)
	btn("OUVRIR LE SALON" if create else "REJOINDRE",101,633,322,connect_room,true)
	btn("RETOUR",449,633,163,game.back)

func lobby():
	var net=game.net
	if !net.roster.has(net.mine):return
	header("SALON PRIVÉ","KASUMI    /    6 MIN    /    %d SUR 8"%net.roster.size())
	text("CODE   /   "+game.code,88,189,29,GOLD,I)
	text("CLOUDFLARE" if net.web() else "UDP   "+str(game.port),448,187,17,FADE)
	if net.hosting and net.web():
		var tunnel=net.tunnel
		if tunnel.link:
			btn("COPIER L’INVITATION",88,685,282,func():
				DisplayServer.clipboard_set(Invite.make(tunnel.link,game.code))
				game.notify("Invitation copiée, code inclus. Partage-la en privé."))
			draw_multiline_string(R,Vector2(395,705),"Ouvre le salon dans Chrome · code inclus",HORIZONTAL_ALIGNMENT_LEFT,465,16,2,W)
		else:
			text(tunnel.status,88,717,19,GOLD)
			if tunnel.failed:btn("RÉESSAYER",575,685,192,tunnel.start.bind(game.port))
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

const Talismans = preload("res://ui/talismans.gd")

func icon(id,x,y,rad,c):
	var image = Talismans.sprite(id)
	draw_texture_rect(image,Rect2(x-rad,y-rad,rad*2.,rad*2.),false,c)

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
	if OS.has_feature("web"):advice[2]="Voix de Chrome active. Touches 1 à 4 et F disponibles."
	text("En solo, les quinze incantations sont disponibles à la voix." if game.solo and game.cfg.voice>0 else advice[game.cfg.voice],85,117,16,GOLD,R)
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
			text(P.NAMES[i],x+71,y+37,14 if i==13 else 18,W,I)
			text(P.DAMAGE[i],x+71,y+61,14,c,B)
		else:
			icon(i,x+w*.5,y+30,20,c)
			mid(P.NAMES[i].to_upper(),x+w*.5,y+72,18,W,I,w)
			mid(P.DAMAGE[i],x+w*.5,y+95,14,c,B,w)
		if over:game.selection=i
	text("01   /   TECHNIQUE ULTIME",85,555,18,W,I)
	var id=game.selection
	var col=Color(P.COLORS[id])
	text(P.NAMES[id].to_upper(),970,183,23 if id==13 else 30,col,I)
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
		"voice":
			var mode=posmod(c.voice+d,3)
			if OS.has_feature("web") and mode and !JavaScriptBridge.get_interface("kasumi").allowSpeech():
				game.notify("Reconnaissance non activée. Touches 1 à 4 et F.")
				return
			c.voice=mode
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
	right("CHROME   /   FR" if OS.has_feature("web") else "LOCAL   /   KROKO FR",1314,177,14,FADE)
	draw_multiline_string(B,Vector2(888,212),mic.status,HORIZONTAL_ALIGNMENT_LEFT,450,16,2,GOLD)
	var level=clampf(sqrt(mic.meter_peak)*1.45,0.,1.)
	for k in 45:
		rect(889+k*9.5,250,7,13,Color("65dfbe") if k<level*45 else PANEL)
	var detail=mic.mic_detail
	if c.voice==0:detail="Choisis « Automatiques » pour lancer tes sorts à la voix."
	elif mic._worker_problem:
		detail="La jauge mesure le micro indépendamment du moteur de reconnaissance."
	elif c.voice==1 and !Input.is_key_pressed(KEY_V):detail="Maintiens V pour tester une incantation. Relâche pour valider."
	draw_multiline_string(R,Vector2(888,290),detail,HORIZONTAL_ALIGNMENT_LEFT,437,16,5,W)
	if OS.has_feature("web"):
		text("Micro et autorisations dans Chrome.",888,435,17,FADE,R)
	elif c.voice and mic._worker_problem:
		btn("RELANCER LA RECONNAISSANCE",886,397,420,mic.retry_worker)
	else:
		btn("CALIBRER LE BRUIT AMBIANT",886,397,420,mic.calibrate)
		text("Garde le silence pendant le calibrage.",888,475,16,FADE,R)
	rect(884,493,441,151,PANEL)
	text("ESSAI   /   15 INCANTATIONS",902,523,15,FADE)
	text("Dis « Effacement »" if c.voice!=1 else "Maintiens V et dis « Effacement »",902,555,21,W,I)
	draw_multiline_string(B,Vector2(902,587),mic.detail if game.word else "En attente d’une incantation…",HORIZONTAL_ALIGNMENT_LEFT,410,16,3,GOLD)
	btn("ENREGISTRER ET REVENIR",87,690,360,game.back,true)
	btn("VUE   /   "+("3E PERSONNE" if c.third else "SUBJECTIVE"),489,690,325,func():c.third=!c.third)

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
	text("B",493,722,17,GOLD)
	text("Changer de caméra",634,722,17,W,R)
	var keys=["ZQSD" if game.cfg.azerty else "WASD","Maj","Espace","Ctrl ou C","E","Clic gauche","Clic droit",["1 à 4  /  F","Tenir V","Voix"][game.cfg.voice],"M","Tab","R" if game.solo else "Échap"]
	var desc=["Se déplacer","Courir","Saut · tenir vers ou le long du mur","S’accroupir ou glisser","Esquiver","Poing 18 PV · maintenir pour 36 PV","Forcer Ancrage sur soi","Sorts et ultime" if game.cfg.voice==0 else "Prononcer le nom du sort","Couper / activer le chat sortant","Classement","Tout recharger" if game.solo else "Reprendre"]
	for j in keys.size():
		text(keys[j],493,259+38*j,17,GOLD)
		text(desc[j],634,259+38*j,17,W,R)
	if game.solo:
		text("G",970,282,17,GOLD)
		text("Départ du parcours",1011,282,17,W,R)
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

	if player.respawn<=0:
		combat_feedback(now,players)
	var center=game.arena.crosshair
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
	if player.get("pin",0.)>0:effects.append("PLAQUÉ AU SOL")
	if player.get("rewind",0.)>0:effects.append("RETOUR")
	if !effects.is_empty():
		slash(35,108,328,34,SHADE)
		mid("   /   ".join(effects),205,131,15,GOLD,I,315)
	# Vie et poing. La jauge de charge n’apparaît que pendant l’armement.
	var fraction=clampf(player.hp/(80. if game.cfg.pact==1 else 100.),0.,1.)
	slash(36,706,282,65,Color("111022df"),17)
	slash(31,706,5,65,RED,17)
	text("%d"%ceili(player.hp),62,744,37,W,I)
	text("PV",142,742,14,FADE)
	right("%d ÉLIM."%player.kills,306,739,17,W,I,122)
	slash(53,752,243,9,PANEL,4)
	if fraction>0.:slash(53,752,243*fraction,9,RED if fraction<.35 else W,4)
	if player.charge>0.:
		slash(59,676,255,28,SHADE,8)
		slash(59,701,255*player.charge,3,GOLD,1)
		text("POING    /    %d %%"%roundi(player.charge*100.),77,695,14,GOLD,I)
	if game.cfg.voice>0 or (game.cfg.chat and !game.solo):
		var level=sqrt(game.voice.meter_peak)
		for j in 5:
			var h=4.+[6,14,20,14,6][j]*minf(level*2.,1.)
			rect(187+j*6,734-h*.5,3,h,Color("65dfbe") if level>.06 else FADE)
	# En solo, la recharge d'un sort hors sélection ajoute un sixième sceau.
	# La rangée reste symétrique autour de l'axe du viseur dans les deux cas.
	var extra=-1
	if game.solo and game.cfg.voice>0:
		extra=P.NAMES.find(game.word)
		if extra>=0 and (extra in game.kit or game.personal.cd[extra]<=.02):
			extra=-1
	var count=game.kit.size()+int(extra>=0)
	for i in count:
		var id=game.kit[i] if i<game.kit.size() else extra
		seal(id,720.+(i-(count-1)*.5)*127.,697,i,now)
	if Input.is_key_pressed(KEY_TAB):ranking(players,true)

func seal(id:int,x:float,y:float,slot:int,now:int):
	var col=Color(P.COLORS[id])
	var cd=game.personal.cd[id]
	var ultimate=id>=12
	var locked=cd>.02 or (ultimate and game.personal.ult<100)
	var radius=42. if ultimate else 36.
	var center=Vector2(x,y)
	var flashing=now<game.word_end and game.word==P.NAMES[id]
	var line=Color("fce6a0") if ultimate else col
	var ready=clampf(game.personal.ult/100. if ultimate else 1.-cd/S.CD[id],0.,1.)
	draw_circle(center+Vector2(0,3),radius+4,Color("0a08158c"),true,-1.,true)
	draw_circle(center,radius+2,Color("100e1eec"),true,-1.,true)
	draw_circle(center,radius-3,Color(col,.06 if locked else .15),true,-1.,true)
	draw_arc(center,radius,-PI,PI,72,Color(line,.28),1.8,true)
	if ready>0:
		draw_arc(center,radius,-PI*.5,TAU*ready-PI*.5,72,line,3.8 if ultimate else 2.4,true)
	for j in 2:
		var angle=PI*j+.28
		draw_arc(center,radius-5,angle,angle+1.6,20,Color(line,.46),1.1,true)
		var point=center+Vector2((radius+2.)*(j*2-1),0)
		draw_colored_polygon(PackedVector2Array([point+Vector2(-6,0),point+Vector2(0,-3),point+Vector2(6,0),point+Vector2(0,3)]),line)
	if ultimate:
		for j in 3:
			var a=-PI*.5+(j-1)*.31
			var tip=center+Vector2.from_angle(a)*(radius+7)
			draw_line(tip,tip+Vector2.from_angle(a)*(8 if j==1 else 4),line,3.,true)
	icon(id,x,y,28 if ultimate else 24,Color(col,.22) if locked else col.lightened(.20))
	if locked:mid(("%.1f"%cd).replace(".",",") if cd>.02 else "%d%%"%int(game.personal.ult),x,y+9,24,W,I,84)
	if flashing:
		var wave=1.-float(game.word_end-now)/480.
		draw_arc(center,radius+wave*14.,0.,TAU,52,Color(W,1.-wave),3.,true)
	if game.cfg.voice==0 or OS.has_feature("web"):
		draw_circle(Vector2(x-30,y-27),12,INK,true,-1.,true)
		mid("F" if slot==4 else str(slot+1),x-30,y-21,15,W,I,24)
	var label=P.NAMES[id]
	var lines=[label]
	if ultimate:lines=["Sphère de","l’espace infini"] if id==13 else Array(label.split(" "))
	for j in lines.size():
		var origin=Vector2(x-68,y+64+j*17)
		draw_string_outline(B,origin,lines[j],HORIZONTAL_ALIGNMENT_CENTER,136,16,6,Color("0b0917ea"))
		draw_string(B,origin,lines[j],HORIZONTAL_ALIGNMENT_CENTER,136,16,line if ultimate else W)

func combat_feedback(now,players):
	if now<game.focus_end and players.has(game.focus_id):
		var victim=players[game.focus_id]
		var hp=snappedf(maxf(0.,victim.hp),.1)
		slash(558,79,314,46,SHADE)
		text(game.nick(game.focus_id).to_upper(),579,103,16,W,I,191)
		right(str(hp).replace(".",",")+" PV",853,103,16,HOT if hp<35 else W,I,76)
		rect(578,111,276,5,PANEL)
		rect(578,111,2.76*minf(100.,victim.hp),5,HOT)
		if victim.get("pin",0.)>0:
			slash(604,184,220,30,SHADE)
			mid(("PLAQUÉ   %.1f s"%victim.pin).replace(".",","),720,205,15,GOLD,I)
		elif victim.stun>0:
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
		text(("Sphère" if hit[1]==P.NAMES[13] else hit[1]).to_upper(),867,y-3,14,Color(W,opacity),B,136)
	if now<game.result_end and game.result_line!="":
		var w=clampf(B.get_string_size(game.result_line,0,-1,18).x+51.,176.,650.)
		slash(715-w*.5,472,w,35,SHADE)
		mid(game.result_line,720,496,18,game.result_color,B,w)
	if now<game.taken_end:
		slash(53,604,290,38,SHADE)
		text(game.taken,71,630,18,HOT,I,268)
