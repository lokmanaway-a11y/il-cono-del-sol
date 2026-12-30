extends SceneTree

# Exécuter `godot --headless --script tests/celestial_pose.gd` à la racine du jeu.
const Actor=preload("res://art/actor.gd")
const Pose=preload("res://art/celestial_pose.gd")
const IDLE={"vel":Vector3.ZERO,"grounded":true,"crouch":false,"pitch":0.,
	"stun":0.,"charge":0.,"anchor":0.,"reflect":0.,"shield":0.,"silence":0.}
var failures:=0

func _initialize():
	run.call_deferred()

func check(valid:bool,message:String):
	if not valid:
		failures+=1
		printerr("ÉCHEC ",message)

func run():
	for skin in 4:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(skin)
		actor.start_ultimate(Pose.SPELL)
		actor.pose(IDLE,.028)
		var opening:float=actor.rig._bone[11].origin.x
		actor.pose(IDLE,.063)
		check(actor.rig._bone[11].origin.x>opening+.13,"attaque rapide")
		actor.pose(IDLE,.388)
		for i in 2:
			var side=2*i-1
			var shoulder:Transform3D=actor.rig._bone[28 if i==0 else 7]
			var wrist:Transform3D=actor.rig._bone[32 if i==0 else 11]
			var reach=wrist.origin-shoulder.origin
			check(side*reach.x>.34 and absf(reach.y)<.065 and reach.z<-.12,"bras écartés à hauteur d’épaule")
			check(side*wrist.basis.z.x>.74 and wrist.basis.z.z<-.5,"paume repoussant vers l’extérieur")
			check(wrist.basis.y.y>.98,"doigts dressés")
			var hand=Actor.hand(actor,side,skin)
			var idle_mesh=hand.mesh
			actor.ultimate_hands(hand,i)
			check(hand.mesh!=idle_mesh and hand.basis.y.normalized().y>.98,"main ouverte en première personne")
			actor.ultimate_time=-1.
			actor.ultimate_hands(hand,i)
			check(hand.mesh==idle_mesh,"restauration du poing en première personne")
			actor.ultimate_time=.479
			hand.free()
		var extended:float=actor.rig._bone[11].origin.x
		actor.pose(IDLE,.125)
		var release:float=actor.rig._bone[11].origin.x
		check(release<extended-.05 and release>opening,"retour progressif des bras")
		actor.pose(IDLE,.14)
		check(actor.ultimate_time<0. and actor.rig._bone[11].origin.x<release-.08,"retour au mouvement de base")
		actor.start_ultimate(Pose.SPELL)
		actor.pose(IDLE.merged({"pin":.5}),.12)
		check(actor.ultimate_time<0.,"la projection interrompt le geste")
		actor.free()
	print("POSE RÉPULSION CÉLESTE ","OK" if failures==0 else "ÉCHEC")
	quit(int(failures>0))
