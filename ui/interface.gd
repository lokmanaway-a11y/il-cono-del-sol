extends Control
const Meter=preload("res://ui/chargement.gd")
const Invite = preload("res://net/invite.gd")
var cloud=true
const B=preload("res://art/OpenSans-Bold.ttf")
const I=preload("res://art/OpenSans-ExtraBoldItalic.ttf")
const R=preload("res://art/OpenSans-Regular.ttf")
const JP=preload("res://art/Signs.otf")
const Cover=preload("res://art/cover.png")
const P=preload("res://art/powers.gd")
const S=preload("res://sim/spells.gd")
const SPELL_ORDER=[0,3,4,10,16,1,6,7,8,11,2,S.CELESTIAL,5,9,17,S.TUSK,S.RASENGAN,12,13,14,15,18,S.ASTRE]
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
var entrance=preload("res://ui/entree.gd").new()
var menu_page=""
var title_age=0.
var title_bar=0.
var title_halo=[0.,0.,0.,0.,0.]
var parallax=Vector2.ZERO
var avatar_age=0.
const Portrait=preload("res://ui/portrait.gd")


func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size=SCREEN.size
	add_child(entrance)
	add_child(music)
	music.bus=&"Musique"
	music.stream=preload("res://art/audio/kasumi.ogg")
	music.stream.loop=true
	music.volume_db=-17.
	if DisplayServer.get_name()!="headless":
		music.play()
		music.stream_paused=not game.cfg.music
	sound=AudioStreamPlayer.new()
	sound.bus=&"Effets"
	add_child(sound)
	sound.volume_db=-17
	sound.stream=preload("res://art/audio/select_003.ogg")
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func show_page(dest):
	entrance.start(menu_page,dest,game)
	menu_page=dest
	if dest=="title":
		title_age=0.
		title_bar=0.
		title_halo=[1.,0.,0.,0.,0.]
	index=0
	areas.clear()
	for l in fields.values():l.queue_free()
	fields.clear()
	if is_instance_valid(preview):preview.queue_free()
	preview=null
	doll=null
	if dest in ["join","create"]:
		field("nick",game.cfg.nick,214,24)
		if dest=="join":field("address",game.address,324,256)
	if dest in ["loadout","gallery","lobby"]:
		index=0 if dest!="loadout" else SPELL_ORDER.find(game.kit[0])+1
		select_slot=0
		preview=SubViewport.new()
		preview.transparent_bg=true
		preview.own_world_3d=true
		preview.size=Vector2i(960,684) if dest=="gallery" else Vector2i(500,614)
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
		if dest=="loadout" and entrance.visible:avatar_age=-.42
	queue_redraw()

func new_doll():
	avatar_age=0.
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
	fields.address.text=DisplayServer.clipboard_get().strip_edges()
	connect_room()

func connect_room():
	if !fields.has("nick"):return
	game.join_error=""
	game.cfg.nick=fields.nick.text.strip_edges()
	game.solo=false
	if fields.has("address"):
		game.address=fields.address.text.strip_edges()
		if game.net.join_room(game.address,game.cfg.nick,game.cfg.skin):
			game.save()
			game.go("waiting")
	elif game.net.host(game.cfg.nick,game.cfg.skin,cloud,!cloud):game.save()

func _process(dt):
	if game.opening:
		queue_redraw()
		return
	clock+=dt
	if game.screen=="title":
		title_age+=dt
		var amount=1.-exp(-dt*22.) if game.cfg.shake>.01 else 1.
		title_bar=lerpf(title_bar,float(clampi(index,0,4)),amount)
		for j in 5:title_halo[j]=lerpf(title_halo[j],1. if j==index else 0.,amount)
		var drift=(cursor/SCREEN.size-Vector2(.5,.5)).limit_length(.6) if cursor.x>=0 else Vector2.ZERO
		parallax=parallax.lerp(drift*game.cfg.shake,1.-exp(-dt*4.))
	music.stream_paused=not game.cfg.music
	var db=-26. if game.screen=="game" else -16.
	if game.screen=="settings" or game.voice.level>.1:db-=8.
	if game.screen=="game" and game.dances.audible():db-=32.
	music.volume_db=move_toward(music.volume_db,db,dt*38.)
	if is_instance_valid(doll):
		if game.screen=="gallery":show_movement(dt)
		else:
			avatar_age+=dt
			var slot=0 if game.solo else game.lobby_dye(game.net.mine,game.cfg.skin)
			doll.recolor(slot)
			var time=maxf(0.,avatar_age) if game.screen=="loadout" and game.cfg.shake>.01 else 2.
			Portrait.pose(doll,time,clock,dt)
	queue_redraw()

