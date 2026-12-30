extends Node3D

const PACKED_MESH := preload("res://art/rika_model_mesh.res")
const BONE := Color("e8e1d6")
const PORCELAIN := Color("f9edda")
const RIDGE := Color("b7a9b5")
const INK := Color("231d2e")
const SHADE := Color("43384d")
const GUM := Color("503342")
const FINGERS := ["index", "middle", "ring", "little", "thumb"]
const CLAW_FLEX := [0.37, 0.89, 0.72]
const TAIL_POINTS := [Vector3(0, -0.16, 0.12), Vector3(0.10, -0.48, 0.37),
	Vector3(0.18, -0.81, 0.34), Vector3(0.02, -1.02, 0.02), Vector3(-0.15, -1.00, -0.38)]

static var _mesh_cache: ArrayMesh
var skeleton := Skeleton3D.new()
var _surface := MeshInstance3D.new()
var _material := StandardMaterial3D.new()
var _tool: SurfaceTool
var _bones := {}
var _origins := PackedVector3Array()
var _rest: Array[Transform3D] = []
var _pose: Array[Transform3D] = []
var _parent := PackedInt32Array()

func _ready() -> void:
	skeleton.name = "Skeleton"
	add_child(skeleton)
	_build_rig()
	if _mesh_cache == null:
		_mesh_cache = PACKED_MESH
	_surface.name = "Rika"
	_surface.mesh = _mesh_cache
	_surface.skeleton = NodePath("../Skeleton")
	_surface.skin = skeleton.create_skin_from_rest_transforms()
	_surface.custom_aabb = AABB(Vector3(-2, -1.4, -4.1), Vector3(4, 3.6, 5.3))
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.82
	_material.rim_enabled = true
	_material.rim = 0.42
	_material.rim_tint = 0.25
	_surface.material_override = _material
	add_child(_surface)
	pose(0.0, 0.0, 1, 1.8, 1.0)

# Régénérer après modification de la sculpture avec tests/rika_model.gd -- --bake.
func bake_mesh() -> ArrayMesh:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_body()
	_build_head()
	_build_tail()
	for side in [-1, 1]:
		_build_arm(side)
	_tool.index()
	var mesh := _tool.commit()
	_tool = null
	return mesh

func _build_rig() -> void:
	_bone("root", "", Vector3.ZERO)
	_bone("pelvis", "root", Vector3(0, -0.15, 0.13))
	_bone("spine_low", "pelvis", Vector3(0, 0.12, 0.07))
	_bone("spine_mid", "spine_low", Vector3(0, 0.36, 0.00))
	_bone("chest", "spine_mid", Vector3(0, 0.64, -0.10))
	_bone("neck_low", "chest", Vector3(0, 0.86, -0.23))
	_bone("neck_high", "neck_low", Vector3(0, 1.05, -0.41))
	_bone("skull", "neck_high", Vector3(0, 1.30, -0.56))
	_bone("jaw", "skull", Vector3(0, 1.13, -0.45))
	_bone("crest", "skull", Vector3(0, 1.52, -0.39))
	for segment in 4:
		_bone("tail%d" % segment, "pelvis" if segment == 0 else "tail%d" % (segment - 1), TAIL_POINTS[segment])
	for side in [-1, 1]:
		var suffix := _suffix(side)
		var split: Vector3 = TAIL_POINTS[4] + Vector3(side * 0.06, 0, 0)
		_bone("fork0" + suffix, "tail3", split)
		_bone("fork1" + suffix, "fork0" + suffix, split + Vector3(side * 0.18, 0.14, -0.20))
	for side in [-1, 1]:
		var suffix := _suffix(side)
		_bone("clavicle" + suffix, "chest", Vector3(side * 0.30, 0.68, -0.08))
		_bone("upper" + suffix, "clavicle" + suffix, Vector3(side * 0.62, 0.61, -0.11))
		_bone("forearm" + suffix, "upper" + suffix, Vector3(side * 0.96, 0.14, -0.41))
		_bone("hand" + suffix, "forearm" + suffix, Vector3(side * 1.04, -0.41, -0.67))
		for finger in FINGERS.size():
			var name: String = FINGERS[finger]
			var thumb := finger == 4
			var spread := -0.155 if thumb else (finger - 1.5) * 0.091
			var point := _origin("hand" + suffix) + Vector3(side * spread, -0.15 if thumb else -0.24, -0.03)
			var segment_step := Vector3(side * (-0.075 if thumb else spread * 0.26), -0.081 if thumb else -0.09, -0.035)
			for segment in 3:
				var parent := "hand" + suffix if segment == 0 else "%s%d%s" % [name, segment - 1, suffix]
				_bone("%s%d%s" % [name, segment, suffix], parent, point + segment_step * segment)
	_pose.resize(skeleton.get_bone_count())
	skeleton.reset_bone_poses()

