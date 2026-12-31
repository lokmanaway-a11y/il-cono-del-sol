extends Control
const COVER=preload("res://cover.png")
const EMBLEM=preload("res://embleme.png")
const TITLE=preload("res://OpenSans-ExtraBoldItalic.ttf")
const TEXT=preload("res://OpenSans-Bold.ttf")
const ORANGE=Color("ff482f")
const GOLD=Color("ffbe67")
const WHITE=Color("fff3db")
const PALE=Color("cecbd4")
const PLAY=Rect2(52,367,314,63)
const SKIP=Rect2(52,449,165,36)
const BACK=Rect2(228,449,202,36)
var path=OS.get_executable_path().get_base_dir().path_join("etat.json")
var data={"State":"check"}
var time=0.
var tick=0.
var confirm=false
var selected=0
var hover=-1
var artwork:Texture2D=COVER
var checked_art:=false
# Le téléchargement peut finir avant la première image de Godot. Garder
# une trace lisible des étapes réalisées sans ralentir la mise à jour.
var latest={"State":"check"}
var phase_age:=0.
var fill:=0.
const CHECK_TIME:=.55
const TRANSFER_TIME:=.68
const INSTALL_TIME:=.48

func present(dt:float):
	phase_age+=minf(dt,.1)
	var state:String=latest.State
	if state=="error":
		data=latest
		return
	if data.State=="check" and phase_age<CHECK_TIME:return
	if state=="updated" or state=="verify":
		if data.State=="check" or (data.State=="download" and phase_age<TRANSFER_TIME):
			# Présenter le volume réellement reçu, même si la lecture du
			# fichier d'état a sauté une phase de transfert très courte.
			state="download"
		elif data.State=="download" or (data.State=="verify" and phase_age<INSTALL_TIME):
			state="verify"
	if data.State!=state:
		phase_age=0.
		if state=="download":fill=0.
	data=latest.duplicate()
	data.State=state
	if state=="download":
		var fraction=clampf(float(data.Done)/maxf(1.,data.Total),0.,1.)
		fill=move_toward(fill,fraction,dt*2.)
	if state in ["ready","updated"]:refresh_art()


func refresh_art():
	# Attendre la validation et la fin du remplacement du PCK sous Windows.
	# Le lanceur quitte avant tout retour à la version précédente.
	if checked_art or data.State not in ["ready","updated"]:return
	checked_art=true
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not ProjectSettings.load_resource_pack(args[0],false):return
	var art:="res://art/cover.png"
	if ResourceLoader.exists(art):
		var candidate=load(art)
		if candidate is Texture2D:artwork=candidate


func _ready():
	# La fenêtre tourne dans le moteur Accueil.exe, distinct du lanceur.
	if DisplayServer.get_name()!="headless":
		DisplayServer.set_icon(EMBLEM.get_image())
	if OS.has_feature("editor") and OS.has_environment("KASUMI_PREVIEW"):
		path=OS.get_environment("KASUMI_PREVIEW")

func _process(dt):
	time+=dt
	tick-=dt
	if tick<=0.:
		tick=.05
		if FileAccess.file_exists(path):
			var result=JSON.parse_string(FileAccess.get_file_as_string(path))
			if result is Dictionary and result.has("State"):
				latest=result
	present(dt)
	hover=button(get_local_mouse_position())
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if hover>=0 else Control.CURSOR_ARROW
	queue_redraw()

func button(p):
	if PLAY.has_point(p) and (confirm or data.State in ["error","ready","updated"]):return 0
	if not data.get("Version","").is_empty() and SKIP.has_point(p) and data.State!="verify":return 1
	if not confirm and data.State in ["error","ready","updated"] and not data.get("Previous","").is_empty() and data.Previous!=data.Version and BACK.has_point(p):return 2
	return -1

func act(id):
	if id==2:
		confirm=true
		selected=0
	elif id==1:
		if confirm:confirm=false
		else:get_tree().quit(21)
	elif id==0:
		if confirm:get_tree().quit(23)
		elif data.State=="error":get_tree().quit(22)
		elif data.State in ["ready","updated"]:get_tree().quit(20)