func play_click():
	# La sortie immédiate ne laisse pas le temps au mixeur de rendre le clic.
	if game.screen=="title" and index==4:return
	sound.stream=preload("res://art/audio/confirmation_002.ogg") if game.screen=="loadout" else preload("res://art/audio/select_003.ogg")
	sound.pitch_scale=randf_range(.96,1.04)
	sound.play()

func _input(e):
	if game.opening:return
	if game.binding_voice:
		game.bind_voice(e)
		get_viewport().set_input_as_handled()
		return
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
	if game.opening:
		Meter.opening(self,"PRÉPARATION DE KASUMI",.55+.45*game.preparation.fraction())
		return
	var page=game.screen
	if page=="game":hud()
	else:
		if page=="title":
			var zoom=1.+game.cfg.shake*(.035+.008*sin(clock*.63)+.04*exp(-title_age*5.))
			var bounds=SCREEN.size*zoom
			draw_texture_rect(Cover,Rect2((SCREEN.size-bounds)*.5-parallax*29.,bounds),false)
		elif !game.playing:draw_texture_rect(Cover,SCREEN,false)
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
	if !game.playing and page!="results" and game.preparation.fraction()<1.:
		Meter.draw(self,"PRÉPARATION DE KASUMI",Vector2(957,788),405,game.preparation.fraction())
	elif page in ["settings","lobby","loadout"] and game.cfg.voice>0 and game.voice.status.begins_with("Chargement"):
		Meter.draw(self,"VOIX FRANÇAISE",Vector2(957,788),405)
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
	var fly=game.cfg.shake*pow(maxf(0.,1.-title_age/.4),3.)
	if index<5:
		var band=346.+65.*title_bar
		slash(86.-fly*64.,band,359,54,RED,18)
		slash(454.-fly*64.,band,7,54,RED,18)
		slash(467.-fly*64.,band,3,54,RED,18)
	for j in labels.size():
		var y=346+j*65
		var over=active(Rect2(87,y,412,60),Callable(self,"title_click").bind(j))
		if over:
			text("›",410.+sin(clock*6.)*4.*game.cfg.shake,346.+65.*title_bar+39.,37,W,I)
		var arrival=pow(1.-clampf((title_age-.032*j)/.36,0.,1.),3.)*game.cfg.shake
		text(labels[j].to_upper(),104.+title_halo[j]*13.-74.*arrival,y+37,25+roundi(title_halo[j]*2.),W if over else Color("e6dfd6"),I)
	rect(101,733,34,3,RED)
	text("FFA   /   2 – 8 JOUEURS",150,740,14,W)
	btn("MOUVEMENTS     /     F3",1070,660,291,open_gallery)
	right("APERÇU    0.3.11",1377,755,14,W)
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
	var library_only=group in [4,5] or id in ["Sword_Dash","BackFlip","Climb_Idle_Loop","Climb_Left_Loop","Climb_Right_Loop"]
	header("MOUVEMENTS","%d ANIMATIONS     /     QUATERNIUS"%Motion.LIB.get_animation_list().size())
	for g in Motion.GROUPS.size():
		var x=84+g*159
		var hot=active(Rect2(x,151,152,49),choose_group.bind(g))
		slash(x,151,149,49,RED if g==group else (W if hot else PANEL))
		mid(Motion.GROUPS[g][0],x+78,183,18,INK if hot and group!=g else W,I,143)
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
	match j:
		0:
			game.net.stop_preparation()
			game.solo=true
			game.go("loadout")
		1,2:
			game.join_error=""
			if j==2:game.address=""
			elif not OS.has_feature("editor"):game.net.prepare_cloud()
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
		Meter.draw(self,game.net.connection_label(),Vector2(103,201),466)
		text(game.address,102,246,18,FADE,R,1130)
		btn("ANNULER",102,285,220,game.leave)
		return
	header("CRÉER UN SALON" if create else "REJOINDRE UN SALON","TOUS CONTRE TOUS   /   KASUMI")
	text("PSEUDO",102,200,16,GOLD)
	if create:
		text("CONNEXION",102,310,16,GOLD)
		btn("CLOUDFLARE",102,330,247,func():cloud=true,cloud)
		btn("RÉSEAU LOCAL",368,330,247,func():cloud=false,!cloud)
		text("ENTRE AMIS" if cloud else "MÊME WI-FI",725,209,24,GOLD,I)
		var hint="Copie le lien dans le salon. Tes amis le collent dans Rejoindre depuis leur jeu. Garde ce lien privé." if cloud else "Partage ton IP locale. Seuls les joueurs sur le même réseau pourront te rejoindre."
		draw_multiline_string(R,Vector2(725,259),hint,HORIZONTAL_ALIGNMENT_LEFT,490,21,6,W)
	else:
		text("LIEN CLOUDFLARE, NOM DU TUNNEL OU IP LOCALE",102,310,16,GOLD)
		btn("COLLER ET REJOINDRE",725,324,425,paste_invite,true)
		text("Utilise le lien transmis par l’hôte.",725,286,19,W,R)
	var direct=game.net.direct_allowed
	btn("LIAISON DIRECTE    /    "+("AUTO" if direct else "NON"),102,450,513,func():game.net.direct_allowed=!game.net.direct_allowed,direct,55)
	text("RÉDUIRE LA LATENCE",725,440,17,GOLD,I)
	var note="Entre amis de confiance. Si les deux activent Auto, l’hôte et l’invité échangent leurs adresses IP. Le jeu choisit la liaison la plus rapide."
	draw_multiline_string(R,Vector2(725,469),note,HORIZONTAL_ALIGNMENT_LEFT,515,17,4,W)
	if game.join_error:
		draw_multiline_string(B,Vector2(102,564),game.join_error,HORIZONTAL_ALIGNMENT_LEFT,1150,20,3,GOLD)
	btn("OUVRIR LE SALON" if create else "REJOINDRE",101,633,322,connect_room,true)
	btn("RETOUR",449,633,163,game.back)

