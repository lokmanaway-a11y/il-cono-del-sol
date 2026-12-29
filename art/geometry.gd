extends RefCounted
# Les primitives d'un décor ou d'un membre partagent un seul maillage.
var st = SurfaceTool.new()
var unit = BoxMesh.new()
var boxdata
var smooth_skin := false
func _init():
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	boxdata = unit.get_mesh_arrays()

func box(p:Vector3,s:Vector3,c,rot:=Basis.IDENTITY):
	var col = Color(c) if c is String else c
	st.set_color(col)
	for i in boxdata[Mesh.ARRAY_INDEX]:
		st.set_normal(rot * boxdata[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(p + rot * (boxdata[Mesh.ARRAY_VERTEX][i] * s))

# Grille commune aux accessoires rembourrés et aux articulations.
# Le rayon est exprimé par axe pour conserver la silhouette des semelles.
func cushion(p: Vector3, size: Vector3, radius: Vector3, c, rot := Basis.IDENTITY):
	var half_size := size * .5
	var edge := radius.min(half_size).max(Vector3.ONE * .0001)
	var core := half_size - edge
	st.set_color(Color(c))
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side in [-1, 1]:
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			for i in 4:
				for j in 4:
					var d := Vector3.ZERO
					d[axis] = side
					d[u] = [-1., 0., 0., 1.][i]
					d[v] = [-1., 0., 0., 1.][j]
					var base := core
					base[axis] *= side
					if i < 2: base[u] *= -1.
					if j < 2: base[v] *= -1.
					points.append(p + rot * (base + d.normalized() * edge))
					normals.append(rot * (d / edge).normalized())
			for i in 3:
				for j in 3:
					for k in ([0,1,5,0,5,4] if side > 0 else [0,5,1,0,4,5]):
						var idx: int = i*4+j+k
						st.set_normal(normals[idx])
						st.add_vertex(points[idx])

func bar(a:Vector3,b:Vector3,w:float,c,depth=0.0):
	var v = b-a
	if v.length_squared()<0.000001:return
	box((a+b)*0.5,Vector3(w,v.length(),depth if depth else w),c,Basis(Quaternion(Vector3.UP,v.normalized())))

func triangle(a,b,c,col):
	st.set_color(Color(col))
	st.set_normal((c-a).cross(b-a).normalized())
	for v in [a,b,c]:st.add_vertex(v)

func taper(a:Vector3,b:Vector3,r:float,t:float,c,ratio=1.0,n=7,capped=true):
	var rot: Basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	if smooth_skin and n >= 7: n = maxi(12, n + 4)
	for i in n:
		var u = TAU*i/n
		var v = u + TAU/n
		var m = rot * Vector3(cos(u),0,sin(u)*ratio)
		var k = rot * Vector3(cos(v),0,sin(v)*ratio)
		if smooth_skin and n >= 7:
			var slope := (r-t) / maxf(.001, a.distance_to(b))
			var left := rot * Vector3(cos(u),slope,sin(u)/ratio).normalized()
			var right := rot * Vector3(cos(v),slope,sin(v)/ratio).normalized()
			var flat := (left + right).normalized()
			st.set_color(Color(c))
			for j in [0,1,2,0,2,3]:
				st.set_normal((left if j in [0,3] else right).lerp(flat,.16).normalized())
				st.add_vertex([a+m*r,a+k*r,b+k*t,b+m*t][j])
		else:
			triangle(a+m*r,a+k*r,b+k*t,c)
			triangle(a+m*r,b+k*t,b+m*t,c)
		if capped:triangle(a,a+k*r,a+m*r,c)
		if capped:triangle(b,b+m*t,b+k*t,c)

func finish(parent,shaded=true):
	var mesh = MeshInstance3D.new()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness=1
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if !shaded: mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	if smooth_skin: st.index()
	mesh.mesh=st.commit()
	mesh.material_override=mat
	parent.add_child(mesh)
	return mesh
