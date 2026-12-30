extends SceneTree
# Godot 4.7.2, depuis la racine du projet, en passant Course_Parkour.zip après --.
# Les rotations sont converties dans le repère des pièces articulées du personnage.
# Aucun maillage, matériau ou déplacement de la racine du mannequin n'est conservé.
const TURN := Basis(Vector3.UP, PI)
const ARM := Basis(Vector3.RIGHT, PI)
const LEG := Basis(Vector3.BACK, PI)
const BONES := ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR", "ArmL/Elbow", "ArmR/Elbow",
	"LegL/Knee", "LegR/Knee", "LegL/Knee/Shoe", "LegR/Knee/Shoe"]
const TARGET := "res://art/parkour.res"
var rig: Skeleton3D
var joints := {}
var hierarchy: Node
const EXTRA := [
	["Climb_Up_Loop","Climb_Idle_Loop","Climb_Left_Loop","Climb_Right_Loop","ClimbLedge","BackFlip"],
	["WallRun_L_Loop","WallRun_R_Loop","WallRun_Jump_L","WallRun_Jump_R","DoubleJump","NinjaJump_Double","SafetyVault","ClimbUp_2m"]
]
const HASHES := ["09ad6a1688229fda8ae7818b3417fedd496401993c2e0ce23523f5bf5f6dd94f",
	"a7191e25896d184088b779733610d80461679111225ef4c263ad578deba6b931"]
var foot_bind := Basis(Vector3.LEFT, Vector3(0,-.51,-.86), Vector3(0,-.86,.51)).orthonormalized().inverse()

func _initialize():
	bake.call_deferred()

func bone(id: String) -> Transform3D:
	if hierarchy:
		# Les exports de la bibliothèque CC0 sans maillage ont des nœuds articulés.
		if not joints.has(id):joints[id]=hierarchy.find_child(id,true,false)
		return Transform3D(TURN,Vector3.ZERO)*joints[id].global_transform
	if not joints.has(id):
		joints[id] = rig.find_bone(id)
		assert(joints[id] >= 0)
	return Transform3D(TURN,Vector3.ZERO) * rig.global_transform * rig.get_bone_global_pose(joints[id])

func pose() -> Array[Transform3D]:
	var bones: Array[Transform3D] = []
	bones.resize(12)
	var hips := (bone("thigh_l").origin + bone("thigh_r").origin) * .5
	var neck := bone("neck_01").origin
	var up := (neck - hips).normalized()
	var back := (-bone("spine_03").basis.x).cross(up).normalized()
	var chest := Basis(up.cross(back),up,back)
	bones[0] = Transform3D(chest,hips + .274 * up)
	var head := (bone("Head").basis * TURN * Basis(Vector3.RIGHT,.15)).orthonormalized()
	bones[1] = Transform3D(head,hips + .571*up + .153*head.y - .012*head.z)
	var sole := INF
	for i in 2:
		var side := "_l" if i == 0 else "_r"
		var sign_x := -1. if i == 0 else 1.
		var arm := (bone("upperarm"+side).basis * ARM).orthonormalized()
		var forearm := (bone("lowerarm"+side).basis * ARM).orthonormalized()
		var leg := (bone("thigh"+side).basis * LEG).orthonormalized()
		var calf := (bone("calf"+side).basis * LEG).orthonormalized()
		var shoe := (bone("foot"+side).basis * foot_bind).orthonormalized()
		var shoulder := bone("upperarm"+side).origin - neck + hips + up*.543
		var socket := hips + chest*Vector3(sign_x*.208,.45,0)
		bones[2+i] = Transform3D(arm,socket.lerp(shoulder,.69))
		bones[4+i] = Transform3D(leg,hips + (bone("thigh"+side).origin-hips)*1.12)
		bones[6+i] = Transform3D(arm.inverse()*forearm,Vector3(.014*sign_x,-.266,0))
		bones[8+i] = Transform3D(leg.inverse()*calf,Vector3(.009*sign_x,-.393,0))
		bones[10+i] = Transform3D(calf.inverse()*shoe,Vector3(0,-.393,.012))
		var ankle := bones[4+i]*bones[8+i]*bones[10+i]
		# Semelle et talon des chaussures d'Il Cono del Sol.
		for toe in [-.212,.09]:
			sole = minf(sole, (ankle * Vector3(0,-.128,toe)).y)
	# Préserver les envolées, mais recaler les appuis sur le sol du personnage.
	var lift := maxf(-sole,0.) if sole < 0. else -sole * (1.-smoothstep(.012,.065,sole))
	for i in 6:
		bones[i].origin += Vector3(0,lift,-.065)
	return bones

func cook(data: PackedByteArray, clip_name: String) -> Animation:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_buffer(data,"",state)
	assert(err == OK)
	var scene := doc.generate_scene(state,30.)
	root.add_child(scene)
	var rigs=scene.find_children("*","Skeleton3D")
	hierarchy=scene if rigs.is_empty() else null
	if hierarchy==null:rig=rigs[0]
	joints.clear()
	var player: AnimationPlayer = scene.find_children("*","AnimationPlayer")[0]
	assert(player.has_animation(clip_name),clip_name)
	player.play(clip_name)
	var clip := Animation.new()
	clip.length = player.get_animation(clip_name).length
	clip.resource_name = clip_name
	clip.loop_mode = Animation.LOOP_LINEAR if clip_name.ends_with("_Loop") else Animation.LOOP_NONE
	for i in BONES.size():
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath(BONES[i]))
	for i in 6:
		var track := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(track,NodePath(BONES[i]))
	for frame in range(roundi(clip.length*30.)+1):
		var time := minf(clip.length, frame/30.)
		player.seek(time,true)
		var sampled := pose()
		for i in BONES.size():
			clip.rotation_track_insert_key(i,time,sampled[i].basis.get_rotation_quaternion())
			if i < 6:
				clip.position_track_insert_key(12+i,time,sampled[i].origin)
	print(clip_name, " ", clip.track_get_key_count(0), " poses")
	scene.free()
	return clip

func bake():
	var input := OS.get_cmdline_user_args()
	var zip := ZIPReader.new()
	if input.size() != 3 or zip.open(input[0]) != OK:
		printerr("Fournir Course_Parkour.zip ual1.glb ual2.glb après --")
		quit(1)
		return
	var library := AnimationLibrary.new()
	for path in zip.get_files():
		if path.begins_with("Standard/GLB_individuels/") and path.ends_with(".glb"):
			var id := path.get_file().get_basename()
			library.add_animation(id,cook(zip.read_file(path),id))
	zip.close()
	for index in 2:
		var file := input[index+1]
		if FileAccess.get_sha256(file) != HASHES[index]:
			printerr("Export Quaternius inattendu — ",file)
			quit(1)
			return
		var data=FileAccess.get_file_as_bytes(file)
		for id in EXTRA[index]:
			library.add_animation(id,cook(data,id))
	var count := library.get_animation_list().size()
	if count != 41 or ResourceSaver.save(library,TARGET,ResourceSaver.FLAG_COMPRESS) != OK:
		quit(1)
		return
	print("Bibliothèque de ",count," mouvements générée.")
	quit()
