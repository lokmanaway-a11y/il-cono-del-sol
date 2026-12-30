extends RefCounted

# Couleur ET silhouette distinguent les camps, même à faible saturation.
const NAMES=["SOLEIL","LUNE"]
const COLORS=[Color("ffb347"),Color("75dcff")]
const DARK=[Color("412632"),Color("192944")]
const PALE=Color("fff1d2")
const INK=Color("0c1020")

static func crest(ui,center:Vector2,team:int,r:float,bg:Color):
	var col=COLORS[team-1]
	if team==1:
		ui.draw_circle(center,r*.59,col,true,-1.,true)
		for j in 8:
			var dir=Vector2.RIGHT.rotated(TAU*j/8.)
			ui.draw_line(center+dir*r*.73,center+dir*r*1.1,col,maxf(1.45,r*.16),true)
	else:
		ui.draw_circle(center,r*.92,col,true,-1.,true)
		ui.draw_circle(center+Vector2(.33,-.27)*r,r*.73,bg,true,-1.,true)

static func mode(ui,net):
	# Les invités voient le choix de l’hôte sans bouton inactif.
	if net.hosting:
		for j in 2:
			var current=net.team_mode==(j==1)
			var x=477 if j==0 else 680
			var w=194 if j==0 else 315
			var over=ui.active(Rect2(x,55,w,50),net.set_team_mode.bind(j==1))
			var bg=ui.RED if current else PALE if over else ui.PANEL
			ui.slash(x,55,w,50,bg)
			ui.mid("MÊLÉE" if j==0 else "MATCH PAR ÉQUIPES",x+w*.5+6,88,21,INK if over and !current else PALE,ui.I,w-9)
	else:
		ui.text("MATCH PAR ÉQUIPES" if net.team_mode else "MÊLÉE",517,92,27,ui.GOLD,ui.I)
	if !net.team_mode:return
	var side=net.teams.get(net.mine,1)
	var over=ui.active(Rect2(88,571,281,43),net.switch_team)
	ui.slash(88,571,281,43,COLORS[side-1] if over else ui.PANEL)
	ui.mid("CHANGER DE CAMP",232,600,19,INK if over else COLORS[side-1],ui.I)
	var a=net.teams.values().count(1)
	var b=net.teams.values().count(2)
	var bad=absi(a-b)>1 or mini(a,b)<=(1 if net.bots else 0)
	ui.text("ÉQUILIBREZ LES CAMPS" if bad else "SANS TIR ALLIÉ",402,598,16,ui.HOT if bad else ui.W,ui.I)
	ui.right("%d  vs  %d"%[a,b],771,600,21,ui.W,ui.I,125)
	if net.bots:ui.text("+ 1 IA par camp",407,620,14,ui.FADE)

static func team_list(ui,net):
	var ids=net.roster.keys()
	ids.sort_custom(func(a,b):
		var x=net.teams.get(a,1)
		var y=net.teams.get(b,1)
		return a<b if x==y else x<y)
	var y=205
	for id in ids:
		var d=net.roster[id]
		var side=net.teams.get(id,1)
		var col=COLORS[side-1]
		var bg=DARK[side-1].lightened(.12) if id==net.mine else DARK[side-1]
		ui.rect(88,y,690,39,bg)
		ui.rect(88,y,4,39,col)
		crest(ui,Vector2(116,y+19),side,11.,bg)
		ui.text(NAMES[side-1],136,y+26,15,col,ui.I)
		ui.text(d.nick,224,y+26,18,PALE,ui.B,199)
		if id==1:ui.text("HÔTE",428,y+25,12,ui.GOLD)
		var skin=ui.game.cfg.skin if id==net.mine else d.skin
		ui.text(ui.Actor.Rig56.NAMES[skin].to_upper(),490,y+26,16,col,ui.I)
		if net.hosting and net.using_direct(id):ui.right("DIRECT",625,y+25,13,Color("79f6ca"))
		if d.ready:ui.check_mark(665,y+19,Color("79f6ca"))
		ui.right("PRÊT" if d.ready else "EN ATTENTE",757,y+26,16,Color("79f6ca") if d.ready else ui.FADE)
		y+=45

