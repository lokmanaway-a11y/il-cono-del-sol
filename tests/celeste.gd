extends SceneTree
# Troisième personne, trois adversaires, dont un exactement dans le dos.
const S:=preload("res://sim/spells.gd")
const W:=preload("res://net/wire.gd")
var contacts:Dictionary={}
var game
var failures:=0
var pinned:=0

func _initialize():
	run.call_deferred()

func verify(ok:bool,what:String):
	if not ok:
		printerr("ÉCHEC ",what)
		failures+=1

func observe(e:Dictionary):
	if e.spell!=S.CELESTIAL:return
	if e.kind=="cast":
		var wire=W.read_effect(W.effect(1,e),1)
		verify(wire.spell==S.CELESTIAL and is_equal_approx(wire.value,.5),"cast décodé")
	if e.kind!="impact" or e.target>=0:return
	if e.msg=="Plaqué au mur":
		if e.target==-2:pinned+=1
		return
	verify(not contacts.has(e.target),"pas de seconde frappe")
	contacts[e.target]=game.sim.clock

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.music.stop()
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"pact":0,"shake":.68},true)
	game.kit=[2,S.CELESTIAL,1,5,15]
	game.begin(true)
	game.sim.bots_active=false
	game.sim.fx.connect(observe)
	var street:=Vector3(1.40,.035,12.)
	var offsets={1:Vector3.ZERO,-1:Vector3.BACK*6.,-2:Vector3.LEFT*4.,-3:Vector3.RIGHT*3.}
	for id in offsets:
		var actor=game.sim.players[id]
		actor.reset_to(street+offsets[id])
		actor.spawn_guard=0.
		actor.yaw=Vector3.FORWARD.signed_angle_to(-offsets[id],Vector3.UP) if id!=1 else 0.
	game.toast=""
	game.aim=Vector2.ZERO
	var film=OS.get_environment("ICS_FILM")
	var cam:Camera3D
	if film:
		cam=Camera3D.new()
		game.arena.add_child(cam)
		cam.fov=49.
		cam.make_current()
		game.ui.hide()
	for frame in 165:
		if frame==39:game.cast=S.CELESTIAL
		if film:
			var t=smoothstep(29.,92.,float(frame))
			if film=="pose":
				cam.position=street+Vector3(.58-frame*.008,1.34,-1.62-.008*frame)
				cam.look_at(street+Vector3.UP*1.35)
			else:
				cam.position=street+Vector3(.95,2.1,-5.7).lerp(Vector3(-.2,8.75,-10.65),t)
				cam.look_at(street+Vector3.UP*.95)
		await physics_frame
		if frame==65:
			var cd=game.sim.private_state(1).cd
			verify(cd[2]==0. and cd[S.CELESTIAL]>12.,"recharges indépendantes")
	verify(contacts.size()==3,"trois cibles")
	verify(contacts.get(-3,0.)<contacts.get(-2,0.) and contacts.get(-2,0.)<contacts.get(-1,0.),"ordre de passage et cible derrière")
	verify(pinned==1,"plaquage du rival de gauche")
	print("Céleste · contacts ",contacts," · plaquage ",pinned," · ",failures," échecs")
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	game.set_process(false)
	for tick in 8:
		await process_frame
		OS.delay_msec(15)
	quit(int(failures>0))
