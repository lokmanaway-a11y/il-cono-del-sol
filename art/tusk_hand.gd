extends Node3D

const G = preload("res://art/geometry.gd")
const LENGTHS = [[.038,.023,.020],[.041,.028,.021],[.039,.026,.019],[.032,.021,.017],[.038,.030,.023]]
const SPREAD = [.37,.13,-.11,-.34,.24]
const ROOTS = [Vector3(-.033,.087,0.),Vector3(-.010,.091,0.),Vector3(.013,.087,0.),Vector3(.035,.078,0.),Vector3(-.030,.029,.010)]

static var _nail_mesh: ArrayMesh
static var _spiral_mesh: ArrayMesh
static var _world_fx: ShaderMaterial
static var _view_fx: ShaderMaterial
var joints: Array[Array] = []
var tips: Array[Node3D] = []
var nails: Orbit
var forearm: Node3D
var view_skin := -1
var view_layers := 1

class Orbit extends Node3D:
	var _rings: Array[MeshInstance3D] = []
	var _nails: Array[MeshInstance3D] = []
	var _placed := [false,false,false,false,false]

	func setup(spiral: Mesh, nail: Mesh, material: ShaderMaterial) -> void:
		for finger in 5:
			var ring := _piece(spiral, material)
			ring.name = "Spirale%d" % finger
			_rings.append(ring)
			var point := _piece(nail, material)
			point.name = "Ongle%d" % finger
			_nails.append(point)

	func _piece(mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.material_override = material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		return piece

	func place(finger: int, tip: Transform3D, aim: Vector3, time: float, strength: float) -> void:
		var ring := _rings[finger]
		var nail := _nails[finger]
		ring.visible = strength > .02
		nail.visible = ring.visible
		if not ring.visible:
			return
		var phase := time * (14. + finger * 2.4) + finger * 2.16
		var orbit := Basis(Quaternion(Vector3.UP, aim))
		var rest := tip.origin - tip.basis.z * .006
		ring.position = rest + aim * .014
		ring.basis = (orbit * Basis(Vector3.UP, phase)).scaled(Vector3.ONE * strength)
		nail.position = rest + tip.basis.y * .006
		nail.basis = (tip.basis.orthonormalized() * Basis(Vector3.UP, -phase * 1.46)).scaled(Vector3.ONE * strength)
		_placed[finger] = true

	func muzzle(finger: int) -> Vector3:
		if not visible or finger < 0 or finger >= _nails.size() or not _placed[finger]:
			return Vector3.INF
		return _nails[finger].global_position

func build(skin: Color, cloth: Color, trim: Color, first_person: bool) -> void:
	var shaded := ShaderMaterial.new()
	shaded.shader = preload("res://art/fists.gdshader")
	var glove := Color("272238")
	var arm := G.new()
	arm.smooth_skin = true
	var back := Vector3(-.055,-.29,.17) if first_person else Vector3(0.,-.235,0.)
	arm.taper(back,Vector3(0.,-.049,0.),.070,.048,cloth,.89,12)
	arm.taper(Vector3(0.,-.073,.013),Vector3(0.,-.048,0.),.051,.049,trim,.91,12)
	arm.taper(Vector3(0.,-.052,0.),Vector3(0.,-.020,0.),.048,.043,glove,.91,12)
	forearm = Node3D.new()
	add_child(forearm)
	finish(arm,forearm,first_person,shaded)
	arm = G.new()
	arm.smooth_skin = true
	arm.cushion(Vector3(0.,-.012,0.),Vector3(.080,.051,.056),Vector3(.022,.015,.017),glove)
	arm.cushion(Vector3(0.,.042,0.),Vector3(.091,.108,.043),Vector3(.024,.024,.016),glove)
	arm.cushion(Vector3(-.010,.040,-.017),Vector3(.066,.051,.011),Vector3(.012,.012,.005),Color("4a425b"))
	for stripe in 2:
		var y := .028 + stripe * .015
		arm.bar(Vector3(-.035,y,-.021),Vector3(.033,y-.008,-.020),.008,Color("e9cfaa"),.005)
	finish(arm,self,first_person,shaded)
	for finger in 5:
		var parent: Node3D = self
		var at: Vector3 = ROOTS[finger]
		var chain: Array[Node3D] = []
		for part in 3:
			var length: float = LENGTHS[finger][part]
			var radius := (.012-.0013*part) * (.84 if finger == 3 else 1.)
			var joint := Node3D.new()
			parent.add_child(joint)
			joint.position = at
			var segment := G.new()
			segment.smooth_skin = true
			segment.taper(Vector3.DOWN*.005,Vector3.UP*(length*.68),radius,radius*.98,glove if part == 0 else skin,.94,9)
			segment.taper(Vector3.UP*(length*.68),Vector3.UP*(length+.002),radius*.98,radius*.72,glove if part == 0 else skin,.94,9)
			if part == 0:
				segment.taper(Vector3.UP*.010,Vector3.UP*.019,radius*1.03,radius*1.02,Color("d9c0a4"),.96,9)
			finish(segment,joint,first_person,shaded)
			chain.append(joint)
			parent = joint
			at = Vector3.UP*length
		var tip := Node3D.new()
		parent.add_child(tip)
		tip.position = at
		tips.append(tip)
		joints.append(chain)
	nails = make_orbits(self,first_person)

func articulate(fold: Array[float], amount: float, time: float, aim: Vector3, light: Array[float]) -> void:
	for finger in 5:
		for part in 3:
			var joint: Node3D = joints[finger][part]
			var open: float = [.06,.09,.04][part]
			var closed: float = ([.75,.74,.38] if finger == 4 else [1.32,1.30,.80])[part]
			var bend := lerpf(closed*.84,lerpf(open,closed,fold[finger]),amount)
			var spread: float = SPREAD[finger] if part == 0 else 0.
			if finger == 4 and part == 0:
				spread += .82
			joint.rotation = Vector3(bend,.29 if finger == 4 and part == 0 else 0.,spread*(1.-fold[finger]*.63))
		var local_tip := global_transform.affine_inverse() * tips[finger].global_transform
		nails.place(finger,local_tip,aim,time,light[finger])

static func finish(geometry, parent: Node3D, first_person: bool, material: ShaderMaterial) -> void:
	var piece: MeshInstance3D = geometry.finish(parent)
	if first_person:
		piece.material_override = material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func make_orbits(parent: Node3D, first_person: bool) -> Orbit:
	if _spiral_mesh == null:
		_spiral_mesh = _make_spiral()
		_nail_mesh = _make_nail()
		_world_fx = _spell_material(false)
		_view_fx = _spell_material(true)
	var orbit := Orbit.new()
	parent.add_child(orbit)
	orbit.setup(_spiral_mesh,_nail_mesh,_view_fx if first_person else _world_fx)
	return orbit

static func _make_spiral() -> ArrayMesh:
	var geometry := G.new()
	# Deux rubans amincis aux extrémités, avec le cœur lumineux et une frange bleue.
	for strand in 2:
		for step in 32:
			var a := float(step)/32.
			var b := float(step+1)/32.
			for edging in 2:
				var width := .005 if edging == 0 else .0021
				var pulse := sin(PI*(a+b)*.5)
				var hue := Color(.16,.76,1.,pulse*.34) if edging == 0 else Color(.63,.94,1.,.28+.72*pulse)
				var p := _spiral_point(a,strand,-width*pulse)
				var q := _spiral_point(a,strand,width*pulse)
				var r := _spiral_point(b,strand,width*pulse)
				var s := _spiral_point(b,strand,-width*pulse)
				geometry.triangle(p,q,r,hue)
				geometry.triangle(p,r,s,hue)
	return geometry.st.commit()

static func _spiral_point(t: float, strand: int, offset: float) -> Vector3:
	var angle := t * 5.85 + PI * strand
	var radius := lerpf(.006,.035,t) + offset
	return Vector3(radius*cos(angle),-.003+.006*t,radius*sin(angle))

static func _make_nail() -> ArrayMesh:
	var geometry := G.new()
	var base := Vector3(0.,-.010,-.002)
	var left := Vector3(-.009,.003,0.)
	var right := Vector3(.009,.005,0.)
	var ridge := Vector3(0.,.009,-.005)
	var tip := Vector3(.002,.037,.006)
	geometry.triangle(base,left,ridge,Color("6793be"))
	geometry.triangle(base,ridge,right,Color("3b588b"))
	geometry.triangle(left,tip,ridge,Color("b8f5ff"))
	geometry.triangle(ridge,tip,right,Color("426689"))
	geometry.triangle(base,right,tip,Color("263e61"))
	geometry.triangle(base,tip,left,Color("91d9f9"))
	return geometry.st.commit()

static func _spell_material(first_person: bool) -> ShaderMaterial:
	var shader := Shader.new()
	var view_depth := "void vertex(){ POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.); POSITION.z = mix(POSITION.z, POSITION.w, .88); }" if first_person else ""
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
%s
void fragment(){
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tint;
	EMISSION = tint * .42;
	ALPHA = COLOR.a;
}
""" % view_depth
	var material := ShaderMaterial.new()
	material.shader = shader
	return material
