extends SceneTree
const Actor=preload("res://art/actor.gd")
const FX=preload("res://art/fx.gd")
var failures=0
func _initialize():run.call_deferred()
func check(ok,label):
	if not ok:
		failures+=1
		printerr(label)
func run():
	for name_id in FX.LAYERS+FX.STEPS+["cloth_1","cloth_3","cloth_belt","drop_leather","select_003","confirmation_002","switch_005","back_002","kasumi"]:
		var clip=load("res://art/audio/"+name_id+".ogg")
		check(clip!=null and clip.get_length()>0.,name_id)
	for skin in 4:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(skin)
		var s={"vel":Vector3.ZERO,"grounded":true,"stun":0.,"crouch":false,"pitch":0.,"charge":0.,"anchor":0.,"shield":0.,"reflect":0.,"silence":0.}
		for cycle in 2:
			actor.incant()
			for i in 36:
				actor.pose(s,1./60.)
				if i==16:
					var v=actor.scarf.material_override.get_shader_parameter("pull")
					check(v.x>.12 if cycle==0 else v.y<-.12,"traction")
					var hand=actor.limbs[3].transform*actor.elbows[1].transform*Vector3(0,-.293,-.02)
					var goal=actor.limbs[1].transform*(Vector3(.046,-.067,-.178)+v)
					check(hand.distance_to(goal)<.04,"contact")
			check(actor.scarf.material_override.get_shader_parameter("pull").is_zero_approx(),"retour")
		s.charge=1.
		s.vel=Vector3.FORWARD*9.
		for i in 40:
			actor.pose(s,1./60.)
			var belt=actor.body.position-actor.body.basis.y*.225
			check(belt.distance_to((actor.limbs[4].position+actor.limbs[5].position)*.5)<.2,"ceinture")
		actor.queue_free()
	await process_frame
	print("Gestes, ancrage du buste et sons, erreurs ",failures)
	quit(int(failures>0))