func _bone(name: String, parent: String, at: Vector3) -> void:
	var index := skeleton.add_bone(name)
	var parent_index: int = _bones.get(parent, -1)
	var relative := at if parent_index < 0 else at - _origins[parent_index]
	var rest := Transform3D(Basis.IDENTITY, relative)
	if parent_index >= 0:
		skeleton.set_bone_parent(index, parent_index)
	skeleton.set_bone_rest(index, rest)
	_bones[name] = index
	_origins.append(at)
	_parent.append(parent_index)
	_rest.append(rest)

func _suffix(side: int) -> String:
	return "_L" if side < 0 else "_R"

func _origin(bone: String) -> Vector3:
	return _origins[_bones[bone]]

func _build_body() -> void:
	_loft([Vector3(0, -0.29, 0.13), _origin("pelvis"), _origin("spine_low"), _origin("spine_mid"),
		_origin("chest"), Vector3(0, 0.79, -0.14), _origin("neck_low")],
		[Vector2(0.06, 0.09), Vector2(0.19, 0.18), Vector2(0.26, 0.20), Vector2(0.40, 0.22),
		Vector2(0.49, 0.26), Vector2(0.35, 0.25), Vector2(0.15, 0.14)],
		["pelvis", "pelvis", "spine_low", "spine_mid", "chest", "chest", "neck_low"], SHADE, 18)
	for side in [-1, 1]:
		var suffix := _suffix(side)
		var deltoid := _origin("upper" + suffix)
		_loft([Vector3(side * 0.12, 0.65, -0.10), _origin("clavicle" + suffix), deltoid,
			deltoid.lerp(_origin("forearm" + suffix), 0.25)],
			[Vector2(0.09, 0.11), Vector2(0.24, 0.24), Vector2(0.245, 0.23), Vector2(0.12, 0.14)],
			["chest", "clavicle" + suffix, "upper" + suffix, "upper" + suffix], BONE, 18, 0.034)
		for rib in 6:
			var t := float(rib) / 5.0
			var y := lerpf(0.66, 0.05, t)
			var x := lerpf(0.50, 0.27, t)
			var z := lerpf(0.09, 0.22, t)
			var bone := "chest" if rib < 2 else ("spine_mid" if rib < 4 else "spine_low")
			var thickness := lerpf(0.072, 0.046, t)
			_loft([Vector3(side * 0.13, y + 0.04, z + 0.08), Vector3(side * x * 0.75, y + 0.025, z + 0.036),
				Vector3(side * x, y, z - 0.12), Vector3(side * x * 0.87, y - 0.058, z - 0.31),
				Vector3(side * x * 0.49, y - 0.080 + t * 0.05, z - 0.40), Vector3(side * 0.048, y - 0.045 + t * 0.07, z - 0.42)],
				[Vector2.ONE * thickness * 0.85, Vector2.ONE * thickness, Vector2.ONE * thickness * 1.02,
				Vector2.ONE * thickness * 0.84, Vector2.ONE * thickness * 0.67, Vector2.ONE * 0.022],
				[bone, bone, bone, bone, bone, bone], BONE.lerp(RIDGE, t * 0.37), 12, 0.0, true)
		_loft([Vector3(side * 0.10, 0.69, -0.29), Vector3(side * 0.27, 0.73, -0.32),
			Vector3(side * 0.46, 0.72, -0.26), Vector3(side * 0.59, 0.65, -0.22)],
			[Vector2(0.026, 0.025), Vector2(0.071, 0.057), Vector2(0.057, 0.053), Vector2(0.030, 0.022)],
			["chest", "chest", "clavicle" + suffix, "upper" + suffix], PORCELAIN, 10, 0.03, true)
		_loft([Vector3(side * 0.35, 0.72, -0.21), Vector3(side * 0.208, 0.83, -0.37),
			Vector3(side * 0.157, 0.99, -0.53), Vector3(side * 0.232, 1.14, -0.57)],
			[Vector2(0.027, 0.031), Vector2(0.076, 0.062), Vector2(0.063, 0.045), Vector2(0.035, 0.029)],
			["chest", "neck_low", "neck_high", "skull"], BONE, 12, 0.02, true)
		_arm_talon(Vector3(side * 0.28, 0.73, 0.14), Vector3(side * 0.51, 0.85, 0.31),
			Vector3(side * 0.63, 0.93, 0.35), 0.10, "clavicle" + suffix, RIDGE)
	_loft([Vector3(0, 0.01, -0.19), Vector3(0, 0.24, -0.24), Vector3(0, 0.55, -0.34), Vector3(0, 0.74, -0.29)],
		[Vector2(0.035, 0.046), Vector2(0.072, 0.082), Vector2(0.115, 0.069), Vector2(0.034, 0.040)],
		["spine_low", "spine_mid", "chest", "chest"], PORCELAIN, 12)
	for index in 7:
		var p := Vector3(0, 0.08 + index * 0.106, 0.27 - index * 0.009)
		var bone := "spine_low" if index < 2 else ("spine_mid" if index < 5 else "chest")
		_arm_talon(p, p + Vector3(0, 0.015, 0.15), p + Vector3(0, 0.076, 0.19), 0.104, bone, BONE)
		for side in [-1, 1]:
			var width := 0.127 + 0.014 * index
			_arm_talon(p - Vector3(0, 0, 0.045), p + Vector3(side * width * 0.70, 0.013, 0.073),
				p + Vector3(side * width, 0.048, 0.07), 0.055 + index * 0.002, bone, BONE.lerp(RIDGE, 0.26))
	_loft([_origin("chest"), _origin("neck_low"), _origin("neck_high"), _origin("skull")],
		[Vector2(0.20, 0.18), Vector2(0.255, 0.23), Vector2(0.215, 0.17), Vector2(0.11, 0.16)],
		["chest", "neck_low", "neck_high", "skull"], RIDGE, 16, 0.075)

