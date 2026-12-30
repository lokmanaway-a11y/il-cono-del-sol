extends Node3D
# Les cellules de Voronoï occupent toute la sphère. Chaque bloc reste le
# même objet de son extraction à sa fragmentation. Un seul envoi au GPU.
const STONE = preload("res://art/astre_roche.gdshader")
const GLOW = preload("res://art/astre_halo.gdshader")
const BODY = preload("res://art/astre_noyau.gdshader")
const SMOKE = preload("res://art/astre_brume.gdshader")
const RADIUS := 2.64
const BLOCKS := 82
const LIFE := 1.08
static var _crust:ArrayMesh
static var _sphere:SphereMesh
static var _mist:MultiMesh
static var _chips:MultiMesh
var start_position:Vector3
var end_position:Vector3
var span:=2.40
var age:=0.
var burst:=-1.
var rocks:MeshInstance3D
var core:MeshInstance3D
var halo:MeshInstance3D
var smoke:MultiMeshInstance3D
var stone_material:ShaderMaterial
var mist_material:ShaderMaterial
var halo_material:ShaderMaterial
var core_material:ShaderMaterial

static func prepare()->void:
	if _crust:return
	var random:=RandomNumberGenerator.new()
	random.seed=301854
	var sites:=PackedVector3Array()
	for i in BLOCKS:
		var y:=1.-(2.*i+1.)/BLOCKS
		var r:=sqrt(1.-y*y)
		var a:=i*2.39996323
		var offset:=Vector3(random.randfn(),random.randfn(),random.randfn()).limit_length(1.66)
		sites.append((Vector3(cos(a)*r,y,sin(a)*r)+offset*.058).normalized())
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BLOCKS:
		_stone(st,sites,i,random)
	_crust=st.commit()
	_sphere=SphereMesh.new()
	_sphere.radius=1.
	_sphere.height=2.
	_sphere.radial_segments=48
	_sphere.rings=24
	_mist=MultiMesh.new()
	_mist.mesh=QuadMesh.new()
	_mist.transform_format=MultiMesh.TRANSFORM_3D
	_mist.use_custom_data=true
	_mist.instance_count=194
	_mist.custom_aabb=AABB(Vector3(-14.,-10.,-14.),Vector3(28.,25.,28.))
	for i in _mist.instance_count:
		_mist.set_instance_transform(i,Transform3D.IDENTITY)
		_mist.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))

	# Les petits éclats flottent encore sous la sphère lorsque les blocs
	# principaux sont déjà enclenchés. Gabarit de basalte à huit facettes.
	var chip:=SurfaceTool.new()
	chip.begin(Mesh.PRIMITIVE_TRIANGLES)
	chip.set_uv2(Vector2.ZERO)
	var belt:=[Vector3(.68,.0,0.),Vector3(.0,.08,-.41),Vector3(-.57,-.07,0.),Vector3(.0,-.17,.54)]
	for i in 4:
		_tri(chip,-1.,Vector3(.07,.82,.16),belt[i],belt[(i+1)%4],.92)
		_tri(chip,-1.,Vector3(-.18,-.65,.04),belt[(i+1)%4],belt[i],.67)
	_chips=MultiMesh.new()
	_chips.transform_format=MultiMesh.TRANSFORM_3D
	_chips.use_custom_data=true
	_chips.mesh=chip.commit()
	_chips.instance_count=129
	_chips.custom_aabb=AABB(Vector3(-16.,-16.,-16.),Vector3(32.,32.,32.))
	for i in _chips.instance_count:
		_chips.set_instance_transform(i,Transform3D.IDENTITY)
		_chips.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))

# Sur le plan tangent, couper par tous les demi-espaces d'équidistance
# vers les voisins. Les deux côtés d'une fracture retrouvent les mêmes sommets.
static func _cell(sites:PackedVector3Array,i:int)->PackedVector3Array:
	var normal:=sites[i]
	var x:=normal.cross(Vector3.UP).normalized()
	var y:=normal.cross(x)
	var polygon:=PackedVector3Array([normal-x-y,normal+x-y,normal+x+y,normal-x+y])
	for other in sites:
		var cut:=normal-other
		if cut.length_squared()>.99 or cut==Vector3.ZERO:continue
		var clipped:=PackedVector3Array()
		var a:=polygon[-1]
		var da:=a.dot(cut)
		for b in polygon:
			var db:=b.dot(cut)
			if (da>=0.) != (db>=0.):clipped.append(a.lerp(b,da/(da-db)))
			if db>=0.:clipped.append(b)
			a=b
			da=db
		polygon=clipped
	return polygon

