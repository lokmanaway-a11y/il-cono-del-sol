extends Control
# Étage −1. Le geste est lu uniquement en partie, dans le repère du viseur.
const DANCES=preload("res://art/emotes.gd").DANCES
const B=preload("res://art/OpenSans-Bold.ttf")
const I=preload("res://art/OpenSans-ExtraBoldItalic.ttf")
const SECTOR=TAU/9.
const FIRE=Color("f33626")
const HOT=Color("ff6853")
const GOLD=Color("ffc16e")
const INK=Color("0d111e")
const LIGHT=Color("fff1d2")
const POSES=[
  [ 5,-38, 4,-24,-4, 4, -21,-13,-31,-28, 22,-30, 18,-47, -20,22,-29,42, 16,18, 8,40],
  [-3,-36,-3,-23, 3, 5, -19,-35,-16,-53, 17,-11, 33,-20, -14,20,-20,43, 13,24,24,43],
  [ 7,-39, 3,-24,-4, 4, -20,-13,-33,-18, 14, -5, 28,-21, -19,27,-39,20, 20, 4,18,26],
  [12,-32, 6,-18,-7, 7, -22,-16,-39,-18, 24,-24, 42,-25, -23,21,-40,35, 18,16,24,40],
  [-8,-33,-5,-19, 3, 6, -23, -8, -8,  1, 15,-34,  1,-47, -19,18,-32,39, 20,21,34,41],
  [19,-24, 9,-14,-13,4,  -1,  1, 16, 13, 26, -1, 20, 16, -24,21,-20,40, 10,17, 0,39],
  [-7,-35,-5,-21, 4, 6, -23,-20,-34, -6, 14,-13, 31,-24, -10,21,10,37, 22,16,38,10],
  [ 4,-34, 4,-19, 0, 7, -21,-11,-18,  4, 19, -5, 35, -5, -19,22,-31,42, 23,16,22,43],
  [-11,-36,-7,-22,5,4, -27,-20,-39,-9, 13,-26,34,-17, -10,22,11,43, 21,18,33,36]
 ]
var director
var opened:=false
var show_wheel:=false
var touch:=false
var touch_id:=-1
var chosen:=-1
var moved:=false
var started:=0
var cursor:=Vector2.ZERO
var last:=0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_dt):
	if not director:return
	var playing:bool=director.game.screen=="game" and director.game.playing
	if opened:
		if not playing or not director.can_start():
			cancel()
		elif not show_wheel and Time.get_ticks_msec()-started>=100:
			show_wheel=true
			queue_redraw()
	var draw_button:=playing and DisplayServer.is_touchscreen_available()
	visible=draw_button or opened
	if draw_button:queue_redraw()

func radius()->float:return minf(size.x*.46,size.y*.37)
func button()->Rect2:return Rect2(size.x-176.,size.y-156.,144.,64.)

func open(tactile:bool):
	started=Time.get_ticks_msec()
	opened=true
	touch=tactile
	moved=false
	touch_id=-1
	show_wheel=touch
	chosen=-1
	cursor=Vector2.ZERO
	show()
	queue_redraw()

func cancel():
	opened=false
	show_wheel=false
	chosen=-1
	touch=false
	touch_id=-1
	queue_redraw()

func point(delta:Vector2):
	var r=radius()
	cursor=delta if touch else delta.limit_length(.75*r)
	var dist=cursor.length()
	chosen=-1
	if dist>r*(.41 if touch else .14) and (not touch or dist<=r):
		chosen=posmod(roundi(atan2(cursor.x,-cursor.y)/SECTOR),9)
		show_wheel=true
		moved=true
	queue_redraw()

func choose(id:int):
	if director.request(id):last=id

func close():
	var id=chosen
	var tap=not moved and not touch and Time.get_ticks_msec()-started<190
	cancel()
	if id>=0:choose(id)
	elif tap:
		if director.local_active():director.request(-1)
		else:choose(last)