func _build_head() -> void:
	# La face est un seul volume osseux rayé, sans cavité oculaire.
	_loft([Vector3(0, 1.155, -0.69), Vector3(0, 1.23, -0.70), Vector3(0, 1.37, -0.66),
		Vector3(0, 1.49, -0.59), Vector3(0, 1.60, -0.47), Vector3(0, 1.65, -0.42)],
		[Vector2(0.24, 0.19), Vector2(0.325, 0.25), Vector2(0.337, 0.285),
		Vector2(0.283, 0.267), Vector2(0.19, 0.19), Vector2(0.04, 0.045)],
		["skull", "skull", "skull", "skull", "skull", "skull"], PORCELAIN, 72, 0.078, true)
	# Les cannelures suivent la face d’une seule pièce, du front aux racines des dents.
	for index in range(-4, 5):
		var sweep := index * 0.189
		var arc := sqrt(1.0 - sweep * sweep)
		var offset := absf(sweep) * 0.036
		_loft([Vector3(sweep * 0.07, 1.643 - offset, -0.48 - arc * 0.127),
			Vector3(sweep * 0.247, 1.613 - offset, -0.60 - arc * 0.220),
			Vector3(sweep * 0.322, 1.486 - offset, -0.67 - arc * 0.281),
			Vector3(sweep * 0.325, 1.326 - offset, -0.694 - arc * 0.259),
			Vector3(sweep * 0.257, 1.197 - offset * 0.38, -0.70 - arc * 0.214)],
			[Vector2(0.008, 0.006), Vector2(0.021, 0.017), Vector2(0.025, 0.019),
			Vector2(0.027, 0.016), Vector2(0.006, 0.005)],
			["skull", "skull", "skull", "skull", "skull"], PORCELAIN, 9, 0.0, true)
	_loft([Vector3(0, 0.912, -0.68), Vector3(0, 0.966, -0.67), Vector3(0, 1.063, -0.64), Vector3(0, 1.21, -0.61)],
		[Vector2(0.14, 0.085), Vector2(0.245, 0.199), Vector2(0.275, 0.227), Vector2(0.239, 0.22)],
		["jaw", "jaw", "jaw", "skull"], INK, 18)
	for side in [-1, 1]:
		_loft([Vector3(side * 0.30, 1.16, -0.46), Vector3(side * 0.30, 1.02, -0.54),
			Vector3(side * 0.23, 0.938, -0.70), Vector3(side * 0.11, 0.931, -0.81), Vector3(0, 0.957, -0.865)],
			[Vector2(0.10, 0.077), Vector2(0.075, 0.065), Vector2(0.073, 0.066), Vector2(0.063, 0.056), Vector2(0.051, 0.046)],
			["jaw", "jaw", "jaw", "jaw", "jaw"], BONE, 12, 0.065)
		_loft([Vector3(side * 0.07, 1.61, -0.52), Vector3(side * 0.17, 1.58, -0.49),
			Vector3(side * 0.25, 1.54, -0.39), Vector3(side * 0.31, 1.59, -0.24),
			Vector3(side * 0.30, 1.66, -0.13), Vector3(side * 0.25, 1.70, -0.09)],
			[Vector2(0.05, 0.05), Vector2(0.086, 0.074), Vector2(0.092, 0.075), Vector2(0.075, 0.066),
			Vector2(0.050, 0.041), Vector2(0.011, 0.009)],
			["skull", "skull", "crest", "crest", "crest", "crest"], BONE, 12)
		for horn in 5:
			var at := Vector3(side * (0.095 + horn * 0.025), 1.55 - horn * 0.025, -0.42 + horn * 0.113)
			var bow := Vector3(side * (0.083 + horn * 0.009), 0.23 - horn * 0.025, 0.12)
			_arm_talon(at, at + bow * 0.66, at + bow + Vector3(-side * 0.03, 0.015, 0.052),
				0.078 - horn * 0.006, "crest", PORCELAIN.lerp(RIDGE, horn * 0.10))
	for spine in 5:
		var p := Vector3(0, 1.46 - 0.002 * spine, -0.31 + spine * 0.111)
		_arm_talon(p, p + Vector3(0, 0.20 - spine * 0.016, 0.07), p + Vector3(0, 0.385 - spine * 0.036, 0.16),
			0.115 - spine * 0.012, "crest", BONE)
	_loft([Vector3(-0.295, 1.204, -0.65), Vector3(-0.218, 1.196, -0.785), Vector3(-0.105, 1.177, -0.887),
		Vector3(0, 1.175, -0.908), Vector3(0.105, 1.177, -0.887), Vector3(0.218, 1.196, -0.785), Vector3(0.295, 1.204, -0.65)],
		[Vector2(0.024, 0.022), Vector2(0.032, 0.026), Vector2(0.031, 0.023), Vector2(0.026, 0.023),
		Vector2(0.031, 0.023), Vector2(0.032, 0.026), Vector2(0.024, 0.022)],
		["skull", "skull", "skull", "skull", "skull", "skull", "skull"], GUM, 8)
	_teeth(true)
	_teeth(false)

