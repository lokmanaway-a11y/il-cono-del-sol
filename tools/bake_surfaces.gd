extends SceneTree
# Deux bruits raccordables (crépi et grain), fibres de bois, éclats d'enrobé.
# Toute la synthèse, y compris les niveaux de détail, se fait hors du jeu.
const N=512
func noise_tile(seed_value:int,frequency:float)->Image:
	var generator=FastNoiseLite.new()
	generator.seed=seed_value
	generator.frequency=frequency
	generator.fractal_octaves=5
	generator.fractal_gain=.55
	generator.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	return generator.get_seamless_image(N,N,false,false,.2)

func _initialize():
	var plaster=noise_tile(37,.036)
	var aggregate=noise_tile(171,.29)
	var wood=noise_tile(42,.018)
	var data=Image.create(N,N,false,Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var a=plaster.get_pixel(x,y).r
			var b=aggregate.get_pixel(x,y).r
			var c=wood.get_pixel(x,y).r
			var rings=sin(float(y)*TAU*15./N+8.*c+2.*a)
			var flake=smoothstep(.69,.85,b)-smoothstep(.76,.95,1.-b)
			data.set_pixel(x,y,Color(a,b,.5+.28*rings+.21*(a-.5),.5+.45*flake))
	store_image(data,"matiere")
	# Empreintes sur la chaussée des éléments fixes. Les objets mobiles et les
	# façades destructibles ne sont jamais peints dans cette carte.
	var scene=load("res://world/kasumi_static.scn").instantiate()
	var ao=Image.create(1024,1024,false,Image.FORMAT_L8)
	ao.fill(Color.WHITE)
	for item in scene.get_node("Sol").get_children():
		if not item is CollisionShape3D or not item.shape is BoxShape3D:continue
		var b:Vector3=item.shape.size*.5
		var p:Vector3=item.position
		if p.y+b.y<.28 or p.y-b.y>.22:continue
		var reach=minf(.98,b.y*.44+.21)
		var center=(Vector2(p.x,p.z)+Vector2(26.,26.))*1024./52.
		var size=Vector2(b.x,b.z)*1024./52.
		var rad=reach*1024./52.
		var pad=size+Vector2.ONE*rad
		for j in range(maxi(0,floori(center.y-pad.y)),mini(1024,ceili(center.y+pad.y))):
			for i in range(maxi(0,floori(center.x-pad.x)),mini(1024,ceili(center.x+pad.x))):
				var gap=((Vector2(i+.5,j+.5)-center).abs()-size).max(Vector2.ZERO).length()
				var value=minf(ao.get_pixel(i,j).r,1.-.44*pow(maxf(0.,1.-gap/rad),2.))
				ao.set_pixel(i,j,Color(value,value,value))
	scene.free()
	store_image(ao,"ombre")
	quit()

func store_image(data:Image,label:String):
	data.generate_mipmaps()
	var path="res://world/"+label+".res"
	var err=ResourceSaver.save(ImageTexture.create_from_image(data),path,ResourceSaver.FLAG_COMPRESS)
	assert(err==OK)
	print(path)
