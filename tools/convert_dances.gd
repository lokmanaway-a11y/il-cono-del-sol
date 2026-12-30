extends SceneTree
# godot --headless --script tools/convert_dances.gd -- /chemin/Etage-1-9-Danses
# N'ouvrir que les canaux d'animation des GLB. Les maillages du mannequin,
# les textures et le reste du pack de travail restent hors du projet.
const TARGET := "res://art/danses.res"
const TURN := Basis(Vector3.UP, PI)
const JOINTS := ["Hips","Spine","Chest","Neck","Head","RightUpperArm","RightLowerArm",
	"RightHand","RightUpperLeg","RightLowerLeg","RightFoot","LeftUpperArm","LeftLowerArm",
	"LeftHand","LeftUpperLeg","LeftLowerLeg","LeftFoot"]
const TRACKS := ["Body","Head","ArmL","ArmR","LegL","LegR","ArmL/Elbow","ArmR/Elbow",
	"LegL/Knee","LegR/Knee","LegL/Knee/Shoe","LegR/Knee/Shoe","ArmL/Wrist","ArmR/Wrist"]
const SCALE := .393 / .2865
var offsets:Array[Vector3]=[]
var parent:=PackedInt32Array()
var moves:Array[Basis]=[]
var positions:Array[Vector3]=[]
var local:Array[Basis]=[]
var rest_arm:Array[Basis]=[]
var rest_forearm:Array[Basis]=[]

func _initialize():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("Donner le dossier de travail décompressé après --")
		quit(2)
		return
	var dir:=args[0]
	var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("Catalogue.json")))
	var ref:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(catalog.rig)))
	assert(ref.nodes.size()==17 and ref.up=="+Y" and ref.front=="+Z" and catalog.dances.size()==9)
	parent.resize(17)
	moves.resize(17)
	positions.resize(17)
	local.resize(17)
	for i in 17:
		var j:Dictionary=ref.nodes[i]
		assert(j.name==JOINTS[i])
		offsets.append(TURN*vec(j.translation))
		for child in j.get("children",[]):parent[int(child)]=i
	for i in 2:
		var arm:=11 if i==0 else 5
		var side:=i*2.-1.
		rest_arm.append(align(Vector3(.014*side,-.266,0.),offsets[arm+1]))
		# La main droite du mannequin part le long de +Z, la gauche vers -Y.
		rest_forearm.append(align(Vector3(0.,-.23,-.008),offsets[arm+2]))
	var library:=AnimationLibrary.new()
	for row:Dictionary in catalog.dances:
		var file:=dir.path_join(row.glb)
		var clip:=retarget(file,row)
		if clip==null:
			printerr("Extrait invalide ",row.name)
			quit(2)
			return
		# Sortie unique du jeu. Le pack source et les pistes de travail
		# ne sont pas distribués comme fichiers autonomes.
		var sound:=AudioStreamMP3.load_from_file(dir.path_join(row.audio))
		if sound==null or absf(sound.get_length()-float(row.duration))>.1:
			printerr("Son absent ou durée incorrecte pour ",row.name)
			quit(3)
			return
		sound.loop=row.loop
		clip.set_meta("son",sound)
		var entry:Dictionary=preload("res://art/emotes.gd").DANCES[int(row.id)]
		for key in ["name","title","slot","duration","loop","id"]:
			assert(entry[key]==row[key], "Catalogue de danse incompatible pour "+row.name+" / "+key)
		library.add_animation(str(int(row.id)),clip)
		print(row.name," · ",clip.track_get_key_count(0)," poses · ",clip.get_meta("duration")," s")
	quit(ResourceSaver.save(library,TARGET,ResourceSaver.FLAG_COMPRESS))

func vec(a:Array)->Vector3:
	return Vector3(a[0],a[1],a[2])

func align(axis:Vector3,target:Vector3)->Basis:
	return Basis(Quaternion(axis.normalized(),target.normalized()))

