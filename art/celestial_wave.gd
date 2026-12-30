extends MeshInstance3D
# Une seule surface réutilisée par toutes les vagues. Chaque arc est ouvert.
# Le front suit exactement la vitesse de l'onde simulée, même lors d'un saut.
const S = preload("res://sim/spells.gd")
static var front: ArrayMesh
var age := 0.0

static func prepare() -> void:
	if front != null:
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.set_material(mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1981
	for band in 4:
		var pieces := [10, 8, 6, 6][band] as int
		var tilt := [.012, -.034, .26, -.28][band] as float
		var radius := [1., .91, .981, .976][band] as float
		for i in pieces:
			var start := TAU*(float(i)/pieces+band*.21)
			var span := TAU/pieces*rng.randf_range(.66,.985)
			var height := rng.randf_range(-.035,.035)
			var glow := Color("ffedc3") if band==0 else Color("ffad5c")
			var prev: Array[Vector3] = []
			for j in 17:
				var u := float(j)/16.
				var a := start+span*u
				var width := sin(u*PI)*(.014 if band<2 else .009)
				var dir := Vector3(cos(a),0,sin(a)).rotated(Vector3.RIGHT,tilt)
				var edge := dir*radius+Vector3.UP*(height+.022*u)
				var row:Array[Vector3] = [edge+Vector3.UP*width,edge-dir*width*1.6-Vector3.UP*width,edge-dir*width*8.]
				if j:
					_strip(surface,prev[0],prev[1],row[0],row[1],glow,glow)
					_strip(surface,prev[1],prev[2],row[1],row[2],Color("ff782e88"),Color("ff782e00"))
				prev=row
	for k in 76:
		var angle := rng.randf_range(0, TAU)
		var d := Vector3(cos(angle),rng.randf_range(-.22,.42),sin(angle)).normalized()
		var lateral := d.cross(Vector3.UP)*rng.randf_range(.002,.011)
		var tip := d*rng.randf_range(.85,1.02)
		surface.set_color(Color("fffdcb"))
		surface.add_vertex(tip+lateral)
		surface.add_vertex(tip-lateral)
		surface.set_color(Color("ff622600"))
		surface.add_vertex(tip*rng.randf_range(.56,.86))
	front=surface.commit()

static func _strip(surface:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,edge:Color,tail:Color) -> void:
	surface.set_color(edge)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.set_color(tail)
	surface.add_vertex(b)
	surface.add_vertex(b)
	surface.add_vertex(d)
	surface.set_color(edge)
	surface.add_vertex(c)

func _init() -> void:
	prepare()
	mesh=front
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scale=Vector3.ONE*.15

func _process(dt:float) -> void:
	age+=dt
	var t:=age/S.CELESTIAL_TIME
	if t>=1.04:
		queue_free()
		return
	scale=Vector3.ONE*maxf(.15,minf(1.,t)*S.RANGE[S.CELESTIAL])
	transparency=smoothstep(.86,1.04,t)