func _teeth(upper: bool) -> void:
	var count := 13 if upper else 12
	var bone := "skull" if upper else "jaw"
	var sign_y := -1.0 if upper else 1.0
	for tooth in count:
		var u := float(tooth) / float(count - 1) * 2.0 - 1.0
		var x := u * (0.295 if upper else 0.255)
		var y := (1.176 if upper else 0.973) + u * u * (0.020 if upper else 0.018)
		var z := (-0.918 if upper else -0.885) + u * u * 0.25
		var length := (0.104 if upper else 0.079) + 0.026 * sin(float(tooth) * 4.2) + absf(u) * 0.039
		var at := Vector3(x, y, z)
		var tip := at + Vector3(-u * 0.023, sign_y * length, 0.027)
		_arm_talon(at - Vector3(0, sign_y * 0.012, 0.002), at.lerp(tip, 0.52), tip,
			0.027 if upper else 0.023, bone, PORCELAIN)

func _build_tail() -> void:
	_loft(Array(TAIL_POINTS), [Vector2(0.22, 0.20), Vector2(0.33, 0.29), Vector2(0.288, 0.245),
		Vector2(0.21, 0.18), Vector2(0.128, 0.113)], ["tail0", "tail1", "tail2", "tail3", "tail3"], INK, 22, 0.18, true)
	for side in [-1, 1]:
		var suffix := _suffix(side)
		var split := _origin("fork0" + suffix)
		var bend := _origin("fork1" + suffix)
		_loft([split, split.lerp(bend, 0.43), bend, bend + Vector3(side * 0.18, 0.15, -0.10),
			bend + Vector3(side * 0.26, 0.26, -0.26)], [Vector2(0.124, 0.108), Vector2(0.133, 0.112),
			Vector2(0.096, 0.086), Vector2(0.043, 0.036), Vector2(0.004, 0.004)],
			["fork0" + suffix, "fork0" + suffix, "fork1" + suffix, "fork1" + suffix, "fork1" + suffix], INK, 14, 0.13, true)
		_loft([_origin("tail0") + Vector3(side * 0.13, 0, 0.16), _origin("tail1") + Vector3(side * 0.18, 0.05, 0.23),
			_origin("tail2") + Vector3(side * 0.16, 0.04, 0.23), _origin("tail3") + Vector3(side * 0.12, 0.037, 0.16),
			split + Vector3(side * 0.05, 0.07, 0.025)], [Vector2(0.023, 0.019), Vector2(0.042, 0.025),
			Vector2(0.044, 0.032), Vector2(0.035, 0.023), Vector2(0.004, 0.004)],
			["tail0", "tail1", "tail2", "tail3", "fork0" + suffix], SHADE, 7)
		for strand in 2:
			var spacing := strand * 0.095
			_loft([_origin("tail1") + Vector3(side * (0.25 - spacing), 0.040, 0.16),
				_origin("tail2") + Vector3(side * (0.24 - spacing), 0.047, 0.13),
				_origin("tail3") + Vector3(side * (0.16 - spacing), 0.064, 0.13),
				split + Vector3(side * 0.032, 0.103 - spacing * 0.40, 0.034),
				bend + Vector3(side * 0.07, 0.045 - spacing * 0.30, -0.037),
				bend + Vector3(side * (0.18 - spacing), 0.21, -0.18)],
				[Vector2(0.015, 0.013), Vector2(0.032, 0.022), Vector2(0.035, 0.026),
				Vector2(0.03, 0.021), Vector2(0.018, 0.013), Vector2(0.003, 0.003)],
				["tail1", "tail2", "tail3", "fork0" + suffix, "fork1" + suffix, "fork1" + suffix],
				INK.lerp(SHADE, 0.70 - strand * 0.25), 8, 0.0, true)