const Survival=preload("res://ui/survie.gd")
const Teams=preload("res://ui/equipes.gd")

func lobby():
	var net=game.net
	if !net.roster.has(net.mine):return
	header("SALON PRIVÉ")
	text("LIAISON DIRECTE" if net.using_direct(1) else ("CLOUDFLARE" if net.cloud_room else "RÉSEAU LOCAL"),88,189,23,GOLD,I)
	if net.hosting and net.cloud_room:
		var tunnel=net.tunnel
		if tunnel.link:
			btn("COPIER LE LIEN",88,685,264,func():
				DisplayServer.clipboard_set(tunnel.link)
				game.notify("Lien copié. Partage-le en privé."))
			draw_multiline_string(R,Vector2(375,712),tunnel.link,HORIZONTAL_ALIGNMENT_LEFT,477,16,2,W)
		else:
			draw_multiline_string(B,Vector2(88,705),tunnel.status,HORIZONTAL_ALIGNMENT_LEFT,460,17,3,GOLD)
			if !tunnel.failed:Meter.draw(self,"OUVERTURE DU TUNNEL",Vector2(104,655),432)
			if tunnel.failed:btn("RÉESSAYER",575,685,192,tunnel.start.bind(game.PORT))
	elif net.hosting:
		var ips=Array(IP.get_local_addresses()).filter(func(ip):return !ip.contains(":") and !ip.begins_with("127.") and !Invite.parse(ip).is_empty())
		text("IP locale    /    "+("   ·   ".join(ips) if ips else "127.0.0.1"),88,717,19,GOLD,B,730)
	var ready=net.roster[net.mine].ready
	var skin=game.cfg.skin
	var own=game.lobby_dye(net.mine,skin)
	var color=Actor.accent(skin,own)
	if !net.hosting and net.ping_ms>=0:right("%d ms"%net.ping_ms,331,187,14,FADE,B,82)
	if net.team_mode:Teams.team_list(self,net)
	else:
		var y=205
		for id in net.roster:
			var d=net.roster[id]
			var model=skin if id==net.mine else d.skin
			var tone=Actor.accent(model,game.lobby_dye(id,model))
			rect(88,y,690,47,PANEL if id!=net.mine else Color("313047"))
			slash(96,y+7,7,33,tone,7.)
			text(d.nick+("  ·  HÔTE" if id==1 else ""),130,y+30,19,W,B,305)
			text(Actor.Rig56.NAMES[model].to_upper(),464,y+30,17,tone,I)
			if net.hosting and net.using_direct(id):right("DIRECT",628,y+29,13,Color("79f6ca"))
			if d.ready:check_mark(665,y+23,Color("79f6ca"))
			right("PRÊT" if d.ready else "EN ATTENTE",757,y+30,17,Color("79f6ca") if d.ready else FADE)
			y+=53
	slash(843,151,477,4,color,1.)
	slash(843,161,478,259,Color("191b2aaf"),20.)
	if preview:
		draw_texture_rect(preview.get_texture(),Rect2(846,151,192,236),false)
		mid(Actor.Rig56.NAMES[skin].to_upper(),943,403,23,color,I)
	for i in 5:
		var spell=game.kit[i]
		var col=Color(P.COLORS[spell])
		var line=189+i*47+(9 if i==4 else 0)
		if i==4:rect(1050,line-28,266,1,Color(col,.55))
		draw_circle(Vector2(1068,line),19,INK)
		icon(spell,1068,line,17,col)
		text(P.NAMES[spell],1096,line+6,14 if spell==S.ASTRE else 16,col if i==4 else W,B,224)
	var over=active(Rect2(845,441,478,56),toggle_ready)
	var bg=Color("79f6ca") if ready else RED
	slash(845,441,478,56,bg.lightened(.11) if over else bg)
	var ink=INK if ready else W
	draw_circle(Vector2(886,469),15.,ink,false,2.,true)
	check_mark(886,469,ink)
	text(("ANNULER" if over else "PRÊT") if ready else "JE SUIS PRÊT",918,478,25,ink,I)
	btn("MODIFIER MES CHOIX",845,509,478,edit_kit)
	if net.hosting:
		btn("LANCER LA PARTIE",845,577,278,net.launch,ready)
		btn("RETIRER IA" if net.bots else "+ 2 IA",1147,577,176,func():net.set_bots(!net.bots),net.bots)
	elif ready:text("En attente du lancement par l’hôte.",860,611,18,GOLD)
	btn("RÉGLAGES",845,673,177,options)
	btn("QUITTER LE SALON",1047,673,276,game.leave)
	Teams.mode(self,net)
	Survival.option(self,net)

