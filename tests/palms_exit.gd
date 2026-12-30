extends SceneTree

const Guardian=preload("res://art/palms.gd")
const Effects=preload("res://art/fx.gd")
const DELAY=.32
var failures:=0
var checks:=0

func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if failures<8:printerr("ÉCHEC ",what)
		failures+=1

func run():
	var arena=Node3D.new()
	root.add_child(arena)
	var fx=Effects.new()
	arena.add_child(fx)
	var capture=OS.get_environment("ICS_CAPTURES")
	var cam=Camera3D.new()
	arena.add_child(cam)
	cam.position=Vector3(15,6,-14)
	cam.look_at(Vector3(0,4,.5))
	cam.fov=43.
	await physics_frame
	var eye=Vector3(0,1.52,0)
	for target in [Vector3(0,1,-7),Vector3(-8,9,13),Vector3(0,-6,0)]:
		var summon=Guardian.new()
		fx.add_child(summon)
		summon.set_process(false)
		summon.summon(eye,target,DELAY)
		var prev=1.
		# Contrôler chaque pas de 10 ms, entrée, claquement, recul et fin de vie.
		for frame in range(111):
			var t=frame*.01
			summon._process(t-summon.elapsed)
			check(summon.struck==(frame>=32),"moment du claquement")
			var alpha=summon.gold_material.get_shader_parameter("coverage")
			check(is_equal_approx(alpha,1.-smoothstep(DELAY+.26,DELAY+.78,t)) and alpha<=prev+.00001,"fondu continu")
			prev=alpha
			for i in 2:
				var side=2*i-1
				var arm=summon.arms[i]
				var lower=summon.forearms[i]
				var palm=summon.palms[i]
				var shoulder=summon.statue.to_global(Vector3(side*1.84,4.39,0.))
				check(arm.global_position.distance_to(shoulder)<.0001,"épaule")
				check(arm.to_global(Vector3.UP).distance_to(lower.global_position)<.0001,"coude")
				check(lower.to_global(Vector3.UP).distance_to(palm.to_global(Vector3.DOWN*.93))<.0001,"poignet")
				for limb in [arm,lower,palm]:
					check(limb.material_override==summon.statue.material_override,"même matière")
					check(is_equal_approx(limb.global_basis.x.length(),summon.statue.global_basis.x.length()),"largeur proportionnelle")
				if frame==32:
					var contact=summon.to_global(summon.target+Vector3(.317*side,.14,.43))
					check(palm.global_position.distance_to(contact)<.0001,"position au contact")
					check(palm.global_basis.get_scale().is_equal_approx(Vector3.ONE),"taille au contact")
					check(palm.basis.y.is_equal_approx(Vector3.FORWARD),"doigts au contact")
			if target.z==-7. and frame in [58,84,98] and capture!="":
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(capture.path_join("palms-%03d.png"%frame))
		check(summon.is_queued_for_deletion(),"retrait de la statue entière")
		await process_frame
		check(not is_instance_valid(summon),"fin du rendu")
	# Sous --fixed-fps, la simulation avance plus vite que le mélangeur audio.
	# Détacher les lecteurs du gong puis laisser le serveur vider sa file.
	arena.queue_free()
	for tick in 9:
		await process_frame
		OS.delay_msec(15)
	print("Paume · 3 trajectoires, ",checks," vérifications, ",failures," échec(s)")
	quit(int(failures>0))