func consume(event:InputEvent)->bool:
	var field=get_viewport().gui_get_focus_owner()
	if field is LineEdit or field is TextEdit:return false
	if event is InputEventKey:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if event.keycode==KEY_ESCAPE and opened:
			if event.pressed:cancel()
			return true
		if key==KEY_H and not touch:
			if event.pressed and not event.echo and not opened and director.can_start():open(false)
			elif not event.pressed and opened:close()
			return true
		if event.pressed and key>=KEY_1 and key<=KEY_9 and Input.is_key_pressed(KEY_TAB):
			if not event.echo:
				cancel()
				choose(key-KEY_1)
			return true
	if event is InputEventScreenTouch:
		if not opened and event.pressed and button().has_point(event.position):
			if director.local_active():director.request(-1)
			elif director.can_start():
				open(true)
				touch_id=event.index
			return true
		if opened and touch and touch_id in [-1,event.index]:
			if event.canceled:cancel()
			elif event.pressed:
				touch_id=event.index
				point(event.position-size*.5)
			elif touch_id==event.index:
				if not moved and button().has_point(event.position):touch_id=-1
				else:
					point(event.position-size*.5)
					close()
			return true
	if event is InputEventScreenDrag and touch and touch_id==event.index:
		point(event.position-size*.5)
		return true
	if opened and event is InputEventMouseMotion:
		if not touch:point(cursor+event.relative)
		return true
	if opened and event is InputEventMouseButton:
		return event.pressed
	return false

func label(text:String,origin:Vector2,px:int,col:Color,width:float,font=B):
	while px>9 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
	draw_string(font,origin-Vector2(width*.5,0),text,HORIZONTAL_ALIGNMENT_CENTER,width,px,col)

func limb(a:Vector2,b:Vector2,w:float,c:Color):
	draw_line(a,b,c,w,true)
	draw_circle(a,w*.5,c,true,-1,true)
	draw_circle(b,w*.5,c,true,-1,true)

func silhouette(id:int,at:Vector2,c:Color):
	var v=POSES[id]
	var joints=PackedVector2Array()
	for i in range(0,22,2):joints.append(at+Vector2(v[i],v[i+1])*.94)
	var hip=joints[2]
	var shoulder=joints[1]
	draw_circle(joints[0],8.,c,true,-1,true)
	limb(joints[0],shoulder,7.,c)
	limb(hip,shoulder,16.,c)
	limb(shoulder+Vector2(-9,0),shoulder+Vector2(9,0),9.,c)
	for j in 4:
		var leg=j>=2
		var b=joints[j*2+3]
		var tip=joints[j*2+4]
		var sign_x=-1. if j%2==0 else 1.
		limb((hip if leg else shoulder)+Vector2(sign_x*(5 if leg else 9),0),b,10. if leg else 7.,c)
		limb(b,tip,8. if leg else 6.4,c)
		if leg:limb(tip,tip+Vector2(sign_x*6,2),6.,c)
		else:draw_circle(tip,4.,c,true,-1,true)

func slash(x:float,y:float,w:float,h:float,col:Color,lean:=7.):
	draw_colored_polygon(PackedVector2Array([Vector2(x+lean,y),Vector2(x+w+lean,y),Vector2(x+w,y+h),Vector2(x,y+h)]),col)

func fan(a:float,b:float,inner:float,outer:float,col:Color):
	var shape=PackedVector2Array()
	for j in 25:shape.append(Vector2.from_angle(lerpf(a,b,j/24.))*outer)
	for j in 25:shape.append(Vector2.from_angle(lerpf(b,a,j/24.))*inner)
	draw_colored_polygon(shape,col)