func check_mark(x,y,color):
	draw_polyline(PackedVector2Array([Vector2(x-8,y),Vector2(x-2,y+6),Vector2(x+9,y-6)]),color,3.,true)

func toggle_ready():
	var net=game.net
	if net.roster.has(net.mine) and net.roster[net.mine].ready:net.unready()
	else:net.ready_up(game.kit,game.cfg.skin)

func edit_kit():
	game.net.unready()
	game.go("loadout")

const Talismans = preload("res://ui/talismans.gd")

func icon(id,x,y,rad,c):
	var image = Talismans.sprite(id)
	draw_texture_rect(image,Rect2(x-rad,y-rad,rad*2.,rad*2.),false,c)

func choose(i):
	game.selection=i
	if i in S.ULTIMATES:game.kit[4]=i
	elif i in game.kit:select_slot=game.kit.find(i)
	else:
		game.kit[select_slot]=i
		select_slot=(select_slot+1)%4

func change_skin(d):
	var skins=game.Session.SKINS
	game.cfg.skin=skins[posmod(skins.find(game.cfg.skin)+d,skins.size())]
	new_doll()
func validate():
	game.save()
	if game.solo:game.begin(true)
	else:game.go("lobby")

func loadout():
	header("INCANTATIONS")
	text("ENTRAÎNEMENT" if game.solo else "SALON PRIVÉ",569,89,17,GOLD)
	btn(["CLAVIER SEUL","VOIX   /   "+game.ptt_name().to_upper(),"VOIX   /   AUTO"][game.cfg.voice],1086,54,252,Callable(self,"adjust").bind("voice",1),false,48)
	var advice=["Lance tes sorts avec 1 à 4 et F.","En jeu, maintiens "+game.ptt_name()+" et prononce le nom du sort.","En jeu, prononce le nom du sort. Écoute locale automatique."]
	text("En solo, les vingt-trois techniques sont disponibles à la voix." if game.solo and game.cfg.voice>0 else advice[game.cfg.voice],85,117,16,GOLD,R)
	text("POUVOIRS    /    CASE %d"%(select_slot+1),85,164,18,W,I)
	right("Choisis un sort numéroté puis sa nouvelle technique.",919,164,16,FADE,R,630)
	var order=SPELL_ORDER
	for n in order.size():
		var i=order[n]
		var ult=i in S.ULTIMATES
		var w=134 if ult else (113 if n>=10 else 159)
		var h=83 if ult else 97
		var x=84+((n-17)*140 if ult else ((n-10)*120 if n>=10 else (n%5)*169))
		var y=575 if ult else 196+mini(2,floori(n/5.))*119
		var over=active(Rect2(x,y,w,h),Callable(self,"choose").bind(i))
		var c=Color(P.COLORS[i])
		var slot=game.kit.find(i)
		rect(x,y,w,h,PANEL if slot<0 else Color("373649"))
		if slot>=0:
			rect(x,y,w,3,c)
			if ult:
				slash(x+w-25,y+1,21,17,c,4)
				mid("F" if game.cfg.voice==0 else "U",x+w-12,y+15,13,INK,I,22)
			else:
				slash(x+w-38,y+1,28,26,c,10)
				mid(str(slot+1),x+w-20,y+20,16,INK,I,32)
		if over or slot==select_slot:draw_rect(Rect2(x,y,w,h),W if over else c,false,2.)
		for j in 5:slash(x+10+15*j,y+8,5,h-19,Color(c,.065),27)
		if ult:
			icon(i,x+20,y+33,16,c)
			var title=["Rupture\nspatiale","Sphère de\nl’espace infini","Boucle\ntemporelle","Paume des\nmille mains","Rika\naide-moi","Naissance de\nl’astre divin"][n-17]
			draw_multiline_string(I,Vector2(x+39,y+30),title,HORIZONTAL_ALIGNMENT_LEFT,w-41,13,2,W)
			mid(P.DAMAGE[i],x+w*.5,y+72,12,c,B,w-5)
		else:
			icon(i,x+w*.5,y+30,20,c)
			mid(P.NAMES[i].to_upper(),x+w*.5,y+68,10 if i==S.CELESTIAL else (15 if n>=10 else 16),W,I,w)
			mid(P.DAMAGE[i],x+w*.5,y+91,10 if n>=10 else 12,c,B,w)
		if over:game.selection=i
	for n in 3:text(["DÉPLACEMENT ET LEURRE","ENTRAVE","DÉGÂTS ET RENVOI"][n],85,191+n*119,14,GOLD,B)
	text("TECHNIQUE ULTIME",85,558,16,GOLD,B)
	var id=game.selection
	var col=Color(P.COLORS[id])
	text(P.NAMES[id].to_upper(),970,183,21 if id in [13,15,S.CELESTIAL,S.ASTRE] else 30,col,I)
	var distance=("   /   %s m"%str(S.RANGE[id]).trim_suffix(".0").replace(".",",")) if S.RANGE[id]>0 else ""
	text(("Recharge %.1f s"%S.CD[id]).replace(".",",")+distance,970,213,17,FADE)
	var speed=("   /   %d m/s"%S.SPEED[id]) if S.SPEED[id]>0 else ""
	text(P.MODE[id]+speed,970,239,17,col)
	var detail=P.DESC[id]
	if id==16 and game.cfg.voice==0:
		detail="X lance le kunai. La touche du sort te téléporte au dernier lancé, même en vol. Réserve de trois."
	draw_multiline_string(R,Vector2(970,270),detail,HORIZONTAL_ALIGNMENT_LEFT,373,17,3,W)
	if id==S.TUSK:
		mid("Prononce « Teusk »   /   Clic gauche pour tirer",1155,340,15,col,B,380)
	elif id==S.RASENGAN:
		mid("Clic gauche   /   Frappe sans charger",1155,340,15,col,B,380)
	elif id==S.ASTRE:
		slash(970,312,365,33,Color(col,.12),8.)
		mid("Aussi à la voix   /   « Chibaku Tensei »",1156,334,16,col,B,364)
	elif id==S.CELESTIAL:
		# La carte et le HUD gardent le nom français, même pour l'autre incantation.
		slash(970,304,365,36,Color(col,.12),8.)
		mid("« Répulsion céleste » ou « Shinra Tensei »",1156,328,16,col,B,364)
	elif game.cfg.voice>0 and id in [15,16]:
		mid("« Iraye chine » ou « Téléportation »" if id==16 else "Aussi à la voix  /  « Frappe divine »",1155,340,16,col,B)
	if preview:
		var accent=Actor.accent(game.cfg.skin,0 if game.solo else game.lobby_dye(game.net.mine,game.cfg.skin))
		var stage=Vector2(1157+doll.position.x*116,574+doll.position.z*20)
		draw_set_transform(stage,0.,Vector2(1.,.24))
		draw_circle(Vector2.ZERO,83.,Color(accent,.075))
		draw_arc(Vector2.ZERO,83.,0.,TAU,64,Color(accent,.42),2.,true)
		draw_arc(Vector2.ZERO,91.,clock,clock+1.65,32,accent,2.,true)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(preview.get_texture(),Rect2(1036,311,242,297),false)
	btn("‹",995,471,53,Callable(self,"change_skin").bind(-1),false,49)
	btn("›",1264,471,53,Callable(self,"change_skin").bind(1),false,49)
	mid(Actor.Rig56.NAMES[game.cfg.skin].to_upper(),1155,647,25,W,I)
	btn("ENTRER À KASUMI" if game.solo else "VALIDER",966,691,373,validate,true)
	btn("RETOUR",84,691,182,game.back)
	mid("4 POUVOIRS     /     1 TECHNIQUE ULTIME",603,722,16,FADE,I,540)

