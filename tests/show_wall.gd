extends "res://tests/wall.gd"
# Même simulation que le test de collision. La caméra latérale suit les appuis.
var camera:=Camera3D.new()
var file:=OS.get_environment("ICS_CAPTURES")
var frame:=0
func slab(position,size,color):
	var visual=MeshInstance3D.new()
	visual.mesh=BoxMesh.new()
	visual.mesh.size=size
	visual.position=position
	visual.material_override=StandardMaterial3D.new()
	visual.material_override.albedo_color=Color(color)
	arena.add_child(visual)
func _run():
	root.add_child(arena)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("2b3246")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e5deff")
	env.ambient_light_energy=.72
	root.world_3d.environment=env
	for i in 2:
		var light=DirectionalLight3D.new()
		arena.add_child(light)
		light.light_energy=[1.54,1.08][i]
		light.rotation_degrees=[Vector3(-36,-41,0),Vector3(-15,132,0)][i]
		light.light_color=Color(["ffe4cf","ff9465"][i])
	var floor_pos:=Vector3(0,-.5,0)
	var floor_size:=Vector3(80,1,80)
	_box(floor_pos,floor_size)
	slab(floor_pos,floor_size,"343544")
	_box(Vector3(0,5,-2),Vector3(30,10,2))
	slab(Vector3(0,5,-2),Vector3(30,10,2),"57566e")
	for i in range(-9,10):
		slab(Vector3(i*1.6,5,-1.),Vector3(.02,10,.012),"312e3d")
		slab(Vector3(i*1.6,.01,.3),Vector3(.045,.018,1.26),"f1d3a9")
		for j in 3:slab(Vector3(i*1.6+j*.11,.41,-.986),Vector3(.05,.17,.012),"fbe4ad")
	for i in 8:slab(Vector3(0,.15+i*1.48,-1.),Vector3(30,.044,.014),"302f40")
	slab(Vector3(0,.11,-.985),Vector3(30,.11,.015),"f05232")
	arena.add_child(sim)
	arena.add_child(camera)
	camera.fov=36.
	for index in 2:
		var side=1 if index==0 else -1
		await _setup(Vector3(-5.*side,.035,-.58))
		var avatar=Actor.new()
		arena.add_child(avatar)
		avatar.build(index)
		var prev=""
		for n in 143:
			var command={"move":Vector2(side,0.),"run":true,"climb":n<50 or n==53,"jump":n in [7,53,85]}
			if n<7:command.climb=false
			await _frames(1,command)
			var state=sim.snapshot().players[1]
			avatar.position=player.position
			avatar.pose(state,STEP)
			camera.position=player.position+Vector3(-side*2.,1.61,4.55)
			camera.look_at(player.position+Vector3(side*.22,1.,0.))
			if avatar.motion.current!=prev:
				prev=avatar.motion.current
				print(frame," ",prev)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(file.path_join("%03d.jpg"%frame),.96)
			frame+=1
		avatar.queue_free()
	quit()
