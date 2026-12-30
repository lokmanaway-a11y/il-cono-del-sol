extends SceneTree
# Contrôles dans la ville chargée par le jeu, avec la capsule et les vrais appuis.
const City = preload("res://world/kasumi.gd")
const Fighter = preload("res://sim/fighter.gd")
const STEP := 1./60.
var city := City.new()
var runner := Fighter.new()
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool, message:String):
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC ",message)

func ticks(n:int, command:Dictionary = {}):
	for i in n:
		await physics_frame
		runner.update_timers(STEP)
		runner.move_tick(STEP,command)

func run():
	root.add_child(city)
	root.add_child(runner)
	await ticks(3)
	var space := city.get_world_3d().direct_space_state
	for x in [-15., -12., -9.]:
		var origin := Vector3(x,0.,-17.)
		var fence := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.UP*2.9,origin,1))
		check(not fence.is_empty() and absf(fence.position.y-1.421)<.002,"Hauteur du grillage à x = %d" % x)
		var start_walk:=Transform3D(Basis.IDENTITY,origin+Vector3(0,.06,.65))
		check(runner.test_move(start_walk,Vector3.FORWARD*.85),"Le grillage arrête les pas ordinaires")
		for s in [-1,1]:
			runner.reset_to(origin+Vector3(0,.034,s*.48))
			await ticks(3)
			var towards := {"move": Vector2.UP, "yaw": 0. if s==1 else PI, "climb":true}
			await ticks(1,towards.merged({"jump":true}))
			await ticks(35,towards)
			print("Barrière ",origin.x," sens ",s," arrivée ",runner.position)
			check((runner.position.z-origin.z)*s < -.39,"Franchissement du grillage dans les deux sens")
	# Depuis chaque extrémité de la venelle, vérifier que les piliers des
	# passerelles ne piègent plus un personnage tombé derrière le panier.
	for direction in [-1,1]:
		var start := Vector3(-14.35-direction*6.8,.04,-17.77)
		runner.reset_to(start)
		await ticks(3)
		await ticks(89,{"move":Vector2(direction,0),"run":true,"yaw":0.})
		print("Venelle ",start," arrivée ",runner.position)
		check((runner.position.x-start.x)*direction>12.5,"Derrière le panier, passage libre sur toute la façade")
	# Point sur le nu du mur, normale, hauteur du bandeau traversé.
	for panel in [
		[Vector3(-12,0,10),Vector3.FORWARD,3.42],
		[Vector3(-22.4,0,19),Vector3.FORWARD,3.42],
		[Vector3(-10,0,-18.5),Vector3.BACK,3.42],
		[Vector3(9,0,-18.5),Vector3.BACK,3.42],
		[Vector3(22.5,0,-16.5),Vector3.BACK,3.42],
		[Vector3(-13,0,1),Vector3.FORWARD,3.18],
		[Vector3(8,0,-6),Vector3.BACK,3.47],
		[Vector3(6.5,0,-11),Vector3.LEFT,3.47],
		[Vector3(17,0,9),Vector3.FORWARD,3.02]
	]:
		var plane:Vector3=panel[0]
		var normal:Vector3=panel[1]
		var face:=plane+Vector3.UP*float(panel[2])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(face+normal*.8,face-normal*.15,1))
		check(not hit.is_empty() and hit.position.distance_to(face)<.015 and hit.normal.dot(normal)>.99,"Bandeau encastré %s" % face)
		var start:=Transform3D(Basis.IDENTITY,plane+normal*.39+Vector3.UP*.1)
		check(not runner.test_move(start,Vector3.UP*3.4,null,runner.safe_margin),"Saut vertical sans surplomb %s" % face)
	# Escalade depuis la rue, y compris au niveau de la bande lumineuse.
	for start in [Vector3(9,.04,-18.09),Vector3(8,.04,-5.59),Vector3(-10,.04,-18.09)]:
		runner.reset_to(start)
		await ticks(3)
		await ticks(37,{"move":Vector2.UP,"climb":true,"yaw":0.})
		print("Escalade ",start," arrivée ",runner.position)
		check(runner.position.y>2.65,"L’enseigne n’arrête pas la montée")
	for direction in [-1,1]:
		var start := Vector3(12-direction*3.,2.15,-18.09)
		runner.reset_to(start)
		await ticks(1)
		await ticks(41,{"move":Vector2(direction,0),"climb":true,"yaw":0.})
		print("Course ",start," arrivée ",runner.position)
		check(runner.wall_mode==Fighter.WallMode.RUN and (runner.position.x-start.x)*direction>4.35,"Course continue le long des fenêtres")
	print("Façades et basket · ",checks," vérifications · ",failures," échecs")
	quit(1 if failures>0 else 0)