static func _stone(st:SurfaceTool,sites:PackedVector3Array,index:int,rng:RandomNumberGenerator)->void:
	var dir:=sites[index]
	var polygon:=_cell(sites,index)
	var top:=PackedVector3Array()
	var rim:=PackedVector3Array()
	var base:=PackedVector3Array()
	var level:=rng.randf_range(.986,1.016)
	var cap:=dir*(level+rng.randf_range(.008,.028))
	var floor_center:=dir*.68
	for v in polygon:
		var direction:=Vector3(v).normalized()
		top.append(direction.lerp(dir,rng.randf_range(.094,.22)).normalized()*(level+rng.randf_range(-.013,.009)))
		rim.append(direction.lerp(dir,.029).normalized()*(level-rng.randf_range(.028,.057)))
		base.append(direction.lerp(dir,.135).normalized()*rng.randf_range(.64,.74))
	st.set_uv2(Vector2(atan2(dir.z,dir.x),dir.y))
	var tag:=rng.randf()
	for i in top.size():
		var j:=(i+1)%top.size()
		_tri(st,tag,cap,top[i],top[j],1.)
		_tri(st,tag,top[i],rim[i],rim[j],.62)
		_tri(st,tag,top[i],rim[j],top[j],.72)
		_tri(st,tag,rim[i],base[i],base[j],.17)
		_tri(st,tag,rim[i],base[j],rim[j],.22)
		_tri(st,tag,floor_center,base[j],base[i],.13)

static func _tri(st:SurfaceTool,id:float,a:Vector3,b:Vector3,c:Vector3,light:float)->void:
	st.set_normal((b-a).cross(c-a).normalized())
	st.set_uv(Vector2(id,light))
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

func _material(shader:Shader)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	return mat

func _volume(mesh:Mesh,mat:ShaderMaterial)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mat
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func setup(start:Vector3,finish:Vector3,duration:float)->void:
	prepare()
	start_position=start
	end_position=finish
	span=maxf(.1,duration)
	stone_material=_material(STONE)
	mist_material=_material(SMOKE)
	halo_material=_material(GLOW)
	core_material=_material(BODY)
	rocks=_volume(_crust,stone_material)
	rocks.custom_aabb=AABB(Vector3(-13.,-18.,-13.),Vector3(26.,34.,26.))
	core=_volume(_sphere,core_material)
	halo=_volume(_sphere,halo_material)
	var chips:=MultiMeshInstance3D.new()
	chips.multimesh=_chips
	chips.material_override=stone_material
	chips.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chips)
	smoke=MultiMeshInstance3D.new()
	smoke.multimesh=_mist
	smoke.material_override=mist_material
	smoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	_draw_phase()

func explode()->void:
	if burst<0.:
		burst=0.
		age=span
		_draw_phase()

func _process(dt:float)->void:
	if not rocks:return
	age+=dt
	if burst<0. and age>span+.15:explode()
	if burst>=0.:
		burst+=dt
		if burst>=LIFE:
			queue_free()
			return
	_draw_phase()

func _draw_phase()->void:
	var t:=minf(2.4,2.4*age/span)
	var center:=start_position.lerp(end_position,smoothstep(0.,1.4,t))
	global_position=center
	var pressure:=smoothstep(2.09,2.39,t)
	var fire:=smoothstep(1.96,2.38,t)
	var ball:=RADIUS*(1.-.185*pressure)
	var core_radius:=minf(ball*.885,.035+1.12*smoothstep(0.,.26,t)+1.2*smoothstep(.5,1.87,t))
	var glow:=lerpf(1.,.26,smoothstep(.8,1.74,t))+.63*fire
	var flare_radius:=lerpf(core_radius*1.67,ball*1.37,smoothstep(.75,1.81,t))
	if burst>=0.:
		var flash:=smoothstep(0.,.25,burst)
		core_radius=ball*maxf(.001,(1.-flash))
		flare_radius=3.55+5.4*flash
		glow=1.-smoothstep(.01,.34,burst)
	halo.visible=glow>.001
	halo.scale=Vector3.ONE*flare_radius
	halo_material.set_shader_parameter("strength",glow)
	halo_material.set_shader_parameter("fire",fire)
	core.visible=burst<.25
	core.scale=Vector3.ONE*core_radius
	core_material.set_shader_parameter("fire",fire)
	for mat:ShaderMaterial in [stone_material,mist_material]:
		mat.set_shader_parameter("clock",t)
		mat.set_shader_parameter("origin",start_position-center-Vector3.UP*.94)
		mat.set_shader_parameter("radius",ball)
		mat.set_shader_parameter("burst",burst)
