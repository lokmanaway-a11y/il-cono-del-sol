extends Node3D
# Les pétales et les oiseaux sont locaux. Ils ne servent jamais d’obstacle.
const G=preload("res://art/geometry.gd")
var birds:MultiMesh
var leaves:MultiMesh
var positions:=PackedVector3Array()
var speeds:=PackedVector3Array()
var t:=0.
var flock_time:=19.
var rng:=RandomNumberGenerator.new()

func batch(mesh:Mesh,n:int,colors:bool) -> MultiMesh:
	var holder=MultiMeshInstance3D.new()
	var m=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors=colors
	m.mesh=mesh
	m.instance_count=n
	holder.multimesh=m
	holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holder)
	return m

func _ready():
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	rng.seed=771
	var wing=G.new()
	for side in [-1,1]:
		var inner=Vector3(.34*side,.02,-.05)
		var outer=Vector3(.63*side,.025,.13)
		wing.triangle(Vector3(0,0,-.12),inner,Vector3(0,0,.1),"292336")
		wing.triangle(inner,outer,Vector3(.16*side,0,.085),"211c2c")
		wing.triangle(Vector3(.08*side,0,0),Vector3(.08*side,0,.24),Vector3(0,0,.18),"211c2c")
	wing.taper(Vector3(0,0,-.17),Vector3(0,0,.21),.056,.028,"2b2332",.93,5)
	var prototype=wing.finish(self)
	prototype.visible=false
	var flaps=ShaderMaterial.new()
	flaps.shader=preload("res://world/wings.gdshader")
	prototype.mesh.surface_set_material(0,flaps)
	birds=batch(prototype.mesh,13,false)
	var petal=QuadMesh.new()
	petal.size=Vector2(.115,.055)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	petal.material=mat
	leaves=batch(petal,158,true)
	for j in leaves.instance_count:
		positions.append(Vector3(rng.randf_range(-24,24),rng.randf_range(.04,10),rng.randf_range(-24,24)))
		speeds.append(Vector3.ZERO)
		leaves.set_instance_color(j,Color(["ff9b86","f7746f","ffe0b9","ffb897"][j%4]))

func disturb(at:Vector3,power:float):
	if not leaves:return
	if flock_time>8.:flock_time=0.
	for i in positions.size():
		var delta=positions[i]-at
		if delta.length_squared()<121.:
			speeds[i]+=(delta.normalized()+Vector3.UP*.55)*(11.-delta.length())*power

func _process(dt):
	t+=dt
	flock_time=fmod(flock_time+dt,24.)
	var wind=2.+sin(t*1.5)*.8+1.6*maxf(0.,sin(t*.7))
	for i in positions.size():
		var p=positions[i]
		var phase=t*2.7+.51*i
		var drift=Vector3(wind+.8*sin(phase),-.74+.72*sin(phase*.57),-.8+cos(phase))
		p+=(drift+speeds[i])*dt
		speeds[i]*=exp(-dt*2.2)
		if p.x>26. or p.z < -26. or p.y < .04:
			p=Vector3(rng.randf_range(-29.,-6.),rng.randf_range(3.,11.),rng.randf_range(-21.,25.))
			speeds[i]=Vector3.ZERO
		positions[i]=p
		var size=clampf(p.y*3.,.1,1.)
		leaves.set_instance_transform(i,Transform3D(Basis.from_euler(Vector3(phase,sin(phase),phase*.61)).scaled(Vector3.ONE*size),p))
	for i in birds.instance_count:
		var age=flock_time+.27*(i%4)
		var perch=Vector3(-5.45,9.56-.78*sin(PI*(i+.5)/13.),-10.+1.21*i)
		var flight=Vector3(-5.45+age*3.4+.84*cos(i*4.),9.4+sin(i*2.)*1.56+sin(age*.57)*3.3+age*1.28,-10.-age*3.1+i*.7)
		var pos=perch.lerp(flight,smoothstep(.04,1.3,age))
		var dir=Basis(Vector3.UP,-.83)
		if flock_time>12.:
			pos=Vector3(33.-(flock_time-12.)*3.6,20.+sin(i*2.)*2.,-42.+i*.75).lerp(perch,smoothstep(18.,22.,flock_time))
			dir=Basis(Vector3.UP,1.95)
		birds.set_instance_transform(i,Transform3D(dir.scaled(Vector3.ONE*.55),pos))