func _build_arm(side: int) -> void:
	var suffix := _suffix(side)
	var upper := "upper" + suffix
	var lower := "forearm" + suffix
	var hand := "hand" + suffix
	var shoulder := _origin(upper)
	var elbow := _origin(lower)
	var wrist := _origin(hand)
	_loft([shoulder - Vector3(side * 0.05, -0.06, -0.03), shoulder.lerp(elbow, 0.18),
		shoulder.lerp(elbow, 0.48), shoulder.lerp(elbow, 0.83), elbow, elbow.lerp(wrist, 0.24),
		elbow.lerp(wrist, 0.45), elbow.lerp(wrist, 0.68), wrist],
		[Vector2(0.17, 0.16), Vector2(0.222, 0.208), Vector2(0.201, 0.177),
		Vector2(0.14, 0.13), Vector2(0.117, 0.119), Vector2(0.186, 0.162), Vector2(0.173, 0.138),
		Vector2(0.126, 0.104), Vector2(0.076, 0.070)],
		[upper, upper, [upper, lower, 0.25], [upper, lower, 0.75], lower, lower,
		[lower, hand, 0.28], [lower, hand, 0.65], hand], BONE, 19, 0.054)
	# Chaque ventre musculaire se fond dans l’os de part et d’autre du coude.
	for muscle in 2:
		var offset := 1.0 if muscle == 0 else -1.0
		_loft([shoulder + Vector3(side * 0.03, 0.026, -0.069 * offset),
			shoulder.lerp(elbow, 0.27) + Vector3(side * 0.011, -0.02, -0.163 * offset),
			shoulder.lerp(elbow, 0.54) + Vector3(-side * 0.03, -0.03, -0.155 * offset),
			shoulder.lerp(elbow, 0.81) + Vector3(-side * 0.023, -0.025, -0.11 * offset),
			elbow + Vector3(-side * 0.031, -0.025, -0.074 * offset)],
			[Vector2(0.036, 0.037), Vector2(0.104, 0.077), Vector2(0.092, 0.061),
			Vector2(0.058, 0.041), Vector2(0.024, 0.021)],
			[upper, upper, upper, lower, lower], BONE.lerp(PORCELAIN, 0.35), 10, 0.0, true)
		_loft([elbow + Vector3(side * 0.04, 0, -0.065 * offset),
			elbow.lerp(wrist, 0.24) + Vector3(side * 0.032, -0.02, -0.142 * offset),
			elbow.lerp(wrist, 0.52) + Vector3(side * 0.044, -0.019, -0.128 * offset),
			elbow.lerp(wrist, 0.81) + Vector3(side * 0.03, 0, -0.070 * offset),
			wrist + Vector3(side * 0.025, -0.024, -0.052 * offset)],
			[Vector2(0.03, 0.027), Vector2(0.104, 0.071), Vector2(0.079, 0.043), Vector2(0.053, 0.028),
			Vector2(0.018, 0.015)], [lower, lower, lower, hand, hand], BONE.lerp(RIDGE, offset * 0.10 + 0.12), 10, 0.0, true)
	_arm_talon(elbow + Vector3(side * 0.09, 0.01, 0.05), elbow + Vector3(side * 0.19, -0.04, 0.16),
		elbow + Vector3(side * 0.23, 0.015, 0.23), 0.078, lower, RIDGE)
	_loft([wrist, wrist + Vector3(0, -0.10, -0.015), wrist + Vector3(0, -0.200, -0.022), wrist + Vector3(0, -0.252, -0.041)],
		[Vector2(0.082, 0.069), Vector2(0.177, 0.074), Vector2(0.188, 0.059), Vector2(0.12, 0.035)],
		[hand, hand, hand, hand], BONE, 16, 0.057)
	for name: String in FINGERS:
		var phalanx := name + "0" + suffix
		var middle := name + "1" + suffix
		var distal := name + "2" + suffix
		var base := _origin(phalanx)
		var joint := _origin(middle)
		var tip := _origin(distal)
		var thumb := name == "thumb"
		var root := base + Vector3(side * (0.042 if thumb else 0.0), 0.025, 0.012)
		var dorsum := Vector3(0, 0.0, -0.035)
		_loft([wrist.lerp(root, 0.20) + dorsum * 1.4, wrist.lerp(root, 0.52) + dorsum * 1.8,
			root + dorsum, base + dorsum], [Vector2(0.008, 0.012), Vector2(0.018, 0.017),
			Vector2(0.024, 0.018), Vector2(0.013, 0.01)], [hand, hand, hand, phalanx], BONE, 8, 0.0, true)
		_loft([root, base, base.lerp(joint, 0.55), joint, joint.lerp(tip, 0.53), tip],
			[Vector2(0.044, 0.042), Vector2(0.044, 0.040), Vector2(0.032, 0.028), Vector2(0.037, 0.033),
			Vector2(0.027, 0.024), Vector2(0.026, 0.023)],
			[hand, phalanx, phalanx, middle, middle, distal], BONE, 10, 0.0, true)
		_arm_talon(tip, tip + Vector3(side * (0.028 if thumb else 0.0), -0.089, -0.039),
			tip + Vector3(0, -0.132 + (0.022 if thumb else 0.0), -0.103), 0.033, distal, PORCELAIN)

