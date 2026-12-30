extends RefCounted

const Teams=preload("res://ui/equipes.gd")
const DANGER=Color("ff643f")

static func option(ui,net):
	var label="VIE UNIQUE" if net.one_life else "RÉAPPARITION"
	var over=net.hosting and ui.active(Rect2(1044,55,292,50),net.set_one_life.bind(!net.one_life))
	var col=ui.GOLD if net.one_life else ui.PANEL
	ui.slash(1044,55,292,50,ui.W if over else col)
	var ink=ui.INK if net.one_life or over else ui.W
	ui.mid(label,1181,88,21,ink,ui.I,232)
	if net.hosting:ui.text("›",1300,91,32,ink,ui.I)
	var rule="KASUMI    /    6 MIN"
	if net.one_life:rule="ÉCLIPSE    /    %d MANCHES GAGNANTES"%ui.game.survival.goal(net.team_mode)
	ui.right(rule+"    /    %d SUR 8"%net.roster.size(),778,187,15,ui.GOLD,ui.I,455)
	if not net.team_mode and net.bots:ui.text("2 IA rejoindront la mêlée.",92,648,16,ui.FADE)

static func hud(ui,players,p)->bool:
	var g=ui.game
	var net=g.net
	var grouped=g.team_play()
	var goal=g.survival.goal(grouped)
	var left=g.remaining
	var watching=g.survival.watching
	var pos=players.get(watching,p).pos
	var radius=g.survival.radius(left)
	var distance=g.survival.gap(pos,left)
	var outside=distance>0 or radius<=0.
	var danger=outside and not net.round_over and p.respawn<=0.
	var col=DANGER if danger else ui.GOLD
	var alive=0
	for other in players.values():
		if other.respawn<=0:alive+=1
	if not grouped:
		ui.slash(490,21,146,40,ui.SHADE)
		ui.mid("%d  EN VIE"%alive,568,48,18,ui.W,ui.I)
		ui.slash(797,21,145,40,ui.SHADE)
		for j in goal:
			var spot=Vector2(833+j*35,41)
			ui.draw_circle(spot,8.,ui.GOLD,j<net.round_wins.get(g.mine,0),2. if j>=net.round_wins.get(g.mine,0) else -1.,true)
	ui.slash(638,67,156,27,ui.SHADE,7.)
	ui.mid("MANCHE   %d  /  %d"%[net.round_no,2*goal-1],720,86,15,ui.GOLD,ui.I)
	if net.round_over:
		var id=net.round_winner
		var label="MANCHE NULLE"
		if id!=0:
			var who=Teams.NAMES[id-1] if grouped else g.nick(id).to_upper()
			label="MANCHE  /  "+who
		ui.slash(333,300,752,109,ui.SHADE,37.)
		ui.slash(334,407,751,4,ui.RED,1.)
		ui.mid(label,720,366,39,ui.W,ui.I,725)
		ui.mid("CLASSEMENT FINAL" if g.survival.outcome(net) else "PROCHAINE MANCHE",720,393,16,ui.GOLD,ui.B)
		return true
	# La flèche indique le centre de la zone sûre relativement à la caméra.
	var delta=g.survival.center-Vector2(pos.x,pos.z)
	var bearing=atan2(delta.x,-delta.y)+g.aim.x
	var dir=Vector2(sin(bearing),-cos(bearing))
	var origin=Vector2(66,174)
	ui.slash(36,148,204,53,ui.SHADE)
	ui.draw_circle(origin,17.,col,false,1.4,true)
	if delta.length()>.45:
		var tip=origin+dir*13.
		ui.draw_colored_polygon(PackedVector2Array([tip,origin-dir*6.+dir.orthogonal()*7.,origin-dir*3.,origin-dir*6.-dir.orthogonal()*7.]),col)
	else:ui.draw_circle(origin,5.,col)
	ui.text("HORS ZONE" if outside else "ZONE SÛRE",100,170,16,col,ui.I)
	ui.text(("Reviens · %d m"%ceili(distance)) if outside else ("Rayon · %d m"%ceili(radius)),100,191,15,ui.W)
	if danger:
		ui.draw_rect(ui.SCREEN,Color("ff3a246f"),false,14.)
		ui.mid("HORS ZONE",720,582,24,ui.INK,ui.I)
		ui.mid("HORS ZONE",720,580,24,DANGER,ui.I)
	if p.respawn<=0.:return false
	ui.slash(467,668,493,74,ui.SHADE,18.)
	ui.mid("SPECTATEUR    /    "+g.nick(watching) if watching else "ÉLIMINÉ",720,704,23,ui.W,ui.I,466)
	ui.mid("ESPACE    /    CHANGER DE VUE" if g.survival.eligible(g,players).size()>1 else "EN ATTENTE DE LA MANCHE SUIVANTE",720,729,14,ui.GOLD,ui.B)
	return true

static func verdict(g,ids):
	if ids.is_empty():return "FIN DE PARTIE"
	var wins=g.net.round_wins
	if ids.size()>1 and wins.get(ids[0],0)==wins.get(ids[1],0):return "ÉGALITÉ"
	return "VICTOIRE   /   "+g.nick(ids[0]).to_upper()
