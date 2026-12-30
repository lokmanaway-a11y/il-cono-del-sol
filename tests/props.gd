extends SceneTree
const City=preload("res://world/kasumi.gd")
const Sim=preload("res://sim/sim.gd")
const Prop=preload("res://sim/prop.gd")
var failures:=0
func _initialize():run.call_deferred()
func expect(ok:bool,label:String):
	if not ok:
		printerr(label)
		failures+=1
func run():
	var city=City.new()
	root.add_child(city)
	var sim=Sim.new()
	root.add_child(sim)
	sim.start({1:{}},{1:[0,1,2,4,13]},City.SPOTS,City.PROPS,false)
	var ball=sim.props[12]
	var drum=sim.props[14]
	expect(sim.props.size()==20 and sim.props[16].kind==Prop.Kind.CAR and ball.kind==Prop.Kind.BALL and drum.kind==Prop.Kind.BARREL,"Types d’objets")
	for model in 3:
		var result=Prop.intersect_local(model,Vector3.BACK,Vector3.FORWARD)
		expect(result!=null and absf(result.z-[.375,.21,.34][model])<.01,"Intersection de la visée %d"%model)
		expect(Prop.intersect_local(model,Vector3(1,0,1),Vector3(1,0,-1))==null,"Rayon hors volume %d"%model)
	var top=Prop.intersect_local(Prop.Kind.BARREL,Vector3.UP,Vector3.DOWN)
	expect(top!=null and absf(top.y-.465)<.01,"Couvercle du fût")
	await physics_frame
	for i in range(16,20):
		var car=sim.props[i]
		var query=PhysicsShapeQueryParameters3D.new()
		query.shape=car.collider.shape
		query.transform=car.global_transform
		query.collision_mask=1
		expect(city.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"Voiture %d dans un obstacle"%i)
	var bounced=false
	var start=drum.position
	for i in 110:
		await physics_frame
		sim.step(1./60.,{})
		if i==41:drum.apply_push(Vector3(-3.8,1.,0),1,2)
		if i>29 and ball.linear_velocity.y>1.8:bounced=true
	expect(bounced,"Rebond du ballon")
	expect(drum.position.distance_to(start)>1.,"Déplacement du fût")
	print("Objets dynamiques, erreurs ",failures)
	quit(failures)
