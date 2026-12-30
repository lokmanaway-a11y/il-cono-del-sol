extends SceneTree
const City=preload("res://world/kasumi.gd")
const Sim=preload("res://sim/sim.gd")
var failures=0
func _initialize():call_deferred("go")
func go():
	var city=City.new()
	root.add_child(city)
	var sim=Sim.new()
	root.add_child(sim)
	sim.start({1:{}},{1:[0,1,2,4,13]},[Vector3(0,.1,10)],City.CRATES,false)
	var p=sim.players[1]
	for i in 5:await physics_frame
	for direction in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		p.reset_to(direction*25.55 + Vector3.UP*30.)
		var hit=KinematicCollision3D.new()
		if not p.test_move(p.global_transform,direction*3.,hit) or not hit.get_collider().is_in_group("limites"):
			failures+=1
		if not p._probe_wall(direction).is_empty():failures+=1
	for v in City.SPOTS:
		var ok=sim.can_place(p,v)
		if !ok:
			printerr("Obstacle au départ ",v)
			failures+=1
	for run in [[Vector3(-18.65,.05,8),1.,7.1,175],[Vector3(20.65,.05,-6),-1.,4.1,115],[Vector3(23.15,.05,8),1.,6.3,211]]:
		p.reset_to(run[0])
		var top=0.
		for i in run[3]:
			await physics_frame
			# Mesurer la montée en regardant devant soi dans les deux sens.
			sim.step(1./60.,{1:{"move":Vector2(0,-1),"yaw":PI if run[1]>0 else 0.}})
			top=maxf(top,p.position.y)
		print("Escalier ",run[0]," hauteur ",top," fin ",p.position)
		if top<run[2]:failures+=1
	print("Kasumi fini, échecs ",failures)
	quit(1 if failures>0 else 0)