func _arm_talon(start: Vector3, bend: Vector3, end: Vector3, radius: float, bone: String, color: Color) -> void:
	_loft([start, start.lerp(bend, 0.53), bend, bend.lerp(end, 0.65), end],
		[Vector2(radius, radius * 0.80), Vector2(radius * 0.85, radius * 0.72),
		Vector2(radius * 0.59, radius * 0.57), Vector2(radius * 0.27, radius * 0.30), Vector2.ONE * 0.0015],
		[bone, bone, bone, bone, bone], color, 7)

func _loft(points: Array, radii: Array, weights: Array, color: Color, sides: int, grooves := 0.0, smooth_path := false) -> void:
	if smooth_path:
		var refined_points := []
		var refined_radii := []
		var refined_weights := []
		for i in range(points.size() - 1):
			var prior := maxi(0, i - 1)
			var later := mini(points.size() - 1, i + 2)
			refined_points.append(points[i])
			refined_points.append(points[i].cubic_interpolate(points[i + 1], points[prior], points[later], 0.5))
			refined_radii.append(radii[i])
			refined_radii.append(radii[i].cubic_interpolate(radii[i + 1], radii[prior], radii[later], 0.5))
			refined_weights.append(weights[i])
			refined_weights.append([weights[i], weights[i + 1], 0.5])
		points = refined_points + [points.back()]
		radii = refined_radii + [radii.back()]
		weights = refined_weights + [weights.back()]
	var rings: Array[Array] = []
	var count := points.size()
	var axis: Vector3 = (points.back() - points[0]).normalized()
	var reference := Vector3.UP if absf(axis.dot(Vector3.BACK)) > 0.85 else Vector3.BACK
	var across := (Vector3(points[1]) - Vector3(points[0])).cross(reference).normalized()
	for ring in count:
		var row := []
		var previous: Vector3 = points[maxi(0, ring - 1)]
		var next: Vector3 = points[mini(count - 1, ring + 1)]
		var tangent := (next - previous).normalized()
		# Transporter le repère du profil le long de la courbe sans retourner les faces.
		across = across.slide(tangent).normalized()
		var depth := across.cross(tangent)
		var radius: Vector2 = radii[ring]
		var slope: Vector2 = (radii[maxi(0, ring - 1)] - radii[mini(count - 1, ring + 1)]) / maxf(0.01, previous.distance_to(next))
		for spoke in sides:
			var angle := TAU * spoke / sides
			var scallop := cos(angle * (12.0 if sides >= 40 else 5.0))
			var width := 1.0 + scallop * grooves
			var horizontal := cos(angle)
			var vertical := sin(angle)
			var point: Vector3 = points[ring] + (across * horizontal * radius.x + depth * vertical * radius.y) * width
			var normal := (across * horizontal / radius.x + depth * vertical / radius.y).normalized()
			normal = (normal + tangent * (absf(horizontal) * slope.x + absf(vertical) * slope.y)).normalized()
			var shade := 0.03 * sin(angle * 2.0 + ring * 0.67) + (1.0 - scallop) * grooves * 1.38
			row.append([point, normal, color.darkened(maxf(0.0, shade))])
		rings.append(row)
	for ring in range(count - 1):
		for spoke in sides:
			var next := (spoke + 1) % sides
			_emit(rings[ring][spoke], weights[ring])
			_emit(rings[ring][next], weights[ring])
			_emit(rings[ring + 1][next], weights[ring + 1])
			_emit(rings[ring][spoke], weights[ring])
			_emit(rings[ring + 1][next], weights[ring + 1])
			_emit(rings[ring + 1][spoke], weights[ring + 1])
	for cap in [0, count - 1]:
		var normal: Vector3 = (points[cap] - points[1 if cap == 0 else count - 2]).normalized()
		for spoke in sides:
			var next := (spoke + 1) % sides
			var a := next if cap == 0 else spoke
			var b := spoke if cap == 0 else next
			_emit([points[cap], normal, color.darkened(0.07)], weights[cap])
			_emit([rings[cap][a][0], normal, rings[cap][a][2]], weights[cap])
			_emit([rings[cap][b][0], normal, rings[cap][b][2]], weights[cap])