func _input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:act(button(e.position))
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if confirm:confirm=false
			else:get_tree().quit()
		if e.keycode==KEY_TAB:
			for i in 3:
				selected=(selected+1)%3
				if button([PLAY,SKIP,BACK][selected].get_center())>=0:break
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			act(button([PLAY,SKIP,BACK][selected].get_center()))

func label(x,y,s,size,col=WHITE,font=TEXT):
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func slant(x,y,w,h,tint,cut=12.):
	draw_colored_polygon(PackedVector2Array([Vector2(x+cut,y),Vector2(x+w,y),Vector2(x+w-cut,y+h),Vector2(x,y+h)]),tint)

func units(n):
	return ("%.2f Mo"%(n/1000000.)).replace(".",",") if n>=1000000 else "%.0f Ko"%(n/1000.)

func _draw():
	draw_texture_rect(artwork,Rect2(0,0,960,540),false)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(600,0),Vector2(600,540),Vector2(0,540)]),PackedColorArray([Color("0c0e1afe"),Color("0c0e1a00"),Color("0c0e1a00"),Color("0c0e1afe")]))
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(456,0),Vector2(328,540),Vector2(0,540)]),Color("0b0e1cb3"))
	draw_texture_rect(EMBLEM,Rect2(46,17,77,77),false)
	label(137,61,"K A S U M I     /     L A N C E U R",15,GOLD)
	label(47,146,"IL CONO",69,WHITE,TITLE)
	label(47,211,"DEL SOL",69,WHITE,TITLE)
	slant(48,225,96,6,ORANGE,3)
	var local=data.get("Version","")
	var state=data.State
	var main="Vérification des mises à jour"
	var sub="Contrôle du jeu et du catalogue GitHub"
	var action="VÉRIFICATION"
	var rate=0.
	var ready=state in ["ready","updated"]
	if state=="download":
		main=("Correctif reçu" if data.Done==data.Total else "Téléchargement") + "   /   "+data.Target
		sub=units(data.Done)+" / "+units(data.Total)
		if data.Rate>0.:sub+="     •     "+units(data.Rate)+"/s"
		rate=fill
		action="TÉLÉCHARGEMENT"
	elif state=="verify":
		main=("Installation vérifiée" if latest.State=="updated" else "Installation") + "   /   "+data.Target
		sub="Intégrité du jeu vérifiée" if latest.State=="updated" else "Contrôle de l’intégrité du jeu"
		action="INSTALLATION"
		rate=1.
	elif ready:
		main="Jeu à jour" if state=="ready" else "Mise à jour installée"
		sub="Version "+local
		if state=="updated":sub+="     •     Correctif de "+units(data.Done)
		else:sub+="     •     Aucun téléchargement"
		rate=1.
		action="JOUER"
	elif state=="error":
		main="Mise à jour indisponible"
		sub=data.get("Info","Vérifie ta connexion.")
		action="RÉESSAYER"
	if confirm:
		main="Revenir à la "+data.Previous+" ?"
		sub="Le jeu démarrera hors ligne."
		action="RESTAURER"
	label(53,276,main,21)
	label(53,305,sub,13,PALE)
	slant(52,326,352,7,Color("3d394b"),3)
	if rate>0.:slant(52,326,maxf(rate*352,4.),7,GOLD if ready else ORANGE,3)
	if state=="check":slant(52+absf(fmod(time*430.,552.)-276.),326,76,7,ORANGE,3)
	var active=button(PLAY.get_center())==0
	slant(52,367,314,63,(GOLD if hover==0 else ORANGE) if active else Color("313142"))
	label(79,408,action,27 if active else 21,Color("12131f") if hover==0 else WHITE,TITLE)
	if active:slant(332,387,11,23,Color("161627") if hover==0 else WHITE,6)
	if button(SKIP.get_center())==1:label(54,473,"ANNULER" if confirm else "JOUER HORS LIGNE",14,GOLD if hover==1 else WHITE)
	if button(BACK.get_center())==2:label(230,473,"REVENIR À LA "+data.Previous,14,GOLD if hover==2 else PALE)
	if selected>0 and button([PLAY,SKIP,BACK][selected].get_center())>=0:
		var b=[PLAY,SKIP,BACK][selected]
		draw_line(b.position+Vector2(0,32),b.position+Vector2(131,32),GOLD,2.)
