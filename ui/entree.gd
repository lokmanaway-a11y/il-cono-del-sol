extends Control
# Interlude de sélection. L'écran demandé est déjà actif en dessous.
# L'animation ne suspend ni la simulation, ni les entrées, ni le réseau.
const Actor=preload("res://art/actor.gd")
const DISPLAY=preload("res://art/OpenSans-ExtraBoldItalic.ttf")
const LABEL=preload("res://art/OpenSans-Bold.ttf")
const PAPER=Color("fff0d3")
const INK=Color("0c0f1c")
const SCENES={
	"loadout":["ENTRAÎNEMENT","SOLO","Sprint_Loop",.66],
	"create":["CRÉER UN SALON","HÔTE","NinjaJump_Idle_Loop",.62],
	"join":["REJOINDRE","INVITÉ","Slide_Loop",.62],
	"gallery":["MOUVEMENTS","DOJO","WallRun_R_Loop",.60],
	"game":["KASUMI","COMBAT","Sprint_Loop",.58]
}
var age=0.
var page=""
var pass_data=[]
var elapsed=1.
var portrait:SubViewport
var hero
var rush=AudioStreamPlayer.new()
var accent=Color("f33626")
var subtitle=""
var light_motion=false
var controller

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1440,810)
	z_index=12
	add_child(rush)
	close()

func close():
	if is_instance_valid(portrait):portrait.queue_free()
	portrait=null
	hero=null
	hide()
	set_process(false)

func start(previous,destination,game):
	close()
	var opens=previous=="title" and destination in ["loadout","create","join","gallery"]
	var fight=destination=="game" and previous in ["loadout","lobby","waiting"]
	if not opens and not fight:return
	if DisplayServer.get_name()=="headless":return
	controller=game
	page=destination
	pass_data=SCENES[page]
	age=0.
	elapsed=0.
	light_motion=game.cfg.shake<=.01
	accent=Color(["ee372b","15b3b0","e28429","d4386a","ee372b","be813c"][game.cfg.skin])
	subtitle=pass_data[1] if not fight else ("ENTRAÎNEMENT" if game.solo else "CHACUN POUR SOI")
	if not light_motion:
		rush.bus=&"Effets"
		rush.stream=preload("res://art/audio/knife_slice.ogg") if fight else preload("res://art/audio/cloth_3.ogg")
		rush.pitch_scale=.84 if fight else 1.18
		rush.volume_db=-17.
		rush.play()
		if not fight:build_portrait(game.cfg.skin)
	show()
	set_process(true)
	queue_redraw()

func build_portrait(skin):
	portrait=SubViewport.new()
	portrait.transparent_bg=true
	portrait.own_world_3d=true
	portrait.size=Vector2i(528,528)
	portrait.msaa_3d=Viewport.MSAA_2X
	portrait.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(portrait)
	var cam=Camera3D.new()
	portrait.add_child(cam)
	cam.position=Vector3(0,.96,4.)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.34
	for side in 2:
		var lamp=DirectionalLight3D.new()
		portrait.add_child(lamp)
		lamp.rotation_degrees=Vector3(-23,-34,0) if not side else Vector3(-12,163,0)
		lamp.light_color=PAPER if not side else Color("ffa069")
		lamp.light_energy=1.4 if not side else 2.
	hero=Actor.new()
	portrait.add_child(hero)
	hero.build(skin)
	pose()

func pose():
	hero.rotation.y=-2.46+.28*(1.-elapsed)
	hero.preview(pass_data[2],fposmod(.21+age*(1.72 if page=="loadout" else .85),1.))
	# Les prises de glissade et de saut n'ont pas la même hauteur de bassin.
	hero.position.y=clampf(1.05-hero.body.position.y,-.46,.44)

func _process(dt):
	age+=minf(dt,.06)
	elapsed=age/(.2 if light_motion else float(pass_data[3]))
	if elapsed>=1.:
		close()
		return
	if is_instance_valid(hero):pose()
	queue_redraw()

func bar(x,y,w,h,c,lean=0.):
	draw_colored_polygon(PackedVector2Array([Vector2(x+lean,y),Vector2(x+lean+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),c)

func _draw():
	if not visible:return
	var t=elapsed
	if page=="game" and t<.69:
		var fraction=controller.preparation.fraction()*.7
		if controller.playing:fraction+=.15
		if not controller.state.is_empty():fraction+=.15
		preload("res://ui/chargement.gd").draw(self,"KASUMI    /    CARTE" if fraction<.99 else "KASUMI    /    PRÊT",Vector2(937,764),421,fraction)
	if light_motion:
		draw_rect(Rect2(0,0,1440,810),Color(.035,.045,.089,.42*(1.-t)))
		return
	var enter=pow(1.-clampf(t/.29,0.,1.),3.)
	var leave=pow(clampf((t-.65)/.35,0.,1.),3.)
	var alpha=1.-smoothstep(.76,1.,t)
	var dx=-1810.*enter+1890.*leave
	draw_rect(Rect2(0,0,1440,810),Color(.022,.032,.064,(.64 if hero else .36)*alpha))
	var base=387. if hero else 528.
	draw_set_transform(Vector2(dx,base),-.052)
	bar(-300,-97,2160,202,INK,86.)
	bar(-250,-110,2010,6,accent,4.)
	bar(-120,110,1900,2,PAPER,2.)
	var x=(603. if hero else 505.)+25.*t
	for j in 17:
		var streak=fposmod(j*129.-t*(970.+300.*(j%3)),1940.)-210.
		var y=-92.+fposmod(j*61.5,179.)
		bar(streak,y,25.+(j*31%179),.85+(j%3),Color(accent,.24),9.)
	if hero and is_instance_valid(portrait):
		var mid=Vector2(384.+60.*t,4.)
		draw_circle(mid,166.,accent,true,-1,true)
		draw_arc(mid,178.,.35,4.76,80,PAPER,2.,true)
		draw_arc(mid,189.,4.68,5.63,28,accent,4.,true)
		var tex=portrait.get_texture()
		var frame=Rect2(mid-Vector2(266,261),Vector2(532,532))
		draw_texture_rect(tex,Rect2(frame.position-Vector2(15,1),frame.size),false,Color(.02,.02,.045,.52))
		draw_texture_rect(tex,frame,false)
	for j in 3:bar(x+float(j)*13,-48,8,19,accent,7.)
	draw_string(LABEL,Vector2(x+52,-31),subtitle,HORIZONTAL_ALIGNMENT_LEFT,625,22,PAPER)
	var label=pass_data[0]
	var size_px=72 if hero else 85
	draw_string(DISPLAY,Vector2(x+4,58),label,HORIZONTAL_ALIGNMENT_LEFT,790,size_px,accent)
	draw_string(DISPLAY,Vector2(x,54),label,HORIZONTAL_ALIGNMENT_LEFT,790,size_px,PAPER)
	draw_set_transform(Vector2.ZERO)
