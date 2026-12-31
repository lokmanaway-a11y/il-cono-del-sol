extends SceneTree
# Vérifier la distance aux hanches après application du squelette final.
const Actor=preload("res://art/actor.gd")
const CLIPS=["Jump_Start","Jump_Loop","Jump_Land","DoubleJump",
	"NinjaJump_Start","NinjaJump_Idle_Loop","NinjaJump_Land","NinjaJump_Double",
	"WallRun_Jump_L","WallRun_Jump_R"]
var failures:=0
var count:=0

func _initialize():run.call_deferred()

func measure(a,clip:String,phase:float)->float:
	var minimum:=INF
	var pelvis:Vector3=a.rig._bone[0].origin
	for leg in [48,52]:
		var ankle:Transform3D=a.rig._bone[leg+2]
		var hip:Vector3=a.rig._bone[leg].origin
		var knee:Vector3=a.rig._bone[leg+1].origin
		var heel:=ankle*Vector3(0,-.045,-.081)
		var toe:=ankle*Vector3(0,-.05,.17)
		var sole:=Geometry3D.get_closest_point_to_segment(pelvis,heel,toe)
		var gap:=sole.distance_to(pelvis)
		minimum=minf(gap,minimum)
		count+=1
		# La pose finale ajuste la semelle au sol. Mesurer la longueur du
		# segment en amont de cet appui et l'écart au bassin après celui-ci.
		var pivot:Vector3=a.rig._parts[10 if leg==52 else 11].origin
		if gap<.23 or ankle.origin.distance_to(hip)<.245 or absf(knee.distance_to(pivot)-Vector3(0,-.393,.012).length())>.0001:
			if failures<8:printerr(a.rig.NAMES[a.skin]," ",clip," ",phase," jambe ",leg," écart ",gap)
			failures+=1
	return minimum

func run():
	for skin in 4:
		var a=Actor.new()
		root.add_child(a)
		a.build(skin)
		var gap:=INF
		for clip in CLIPS:
			for n in 121:
				a.preview(clip,n/120.)
				gap=minf(gap,measure(a,clip,n/120.))
		# Contrôler aussi les fondus de départ, d'appui dans l'air et de réception.
		for clip in ["NinjaJump_Start","NinjaJump_Idle_Loop","NinjaJump_Double","NinjaJump_Idle_Loop","NinjaJump_Land"]:
			for n in 24:
				a.motion.sample(a.pieces,clip,n/23.,1./60.,.09)
				a.rig.follow(a.pieces)
				gap=minf(gap,measure(a,clip,n/23.))
		print(a.rig.NAMES[skin]," · distance minimale entre semelle et centre du bassin %.1f cm"%(gap*100.))
		a.free()
	print(count," positions de pieds, ",failures," échec(s)")
	quit(int(failures>0))