func _draw():
	if not director or director.game.screen!="game":return
	if not show_wheel:
		if DisplayServer.is_touchscreen_available():
			var box=button()
			slash(box.position.x,box.position.y,box.size.x,box.size.y,FIRE if director.local_active() else INK,14.)
			label("STOP" if director.local_active() else "DANSER",box.get_center()+Vector2(7,8),22,LIGHT,140,I)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("070916ad"))
	draw_set_transform(size*.5,0.,Vector2.ONE*radius()/300.)
	draw_circle(Vector2.ZERO,292.,Color("080918bd"),true,-1.,true)
	# Repères interrompus comme les graduations de recharge en combat.
	for i in 9:
		var angle=i*SECTOR-PI*.5
		var sel=i==chosen
		var dir=Vector2.from_angle(angle)
		var a=angle-SECTOR*.48
		var b=angle+SECTOR*.48
		draw_arc(Vector2.ZERO,296.,a,b,28,Color("ffcf8888") if sel else Color("fff1d23d"),1.4,true)
		var x=Vector2.from_angle(angle-SECTOR*.5)
		draw_line(x*286.,x*303.,GOLD if sel else Color("fff1d28d"),2.,true)
		if sel:continue
		fan(a,b,130.,280.,Color("202232f5") if i%2==0 else Color("191b2bf2"))
		fan(a,b,247.,280.,Color("0e12239d"))
		draw_arc(Vector2.ZERO,281.,a,b,30,Color("626373"),2.,true)
		draw_arc(Vector2.ZERO,130.,a,b,30,Color("85808a"),1.,true)
		silhouette(i,dir*195.+Vector2(2,3),Color("0c0c1a"))
		silhouette(i,dir*195.,LIGHT)
		label("%02d"%DANCES[i].slot,dir*264.+Vector2(0,6),17,GOLD,54,I)
	draw_circle(Vector2.ZERO,125.,INK,true,-1.,true)
	draw_arc(Vector2.ZERO,120.,-.41,2.52,88,Color("674041"),1.2,true)
	draw_arc(Vector2.ZERO,120.,2.74,5.86,88,Color("674041"),1.2,true)
	var title="DANSES"
	var info="Choisis un geste"
	if chosen>=0:
		var dance=DANCES[chosen]
		var angle=chosen*SECTOR-PI*.5
		var dir=Vector2.from_angle(angle)
		var a=angle-SECTOR*.482
		var b=angle+SECTOR*.482
		# La silhouette choisie sort de l’anneau sur un aplat vermillon.
		fan(a,b,129.,293.,FIRE)
		fan(a,b,252.,293.,Color("b71921"))
		fan(a,a+.032,129.,293.,HOT)
		fan(a,b,290.,295.,LIGHT)
		fan(a,b,297.,302.,FIRE)
		for j in 7:
			var cut=b-.045-.022*j
			fan(cut-.011,cut,222.+j*4.,288.,Color("ffb18357"))
		silhouette(chosen,dir*201.+Vector2(3,4),Color("901d27"))
		silhouette(chosen,dir*201.,LIGHT)
		label("%02d"%dance.slot,dir*271.+Vector2(0,7),20,LIGHT,54,I)
		draw_colored_polygon(PackedVector2Array([dir*135.,dir.rotated(-.074)*116.,dir.rotated(.074)*116.]),GOLD)
		title=dance.name.to_upper()
		info=dance.title+"  ·  "+("∞" if dance.loop else ("%.1f s"%dance.duration).replace(".",","))
	for j in 3:slash(-59.+j*7.,-79.,4.,14.,FIRE,4.)
	label("ÉMOTES",Vector2(11,-65),15,GOLD,86,I)
	label(title,Vector2(1,-17),31,Color("a82229"),210,I)
	label(title,Vector2(0,-19),31,LIGHT,210,I)
	label(info,Vector2(0,11),16,Color("e1ddea"),204)
	slash(-62,32,118,29,FIRE if chosen>=0 else Color("343649"))
	label(("RELÂCHE" if touch else "RELÂCHE  H") if chosen>=0 else "ANNULER",Vector2(0,53),15,LIGHT,111,I)
	if not touch:
		label("TAB  +  1 – 9",Vector2(0,87),13,GOLD,126,I)
	draw_set_transform(Vector2.ZERO)
