extends SceneTree

const Actor = preload("res://art/actor.gd")
const STEP = 1. / 120.
var failures := 0

func _initialize() -> void:
	verify.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("ÉCHEC ",label)

func tick(actor, state: Dictionary, hand: MeshInstance3D, frames: int) -> void:
	for frame in frames:
		actor.pose(state,STEP)
		hand.position = Vector3(-.375,-.316,-.511)
		hand.rotation = Vector3(.24,-.24,.28)
		actor.tusk_hands(hand,0,true)

func verify_skin(skin: int, camera: Camera3D) -> void:
	var actor := Actor.new()
	root.add_child(actor)
	actor.build(skin)
	var hand: MeshInstance3D = Actor.hand(camera,-1,skin)
	var other: MeshInstance3D = Actor.hand(camera,1,skin)
	var idle_mesh := hand.mesh
	var idle_layers := hand.layers
	var state := {"vel":Vector3.ZERO,"stun":0.,"crouch":false,"pitch":.2,"charge":0.,"anchor":0.,"shield":0.,"reflect":0.,"silence":0.,"tusk":5,"tusk_time":8.}
	tick(actor,state,hand,30)
	var pose = actor.tusk_pose
	var model = hand.get_node("MainTusk")
	check(actor.tusk_active() and model.visible and hand.layers == 0,"Main gauche ouverte en vue subjective, peau %d" % skin)
	check(not actor.tusk_hands(other,1,true) and other.layers == idle_layers,"La main droite garde la pose ordinaire")
	var orbit = pose._world_orbit if actor.rig else pose._world_hand.nails
	check(orbit.visible and orbit._rings.size() == 5,"Spirales sur la main du personnage")
	var wrist: Transform3D = actor.limbs[2].transform * actor.elbows[0].transform
	var reach: Vector3 = (wrist * pose.WRIST) - actor.limbs[2].position
	check(reach.z < -.40 and reach.dot(Vector3.FORWARD.rotated(Vector3.RIGHT,state.pitch)) > .44,"Bras tendu dans l’axe de la visée")
	var first_angle: Basis = model.nails._rings[0].basis
	var next_angle: Basis = model.nails._rings[1].basis
	tick(actor,state,hand,1)
	var first_delta: float = first_angle.get_rotation_quaternion().angle_to(model.nails._rings[0].quaternion)
	var next_delta: float = next_angle.get_rotation_quaternion().angle_to(model.nails._rings[1].quaternion)
	check(absf(first_delta-next_delta) > .01 and first_delta > .08,"Vitesse propre à chaque spirale")
	check(model.nails._nails[0].mesh.get_aabb().size.y > .041,"Ongles allongés")
	check(actor.tusk_muzzle(5).is_finite() and actor.tusk_muzzle(5).distance_to(actor.tusk_muzzle(4))>.02,"Origine propre à l’ongle tiré")
	check(actor.tusk_fps_muzzle(hand,5).is_finite() and actor.tusk_fps_muzzle(hand,0)==Vector3.INF,"Origine en vue subjective avant la mise à jour des munitions")
	var fingers_before: Vector3 = model.joints[0][1].rotation
	for round_count in [4,3,2,1,0]:
		state.tusk = round_count
		state.tusk_time = float(round_count)
		var hand_before := hand.position
		tick(actor,state,hand,5)
		check(pose.recoil() > .85 and hand.position.z > hand_before.z+.070,"Recul du poignet au tir")
		tick(actor,state,hand,11)
		var visible := 0
		for finger in 5:
			visible += int(model.nails._rings[finger].visible)
			check(model.nails._rings[finger].visible == orbit._rings[finger].visible,"Même compteur dans les deux vues")
		check(visible == round_count,"Spirales restantes après le tir")
		check(model.joints[0][1].rotation.x > fingers_before.x+.75,"Le doigt tiré se replie")
		tick(actor,state,hand,25)
	check(not actor.tusk_active() and hand.mesh == idle_mesh and hand.layers == idle_layers and not model.visible,"Retour au poing courant après la dernière munition")
	check(actor.tusk_muzzle(5)==Vector3.INF and actor.tusk_fps_muzzle(hand,5)==Vector3.INF,"Retour au tir depuis l’origine standard quand la pose est absente")
	if not actor.rig:
		check(actor.elbows[0].layers == idle_layers,"Rétablissement du maillage du mannequin")
	state.tusk = 5
	state.tusk_time = 8.
	tick(actor,state,hand,24)
	check(model.nails._rings[0].visible and model.nails._rings[4].visible,"Nouvelle activation ouvre tous les doigts")
	check(not actor.tusk_hands(hand,0,false) and hand.layers == idle_layers,"Bascule caméra sans cacher le poing d’origine")
	state.pin = 1.
	tick(actor,state,hand,1)
	check(not actor.tusk_active() and not model.visible,"Immobilisation interrompt la pose")
	actor.queue_free()
	hand.queue_free()
	other.queue_free()

func verify() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	for skin in Actor.SKIN.size():
		verify_skin(skin,camera)
	print("Tusk, pose et doigts : ",failures," échec(s)")
	quit(failures)
