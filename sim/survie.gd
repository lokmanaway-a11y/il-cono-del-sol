extends RefCounted

# Le centre reste fixe pendant une manche. Tout le monde reconstruit la même
# frontière à partir de la graine et du temps déjà transmis par l'hôte.
const CENTERS=[Vector2(0,0),Vector2(-11,-5),Vector2(0,13),Vector2(0,-14),Vector2(11,1)]
const DURATION=105.
const INTRO=3.
const BREAK=2.65
const TICK=.5

var center:=Vector2.ZERO
var pulse:=0.
var pause:=0.
var watching:=0
var number:=0

static func goal(grouped:bool)->int:return 2 if grouped else 3

func begin(seed_value:int,n:int):
	center=CENTERS[(seed_value+n*3)%CENTERS.size()]
	number=n
	watching=0
	pulse=0.
	pause=0.

func radius(left:float)->float:
	var f=clampf((left-4.)/(DURATION-12.),0.,1.)
	return (37.+center.length())*pow(f,1.22)

func gap(p:Vector3,left:float)->float:
	return Vector2(p.x,p.z).distance_to(center)-radius(left)

func outcome(net)->bool:
	return net.round_no>=2*goal(net.team_mode)-1 or net.round_wins.values().has(goal(net.team_mode))

func side(net,id:int)->int:
	return net.teams.get(id,0) if net.team_mode else id

func eligible(g,players:Dictionary)->Array:
	var ids=[]
	for id in players:
		if id!=g.mine and players[id].respawn<=0. and (not g.team_play() or side(g.net,id)==side(g.net,g.mine)):
			ids.append(id)
	ids.sort()
	return ids

func follow(g,players:Dictionary,cycle:=false):
	if players[g.mine].respawn<=0.:
		watching=0
		return
	var ids=eligible(g,players)
	if ids.is_empty():watching=0
	elif watching not in ids:watching=ids[0]
	elif cycle:watching=ids[(ids.find(watching)+1)%ids.size()]

func tick(g,dt:float):
	if g.remaining>DURATION or g.net.round_over:return
	var sim=g.sim
	var net=g.net
	var safe=radius(g.remaining)
	sim.safe_center=center
	sim.safe_radius=safe
	pulse-=dt
	if pulse<=0.:
		pulse+=TICK
		# L'impulsion touche simultanément tous les étages, toits compris.
		for p in sim.players.values():
			if sim.alive(p) and (safe<=0. or gap(p.position,g.remaining)>0.):
				var damage=18. if safe<=0. else lerpf(5.,13.,1.-g.remaining/DURATION)
				sim.damage(p,damage,0,-1,"Éclipse")
	var last=0
	for p in sim.players.values():
		if not sim.alive(p):continue
		var candidate=side(net,p.id)
		if last and last!=candidate:
			if g.remaining>0.:return
			last=0
			break
		last=candidate
	var wins=net.round_wins.duplicate()
	if last!=0:wins[last]=wins.get(last,0)+1
	pause=BREAK
	net.update_round(number,wins,true,last)

func advance(g,dt:float):
	pause-=dt
	if pause>0.:return
	if outcome(g.net):
		g.finish()
		return
	var next=number+1
	g.points.push_back(g.points.pop_front())
	g.sim.next_round(g.points)
	g.net.update_round(next,g.net.round_wins.duplicate(),false,0)