static func hud(ui,net):
	var mine=net.teams.get(net.mine,1)
	for j in 2:
		var x=491 if j==0 else 797
		ui.slash(x,21,145,40,DARK[j])
		crest(ui,Vector2(x+24,41),j+1,11.,DARK[j])
		ui.text(NAMES[j],x+42,47,15,COLORS[j],ui.I)
		ui.right(net.round_wins.get(j+1,0) if net.one_life else net.team_scores[j],x+137,49,22,PALE,ui.I,41)
		if mine==j+1:ui.slash(x,60,145,3,COLORS[j],1.)
	var arena=ui.game.arena
	var cam=arena.camera
	# Repère d'allié uniquement. Il suit l'avatar interpolé à l'écran.
	for id in arena.actors:
		if id==net.mine or net.teams.get(id,0)!=mine:continue
		var actor=arena.actors[id]
		if not actor.visible:continue
		var pos=actor.global_position+Vector3.UP*2.15
		if cam.is_position_behind(pos):continue
		var p=cam.unproject_position(pos)
		if p.y<91 or p.y>665 or absf(p.x-720.)>670.:continue
		ui.draw_circle(p,12.,INK,true,-1.,true)
		crest(ui,p,mine,8.,INK)
		ui.draw_colored_polygon(PackedVector2Array([p+Vector2(-5,12),p+Vector2(5,12),p+Vector2(0,18)]),COLORS[mine-1])

static func board(ui,ids,data,live):
	var g=ui.game
	var net=g.net
	var scores=[net.round_wins.get(1,0),net.round_wins.get(2,0)] if net.one_life else net.team_scores
	var verdict="MATCH NUL"
	if scores[0]!=scores[1]:verdict="VICTOIRE   /   "+NAMES[0 if scores[0]>scores[1] else 1]
	# Le départ du dernier humain d’un camp termine la partie, même avec IA.
	if not live:
		var humans=[0,0]
		for id in ids:
			if id>0:humans[net.teams[id]-1]+=1
		if 0 in humans:verdict="FORFAIT   /   "+NAMES[humans.find(0)]
	ui.header("CLASSEMENT" if live else verdict,"KASUMI    /    SURVIE PAR ÉQUIPES" if net.one_life else "KASUMI    /    MATCH À MORT PAR ÉQUIPES")
	for j in 2:
		var x=109+j*636
		var col=COLORS[j]
		ui.slash(x,178,566,88,DARK[j],21.)
		ui.slash(x,262,566,4,col,1.)
		crest(ui,Vector2(x+54,220),j+1,24.,DARK[j])
		ui.text(NAMES[j],x+98,233,38,col,ui.I)
		ui.right("MANCHES" if net.one_life else "ÉLIMINATIONS",x+426,227,16,ui.FADE,ui.I,182)
		ui.right(scores[j],x+538,239,52,PALE,ui.I,168)
		ui.text("JOUEUR",x+28,313,15,ui.FADE)
		ui.right("ÉLIM.",x+443,313,15,ui.FADE)
		ui.right("MORTS",x+535,313,15,ui.FADE)
		var y=328
		for id in ids:
			if net.teams.get(id,0)!=j+1:continue
			ui.slash(x,y,566,53,DARK[j] if id==g.mine else ui.PANEL)
			if id==g.mine:ui.slash(x,y,5,53,col)
			ui.text(data[id].get("nick",g.nick(id)),x+28,y+35,21,col if id==g.mine else PALE,ui.B,330)
			ui.right(data[id].kills,x+443,y+36,23,PALE,ui.I,90)
			ui.right(data[id].deaths,x+535,y+36,22,ui.FADE,ui.I,90)
			y+=61
