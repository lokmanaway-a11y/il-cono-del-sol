extends RefCounted
# Les primitives d'un décor ou d'un membre partagent un seul maillage.
var st = SurfaceTool.new()
var unit = BoxMesh.new()
var boxdata
func _init():
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	boxdata = unit.get_mesh_arrays()

func box(p:Vector3,s:Vector3,c,rot:=Basis.IDENTITY):
	var col = Color(c) if c is String else c
	st.set_color(col)
	for i in boxdata[Mesh.ARRAY_INDEX]:
		st.set_normal(rot * boxdata[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(p + rot * (boxdata[Mesh.ARRAY_VERTEX][i] * s))

func bar(a:Vector3,b:Vector3,w:float,c,depth=0.0):
	var v = b-a
	if v.length_squared()<0.000001:return
	box((a+b)*0.5,Vector3(w,v.length(),depth if depth else w),c,Basis(Quaternion(Vector3.UP,v.normalized())))

func triangle(a,b,c,col):
	st.set_color(Color(col))
	st.set_normal((c-a).cross(b-a).normalized())
	for v in [a,b,c]:st.add_vertex(v)

func taper(a:Vector3,b:Vector3,r:float,t:float,c,ratio=1.0,n=7):
	var rot = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	for i in n:
		var u = TAU*i/n
		var v = u + TAU/n
		var m = rot * Vector3(cos(u),0,sin(u)*ratio)
		var k = rot * Vector3(cos(v),0,sin(v)*ratio)
		triangle(a+m*r,a+k*r,b+k*t,c)
		triangle(a+m*r,b+k*t,b+m*t,c)
		triangle(a,a+k*r,a+m*r,c)
		triangle(b,b+m*t,b+k*t,c)

func finish(parent,shaded=true):
	var mesh = MeshInstance3D.new()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness=1
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if !shaded: mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.mesh=st.commit()
	mesh.material_override=mat
	parent.add_child(mesh)
	return mesh