func retarget(path:String,row:Dictionary)->Animation:
	var bytes:=FileAccess.get_file_as_bytes(path)
	if bytes.size()<28 or bytes.decode_u32(0)!=0x46546C67 or bytes.decode_u32(4)!=2:return null
	var size:=bytes.decode_u32(12)
	var doc:Dictionary=JSON.parse_string(bytes.slice(20,20+size).get_string_from_utf8())
	if doc.animations.size()!=1 or doc.animations[0].channels.size()!=18:return null
	for i in 17:
		if doc.nodes[i].name!=JOINTS[i] or not (TURN*vec(doc.nodes[i].translation)).is_equal_approx(offsets[i]):return null
	var streams:=PackedInt32Array()
	streams.resize(18)
	streams.fill(-1)
	var frames:=int(row.samples)
	var source:Dictionary=doc.animations[0]
	for channel:Dictionary in source.channels:
		var slot:=int(channel.target.node) if channel.target.path=="rotation" else 17
		if slot==17 and (channel.target.path!="translation" or channel.target.node!=0):return null
		var sample:Dictionary=source.samplers[int(channel.sampler)]
		var access:Dictionary=doc.accessors[int(sample.output)]
		var view:Dictionary=doc.bufferViews[int(access.bufferView)]
		var stride:=12 if slot==17 else 16
		if access.componentType!=5126 or access.count!=frames or int(view.get("byteStride",stride))!=stride:return null
		streams[slot]=28+size+int(view.get("byteOffset",0))+int(access.get("byteOffset",0))
		if streams[slot]+frames*stride>bytes.size():return null
	if -1 in streams:return null
	var clip:=Animation.new()
	clip.length=row.duration
	clip.resource_name=row.name
	clip.set_meta("duration",float(row.duration))
	clip.loop_mode=Animation.LOOP_LINEAR if row.loop else Animation.LOOP_NONE
	for i in TRACKS.size()+6:
		var track:=clip.add_track(Animation.TYPE_ROTATION_3D if i<TRACKS.size() else Animation.TYPE_POSITION_3D)
		clip.track_set_path(track,NodePath(TRACKS[i%TRACKS.size()]))
	for frame in frames:
		var t:=clip.length*float(frame)/(frames-1.)
		var h:=streams[17]+12*frame
		positions[0]=TURN*Vector3(bytes.decode_float(h),bytes.decode_float(h+4),bytes.decode_float(h+8))
		for k in 17:
			var p:=streams[k]+16*frame
			# Changement de base du quaternion local sans inverser le sens du pas.
			local[k]=Basis(Quaternion(-bytes.decode_float(p),bytes.decode_float(p+4),
					-bytes.decode_float(p+8),bytes.decode_float(p+12)).normalized())
			if k==0:moves[k]=local[k]
			else:
				moves[k]=moves[parent[k]]*local[k]
				positions[k]=positions[parent[k]]+moves[parent[k]]*offsets[k]
		var pose:=transfer()
		for i in TRACKS.size():
			clip.rotation_track_insert_key(i,t,pose[i].basis.orthonormalized().get_rotation_quaternion())
			if i<6:clip.position_track_insert_key(TRACKS.size()+i,t,pose[i].origin)
	return clip

func transfer()->Array[Transform3D]:
	var bones:Array[Transform3D]=[]
	bones.resize(TRACKS.size())
	var hips:=positions[0]*SCALE
	var feet:Array[Vector3]=[]
	var low:=INF
	# Conserver l'abscisse et la profondeur des appuis. Les mollets et les
	# hanches de Raiden n'ont pas le même écartement que ceux de la référence.
	for i in 2:
		var foot:=16 if i==0 else 10
		var ankle:=positions[foot]*SCALE
		var sole:=ankle.y-.126*moves[foot].y.y+minf(-.179*moves[foot].z.y,.085*moves[foot].z.y)
		low=minf(low,sole)
		feet.append(ankle)
	# Le Running Man et la boucle contiennent des sauts volontaires.
	var lift:=maxf(0.,.002-low)-maxf(0.,low-.002)*(1.-smoothstep(.008,.04,low))
	hips.y+=lift
	for i in 2:
		feet[i].y+=lift
		var side:=i*2.-1.
		var socket:=hips+moves[0].x*(side*.102)
		var leg:=feet[i]-socket
		var available:=sqrt(maxf(.01,.7859*.7859-leg.x*leg.x-leg.z*leg.z))
		hips.y-=maxf(0.,-leg.y-available)
	var up:=(positions[3]-positions[0]).normalized()
	var back:=moves[2].x.cross(up).normalized()
	var chest:=Basis(up.cross(back),up,back)
	bones[0]=Transform3D(chest,hips+up*.274)
	bones[1]=Transform3D(moves[4],hips+up*.563+moves[3].y*.07+moves[4].y*.09-moves[4].z*.012)
	for i in 2:
		var side:=i*2.-1.
		var arm:=11 if i==0 else 5
		var leg:=14 if i==0 else 8
		var shoulder:=hips+.464*up+moves[2].x*(side*.204)
		var upper:=moves[arm]*rest_arm[i]
		var lower:=moves[arm+1]*rest_forearm[i]
		bones[2+i]=Transform3D(upper,shoulder)
		bones[6+i]=Transform3D(upper.transposed()*lower,Vector3.ZERO)
		bones[12+i]=Transform3D(rest_forearm[i].transposed()*local[arm+2]*rest_forearm[i],Vector3.ZERO)
		var socket:=hips+moves[0].x*(side*.102)
		var line:=feet[i]-socket
		var axis:=line.normalized()
		var pole:=(moves[leg]*offsets[leg+1]).slide(axis)
		if pole.length_squared()<.000001:pole=-moves[leg].z.slide(axis)
		var knee:=line*.5+pole.normalized()*sqrt(maxf(0.,.3931*.3931-line.length_squared()*.25))
		var thigh:=align(moves[leg]*Vector3(.009*side,-.393,0.),knee)*moves[leg]
		var calf:=align(moves[leg+1]*Vector3(0.,-.393,.012),line-knee)*moves[leg+1]
		bones[4+i]=Transform3D(thigh,socket)
		bones[8+i]=Transform3D(thigh.transposed()*calf,Vector3.ZERO)
		bones[10+i]=Transform3D(calf.transposed()*moves[leg+2],Vector3.ZERO)
	return bones
