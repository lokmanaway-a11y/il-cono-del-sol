extends SceneTree
# Toutes les animations sont de vraies pistes Godot, partagées entre avatars.
const Motion := preload("res://art/motion.gd")
const Actor := preload("res://art/actor.gd")
var failures := 0
var actor
var clips := {}
var state := {"vel": Vector3.ZERO, "grounded":true, "sliding":false, "dashing":false, "crouch":false,
	"stun":0., "charge":0., "pitch":0., "anchor":0., "shield":0., "reflect":0., "silence":0., "mantle":0., "pin":0.}

func _initialize():
	go.call_deferred()

func check(ok,what):
	if not ok:
		failures+=1
		printerr("ÉCHEC ",what)

func tick(frames: int):
	for f in frames:
		actor.pose(state,.01666667)
		clips[actor.motion.current]=true

func go():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.open_gallery()
	var all := {}
	var frames := 0
	for group in Motion.GROUPS.size():
		game.ui.choose_group(group)
		for i in Motion.GROUPS[group][1].size():
			game.ui.choose_move(i)
			var id=Motion.GROUPS[group][1][i]
			var clip=Motion.LIB.get_animation(id)
			check(clip.get_track_count()==18 and clip.length>0.,id)
			all[id]=true
			var moved=false
			var first
			for n in clip.track_get_key_count(0):
				game.ui.playhead=clip.track_get_key_time(0,n)
				game.ui.show_movement(0.)
				var player=game.ui.doll
				check(player.motion.current==id,"galerie "+id)
				if n==0:first=player.body.transform
				elif not first.is_equal_approx(player.body.transform):moved=true
				for key in 12:
					var bone=player.pieces[key]
					check(bone.transform.is_finite() and absf(bone.basis.determinant()-1.)<.001,"rotation "+id)
				frames+=1
			check(moved,"mouvement "+id)
	check(all.size()==41,"41 clips accessibles")
	game.back()
	check(game.screen=="title","retour galerie")
	actor=Actor.new()
	root.add_child(actor)
	actor.build(1)
	for speed in [0.,2.,6.,9.7]:
		state.vel=Vector3.FORWARD*speed
		tick(40)
	for speed in [6.,9.7]:
		state.vel=Vector3.FORWARD*speed+Vector3.UP*7.
		state.grounded=false
		tick(40)
		state.vel.y=0.
		state.grounded=true
		tick(34)
	state.sliding=true
	state.crouch=true
	tick(41)
	state.sliding=false
	state.vel=Vector3.ZERO
	tick(25)
	state.vel.z=-2.
	tick(15)
	state.crouch=false
	for i in 20:
		state.mantle=(i+1.)/21.
		tick(1)
	state.mantle=0.
	state.dashing=true
	tick(5)
	state.dashing=false
	tick(35)
	state.vel.y=2.
	state.grounded=false
	state.dashing=true
	tick(5)
	state.dashing=false
	tick(35)
	state.pin=.5
	state.grounded=true
	state.vel=Vector3.ZERO
	tick(30)
	state.pin=0.
	tick(34)
	check(clips.size()==20,"sélection des 20 mouvements jouables")
	for side in [-1,1]:
		state.grounded=false
		state.wall_mode=1
		state.wall_normal=Vector3.RIGHT*side
		state.vel=Vector3.FORWARD*8.
		tick(15)
		check(actor.motion.current==("WallRun_L_Loop" if side==1 else "WallRun_R_Loop"),"côté de course")
		state.wall_mode=0
		state.vel+=state.wall_normal*8.+Vector3.UP*9.
		tick(4)
		check(actor.motion.current==("WallRun_Jump_L" if side==1 else "WallRun_Jump_R"),"rebond")
		tick(30)
		state.air_jump=true
		state.vel=Vector3.UP*7.+Vector3.FORWARD*(9. if side==1 else 4.)
		tick(3)
		check(actor.motion.current==("NinjaJump_Double" if side==1 else "DoubleJump"),"appui aérien")
		state.grounded=true
		state.air_jump=false
		state.vel=Vector3.ZERO
		tick(20)
	for action in ["vault","high_ledge"]:
		state[action]=true
		state.mantle=.38
		tick(4)
		check(actor.motion.current==("SafetyVault" if action=="vault" else "ClimbUp_2m"),"franchissement")
		state.mantle=0.
		state[action]=false
		tick(20)
	var last=actor.history[actor.history.size()-10]
	state.rewind=.75-(actor.animation_clock-last[0])/4.
	tick(1)
	check(actor.spirit!=null and actor.body.transform.is_equal_approx(last[1]),"Retour retrouve la pose")
	state.rewind=0.
	tick(1)
	check(actor.spirit==null and actor.history.size()==1,"fin de Retour")
	print(all.size()," mouvements, ",frames," poses, ",clips.size()," états de jeu ",clips.keys()," / ",failures," échec(s)")
	await create_timer(.4).timeout
	quit(1 if failures>0 else 0)
