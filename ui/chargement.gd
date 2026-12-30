extends RefCounted
# Forme commune au démarrage, aux préparatifs et à l'attente réseau.
# Si on ne connaît pas la durée, on affiche un trait mobile, jamais un faux %.
const FONT=preload("res://art/OpenSans-Bold.ttf")
const INK=Color("090d1bf0")
const LIGHT=Color("fff1d2")
const RED=Color("ff412e")
static func band(panel:Control,pos:Vector2,width:float,height:float,col:Color):
	var a=Vector2(5.,-height)
	var b=Vector2(width,0.)
	panel.draw_colored_polygon(PackedVector2Array([pos,pos+a,pos+a+b,pos+b]),col)
static func draw(panel:Control,label:String,pos:Vector2,w:float,p:float=-1.):
	band(panel,pos+Vector2(-16,14),w+33,61,INK)
	panel.draw_string(FONT,pos+Vector2(4,-17),label,HORIZONTAL_ALIGNMENT_LEFT,w-55,15,LIGHT)
	band(panel,pos,w,6,Color("3a3447"))
	if p<0.:
		var offset=.5-.5*cos(Time.get_ticks_msec()*.006)
		band(panel,pos+Vector2(offset*w*.77,0),w*.23,6,RED)
		return
	p=clampf(p,0.,1.)
	panel.draw_string(FONT,pos+Vector2(0,-17),"%d %%"%floori(100.*p),HORIZONTAL_ALIGNMENT_RIGHT,w,15,LIGHT)
	if p>0.:
		band(panel,pos,w*p,6,RED)
		band(panel,pos+Vector2(w*p-4,0),4,6,LIGHT)

static func opening(panel:Control,label:String,p:float):
	panel.draw_rect(Rect2(0,0,1440,810),Color("0c0f1c"))
	band(panel,Vector2(0,386),1440,3,RED)
	panel.draw_string(preload("res://art/OpenSans-ExtraBoldItalic.ttf"),Vector2(406,371),"IL CONO DEL SOL",HORIZONTAL_ALIGNMENT_CENTER,628,70,LIGHT)
	draw(panel,label,Vector2(444,473),552,p)