func _emit(vertex: Array, influence: Variant) -> void:
	var bones := PackedInt32Array([0, 0, 0, 0])
	var weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	if influence is String:
		bones[0] = _bones[influence]
	else:
		bones[0] = _bones[influence[0]]
		bones[1] = _bones[influence[1]]
		weights[0] = 1.0 - influence[2]
		weights[1] = influence[2]
	_tool.set_bones(bones)
	_tool.set_weights(weights)
	_tool.set_color(vertex[2])
	_tool.set_normal(vertex[1])
	_tool.add_vertex(vertex[0])

func pose(time: float, strike: float, side: int, reach: float, opacity: float) -> void:
	if not is_node_ready():
		return
	strike = clampf(strike, 0.0, 1.0)
	opacity = clampf(opacity, 0.0, 1.0)
	_surface.visible = opacity > 0.001
	_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if opacity >= 0.999 else BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_material.albedo_color.a = opacity
	var active_side := -1 if side < 0 else 1
	var inhale := sin(time * 4.3)
	var windup := smoothstep(0.0, 0.41, strike) * (1.0 - smoothstep(0.41, 1.0, strike))
	var impact := smoothstep(0.61, 1.0, strike)
	var twist := active_side * (0.44 * windup - 0.49 * impact)
	for index in _rest.size():
		var local := _rest[index]
		match skeleton.get_bone_name(index):
			"root":
				local.origin.y += inhale * 0.035 + windup * 0.04 - impact * 0.07
				local.origin.z -= impact * 0.09
			"spine_low":
				local.basis = Basis(Vector3.RIGHT, 0.08 * windup - 0.08 * impact)
			"spine_mid":
				local.basis = Basis(Vector3.UP, twist * 0.48)
			"chest":
				local.basis = Basis(Vector3.UP, twist * 0.52) * Basis(Vector3.RIGHT, inhale * 0.037 - 0.20 * impact)
			"neck_low":
				local.basis = Basis(Vector3.RIGHT, -0.12 * strike)
			"neck_high":
				local.basis = Basis(Vector3.UP, sin(time * 2.1) * 0.07 * (1.0 - strike) - twist * 0.60)
			"skull":
				local.basis = Basis(Vector3.UP, -twist * 0.40) * Basis(Vector3.RIGHT, sin(time * 2.5) * 0.045 - 0.18 * impact)
			"jaw":
				local.basis = Basis(Vector3.RIGHT, -0.06 - 0.025 * inhale - 0.10 * windup - 0.25 * impact)
			"crest":
				local.basis = Basis(Vector3.RIGHT, sin(time * 3.4 - 0.82) * 0.04)
			"tail0", "tail1", "tail2", "tail3", "fork0_L", "fork0_R", "fork1_L", "fork1_R":
				local.basis = Basis(Vector3.UP, sin(time * 3.7 - index * 0.45) * 0.18) * Basis(Vector3.RIGHT, sin(time * 4.3 - index * 0.31) * 0.10)
		_write(index, local)
	for arm_side in [-1, 1]:
		var active: bool = arm_side == active_side
		_pose_arm(time, strike if active else 0.0, windup if active else 0.0, impact if active else 0.0, arm_side, reach)