func adjust(k,d):
	var c=game.cfg
	if k=="ptt":
		game.binding_voice=true
		return
	match k:
		"device":
			var devices=AudioServer.get_input_device_list()
			if !devices.is_empty():c.device=devices[posmod(devices.find(c.device)+d,devices.size())]
		"voice":
			var mode=posmod(c.voice+d,3)
			c.voice=mode
		"shadow":
			c.shadow=!c.shadow
			if game.arena!=null:game.arena.quality(c.shadow)
		"azerty","chat","talk","ink":c[k]=!c[k]
		_:c[k]=clampf(c[k]+d*.05,0.,1.)
	if k in ["bgm","dance_gain","sfx"]:
		game.mix_levels()
		return
	if k in ["voice","device"]:game.word=""
	game.mic()

func settings():
	header("RÉGLAGES","F11    /    PLEIN ÉCRAN")
	var c=game.cfg
	var names=["Clavier","Sensibilité souris","Secousses et déformation","Qualité du décor","Microphone","Incantations","Sensibilité micro","Chat de proximité","Émettre ma voix","Volume des voix","Images d’impact","Musique de fond","Volume des danses","Volume des effets","Touche d’incantation"]
	var keys=["azerty","speed","shake","shadow","device","voice","sens","chat","talk","volume","ink","bgm","dance_gain","sfx","ptt"]
	var values=["AZERTY" if c.azerty else "QWERTY","%d %%"%roundi(c.speed*100),"%d %%"%roundi(c.shake*100),"Élevée" if c.shadow else "Éco","Par défaut" if c.device=="Default" else c.device,["Clavier seul","Maintenir "+game.ptt_name(),"Automatiques"][c.voice],"%d %%"%roundi(c.sens*100),toggle(c.chat),toggle(c.talk),"%d %%"%roundi(c.volume*100),toggle(c.ink),"%d %%"%roundi(c.bgm*100),"%d %%"%roundi(c.dance_gain*100),"%d %%"%roundi(c.sfx*100),game.ptt_name()]
	for i in names.size():
		var y=137+i*36
		rect(86,y,741,34,PANEL)
		text(names[i],100,y+25,18)
		if keys[i]=="ptt":
			var focus=active(Rect2(430,y,397,34),Callable(self,"adjust").bind("ptt",0))
			rect(430,y,397,34,RED if game.binding_voice else Color("423e4b" if focus else "302e41"))
			mid("APPUIE SUR UNE TOUCHE   /   ÉCHAP ANNULER" if game.binding_voice else values[i]+"    /    MODIFIER",628,y+24,15,W if game.binding_voice else GOLD,I,390)
			continue
		mid(values[i],625,y+25,17,GOLD,B,296)
		for d in [-1,1]:
			var x=608+d*174
			var over=active(Rect2(x-5,y,47,34),Callable(self,"adjust").bind(keys[i],d))
			mid("−" if d<0 else "+",x+17,y+26,23,HOT if over else W,B,47)
	var mic=game.voice
	text("TEST DU MICRO",886,179,26,W,I)
	right("LOCAL   /   TINYASR FR",1314,177,14,FADE)
	draw_multiline_string(B,Vector2(888,212),mic.status,HORIZONTAL_ALIGNMENT_LEFT,450,16,2,GOLD)
	var level=clampf(sqrt(mic.meter_peak)*1.45,0.,1.)
	for k in 45:
		rect(889+k*9.5,250,7,13,Color("65dfbe") if k<level*45 else PANEL)
	var detail=mic.mic_detail
	if c.voice==0:detail="Choisis « Automatiques » pour lancer tes sorts à la voix."
	elif mic._worker_problem:
		detail="La jauge mesure le micro indépendamment du moteur de reconnaissance."
	elif c.voice==1 and !game.ptt_held():detail="Maintiens "+game.ptt_name()+" pour tester une incantation. Relâche pour valider."
	draw_multiline_string(R,Vector2(888,290),detail,HORIZONTAL_ALIGNMENT_LEFT,437,16,5,W)
	if c.voice and mic._worker_problem:
		btn("RELANCER LA RECONNAISSANCE",886,397,420,mic.retry_worker)
	else:
		btn("CALIBRER LE BRUIT AMBIANT",886,397,420,mic.calibrate)
		text("Garde le silence pendant le calibrage.",888,475,16,FADE,R)
	rect(884,493,441,151,PANEL)
	text("ESSAI   /   %d INCANTATIONS"%P.NAMES.size(),902,523,15,FADE)
	text("Dis « Effacement »" if c.voice!=1 else "Maintiens "+game.ptt_name()+" et dis « Effacement »",902,555,21,W,I)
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
	if 16 in game.kit or game.solo:
		text("X",980,721,17,GOLD)
		text("Lancer le kunai",1011,721,17,W,R)
	var keys=["ZQSD" if game.cfg.azerty else "WASD","Maj","Espace","Ctrl ou C","E","Clic gauche","Clic droit",["1 à 4  /  F","Tenir "+game.ptt_name(),"Voix"][game.cfg.voice],"M","Tab","R" if game.solo else "Échap"]
	var desc=["Se déplacer","Courir","Saut · tenir vers ou le long du mur","S’accroupir ou glisser","Esquiver","Poing 18 PV · maintenir pour 36 PV","Viser  ·  Alt pour Ancrage sur soi","Sorts et ultime" if game.cfg.voice==0 else "Prononcer le nom du sort","Couper / activer le chat sortant","Classement","Tout recharger" if game.solo else "Reprendre"]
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
	var ids=data.keys()
	ids.erase(-1)
	ids.sort_custom(func(a,b):
		if game.last_standing() and not game.team_play():
			var wins=game.net.round_wins
			if wins.get(a,0)!=wins.get(b,0):return wins.get(a,0)>wins.get(b,0)
		return data[a].kills>data[b].kills if data[a].kills!=data[b].kills else data[a].deaths<data[b].deaths)
	if game.team_play():Teams.board(self,ids,data,live)
	else:
		if game.last_standing():
			header("CLASSEMENT" if live else Survival.verdict(game,ids),"KASUMI    /    DERNIER SURVIVANT")
			right("MANCHES",765,182,17,GOLD)
		else:header("CLASSEMENT" if live else "FIN DE PARTIE","KASUMI    /    TOUS CONTRE TOUS")
		text("JOUEUR",281,182,17,FADE)
		right("ÉLIMINATIONS",992,182,17,FADE)
		right("MORTS",1190,182,17,FADE)
		for i in ids.size():
			var id=ids[i]
			var y=201+(46 if ids.size()>8 else 56)*i
			slash(168,y,1068,43 if ids.size()>8 else 49,RED if i==0 else PANEL)
			text("%02d"%(i+1),195,y+34,23,W,I)
			text(data[id].get("nick",game.nick(id)),281,y+34,22)
			if game.last_standing():right(game.net.round_wins.get(id,0),765,y+34,23,W,I)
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
		Meter.draw(self,"KASUMI    /    SYNCHRONISATION",Vector2(461,440),520)
		return
	var players=game.state.players
	var player=players[game.mine]
	var now=Time.get_ticks_msec()
	if game.flash>0:
		for i in 10:draw_rect(SCREEN.grow(-i*7),Color(1,.08,.04,game.flash*(.52-.052*i)),false,7.)
	slash(652,18,123,46,SHADE)
	var sec=ceili(minf(game.remaining,game.duration()))
	var countdown=game.remaining-game.duration()
	if !game.solo and countdown>-.64:
		var start=countdown<=0.
		var age=-countdown if start else ceilf(countdown)-countdown
		var strength=1.-smoothstep(.0,.32,age)
		var size_px=roundi(77.+strength*27.*game.cfg.shake)
		var c=Color(GOLD if start else W,1.-smoothstep(.28,.64,age) if start else 1.)
		var label="GO !" if start else str(ceili(countdown))
		for side in [-1,1]:
			var x=718+side*(104+strength*22)
			draw_line(Vector2(x-side*32,210),Vector2(x+side*54,210),Color(RED,c.a),4.)
		mid(label,724,238,size_px,Color(INK,c.a),I)
		mid(label,720,234,size_px,c,I)
	mid("%02d:%02d"%[sec/60,sec%60],720,52,29,W if sec>30 else HOT,I)
	slash(30,27,269,36,SHADE)
	if game.team_play():
		var side=game.net.teams.get(game.mine,1)-1
		Teams.hud(self,game.net)
		text("KASUMI    /    ÉQUIPE "+Teams.NAMES[side],51,51,15,Teams.COLORS[side])
	else:text("KASUMI    /    "+("ENTRAÎNEMENT" if game.solo else "MÊLÉE"),55,51,15,W)
	if !game.solo and !game.net.hosting and game.net.ping_ms>=0:
		var ms=game.net.ping_ms
		var transport="DIRECT" if game.net.using_direct(1) else ("CLOUDFLARE" if game.net.cloud_room else "LOCAL")
		text("%s    %d ms"%[transport,ms],307,51,14,W if ms<115 else GOLD)
	for j in game.feed.size():
		var line=game.feed[j]
		if now<line[1]:
			slash(1004,26+j*36,390,32,SHADE)
			right(line[0],1389,48+j*36,16,W,B,370)

	if game.last_standing() and Survival.hud(self,players,player):
		if Input.is_key_pressed(KEY_TAB):ranking(players,true)
		return
	if player.respawn<=0:
		if game.last_standing():draw_set_transform(Vector2(0,20))
		combat_feedback(now,players)
		if game.last_standing():draw_set_transform(Vector2.ZERO)
	var center=game.arena.crosshair
	var gap=6+player.charge*10
	if player.get("tusk",0)>0 and player.respawn<=0:
		var tint=Color(P.COLORS[S.TUSK])
		for j in 5:
			slash(center.x-38+j*16,center.y+35,12,6,tint if j<player.tusk else SHADE,2.)
		mid("TUSK  ·  %.1f s"%player.tusk_time,center.x,center.y+62,14,tint,I,150)
	elif player.get("rasengan",0.)>0. and player.respawn<=0:
		var tint=Color(P.COLORS[S.RASENGAN])
		slash(center.x-40,center.y+35,80,4,SHADE,2.)
		slash(center.x-40,center.y+35,80*player.rasengan/S.RASENGAN_TIME,4,tint,2.)
		mid(("RASENGAN  ·  %.1f s"%player.rasengan).replace(".",","),center.x,center.y+58,14,tint,I,165)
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
	if player.get("barrage_locked",false):effects.append("PRIS DANS LE BARRAGE")
	if player.get("pin",0.)>0:effects.append("PLAQUÉ AU MUR" if player.get("pin_normal",Vector3.ZERO)!=Vector3.ZERO else "PLAQUÉ AU SOL")
	if player.get("rewind",0.)>0:effects.append("RETOUR")
	if !effects.is_empty():
		slash(35,108,328,34,SHADE)
		mid("   /   ".join(effects),205,131,15,GOLD,I,315)
	# Vie et poing. La jauge de charge n’apparaît que pendant l’armement.
	var fraction=clampf(player.hp/100.,0.,1.)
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
	var ultimate=id in S.ULTIMATES
	var locked=cd>.02 or (ultimate and game.personal.ult<100)
	if id==16:locked=not game.personal.get("marked",false) and game.personal.get("kunai",0)==0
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
	if game.cfg.voice==0:
		draw_circle(Vector2(x-30,y-27),12,INK,true,-1.,true)
		mid("F" if slot==4 else str(slot+1),x-30,y-21,15,W,I,24)
	var label=P.NAMES[id]
	var lines=["Répulsion","céleste"] if id==S.CELESTIAL else [label]
	if id==16:
		var blades=game.personal.get("kunai",0)
		lines.append("X  ·  %d/3"%blades)
		for j in 3:
			draw_circle(Vector2(x-11+j*11,y-44),3.7,line if j<blades else Color(FADE,.4),true,-1.,true)
		if game.personal.get("marked",false):
			draw_arc(center,radius+4,0.,TAU,48,line,2.,true)
	if id==S.ASTRE:lines=["Naissance de","l’astre divin"]
	elif ultimate and id!=S.RIKA:lines=["Sphère de","l’espace infini"] if id==13 else (["Paume des","mille mains"] if id==15 else Array(label.split(" ")))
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
			var label="PLAQUÉ AU MUR" if victim.get("pin_normal",Vector3.ZERO)!=Vector3.ZERO else "PLAQUÉ AU SOL"
			mid(("%s   %.1f s"%[label,victim.pin]).replace(".",","),720,205,15,GOLD,I)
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
		var cause={P.NAMES[13]:"Sphère",P.NAMES[15]:"Mille mains",P.NAMES[S.ASTRE]:"Astre divin"}.get(hit[1],hit[1])
		text(cause.to_upper(),867,y-3,14,Color(W,opacity),B,136)
	if now<game.result_end and game.result_line!="":
		var w=clampf(B.get_string_size(game.result_line,0,-1,18).x+51.,176.,650.)
		slash(715-w*.5,472,w,35,SHADE)
		mid(game.result_line,720,496,18,game.result_color,B,w)
	if now<game.taken_end:
		slash(53,604,290,38,SHADE)
		text(game.taken,71,630,18,HOT,I,268)
