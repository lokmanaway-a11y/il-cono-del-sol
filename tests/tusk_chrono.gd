extends SceneTree
# Un seul tir par processus, sans autre sort actif. Le préchauffage fait
# partie du chargement et n’émet aucun bruit de tir.
const FX=preload("res://art/fx.gd")
func _initialize():run.call_deferred()

func run():
	var fx=FX.new()
	root.add_child(fx)
	fx.ring(Vector3.ZERO,.21,Color("69dfff"),Vector3.BACK,.2)
	var demo=Node3D.new()
	root.add_child(demo)
	if fx.has_method("tusk_projectile"):
		fx.call("tusk_projectile",demo)
	demo.free()
	await process_frame
	var event={"kind":"cast","id":1,"target":-2,"spell":21,"a":Vector3.ZERO,"b":Vector3(1.,.4,-8.),"msg":"1|","value":38.}
	var t=Time.get_ticks_usec()
	fx.tusk_event(event,Vector3.ZERO)
	var arm=Time.get_ticks_usec()-t
	await process_frame
	event.kind="shot"
	t=Time.get_ticks_usec()
	fx.tusk_event(event,Vector3.ZERO)
	var shot=Time.get_ticks_usec()-t
	var first=fx.shots.values()[0]
	var dir=event.a.direction_to(event.b)
	var good=first.mesh!=null and fx.voices.size()==2
	if fx.has_method("tusk_projectile"):
		good=good and (-first.basis.z).is_equal_approx(dir)
		for p in fx.voices:
			good=good and p.stream is AudioStreamWAV
		event.msg="2|"
		event.b=Vector3.UP
		fx.tusk_event(event,Vector3.ZERO)
		var other=fx.shots.values()[1]
		good=good and other.mesh==first.mesh and (-other.basis.z).is_equal_approx(Vector3.UP)
	print("TUSK_US\t",arm,"\t",shot,"\t",good)
	for p in fx.voices.keys():
		fx._release_sound(p)
	await process_frame
	fx.free()
	await create_timer(.08).timeout
	quit(0 if good else 1)