func _pose_arm(time: float, strike: float, windup: float, impact: float, side: int, reach: float) -> void:
	var suffix := _suffix(side)
	var upper: int = _bones["upper" + suffix]
	var forearm: int = _bones["forearm" + suffix]
	var hand: int = _bones["hand" + suffix]
	var shoulder := _pose[upper].origin
	var elbow := _pose[forearm].origin
	var wrist := _pose[hand].origin + Vector3(side * sin(time * 4.6) * 0.038, sin(time * 4.1 + side) * 0.042, 0)
	var target := Vector3(0, 0.45, -maxf(0.0, reach))
	var extension := target - shoulder
	# Le coude mène le crochet. Le poignet monte sur l’extérieur avant de revenir au point d’impact.
	var sweep := smoothstep(0.05, 0.98, strike)
	var driven_elbow := shoulder + extension * 0.51 + Vector3(side * 0.26, 0.08, 0.05)
	elbow = elbow.lerp(driven_elbow, sweep) + Vector3(side * 0.23, 0.32, 0.19) * windup
	wrist = wrist.lerp(target, sweep) + Vector3(side * 0.47, 0.61, 0.04) * windup
	_aim(upper, forearm, shoulder, elbow)
	_aim(forearm, hand, elbow, wrist)
	var direction := (wrist - elbow).normalized()
	var rake := side * (0.58 * windup - 0.84 * impact)
	var palm := Basis(direction, rake) * Basis(Quaternion(Vector3.DOWN, direction))
	var hand_pose := Transform3D(palm, wrist)
	_write(hand, _pose[forearm].affine_inverse() * hand_pose)
	for finger_index in FINGERS.size():
		var finger: String = FINGERS[finger_index]
		var span := -1.75 if finger == "thumb" else finger_index - 1.5
		for segment in 3:
			var bone: int = _bones["%s%d%s" % [finger, segment, suffix]]
			var local := _rest[bone]
			var idle := 0.15 + 0.047 * sin(time * 6.0 + bone * 0.31)
			var flex := idle * (1.0 - strike) - windup * (0.25 if segment == 0 else 0.16)
			flex += impact * (CLAW_FLEX[segment] + finger_index * 0.036)
			if finger == "thumb":
				flex *= 0.63
			var spread := side * span * (0.23 * windup - 0.065 * impact) if segment == 0 else 0.0
			local.basis = Basis(Vector3.BACK, spread) * Basis(Vector3.RIGHT, -flex)
			_write(bone, local)

func _aim(bone: int, next: int, origin: Vector3, target: Vector3) -> void:
	var rotation := Basis(Quaternion(_rest[next].origin.normalized(), (target - origin).normalized()))
	var transform := Transform3D(rotation, origin)
	_write(bone, _pose[_parent[bone]].affine_inverse() * transform)

func _write(index: int, local: Transform3D) -> void:
	var parent := _parent[index]
	_pose[index] = local if parent < 0 else _pose[parent] * local
	skeleton.set_bone_pose(index, local)
