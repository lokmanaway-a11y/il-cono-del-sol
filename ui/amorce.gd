extends Control
const Meter=preload("res://ui/chargement.gd")
const ENTRY="res://main.tscn"
const Session=preload("res://net/session.gd")
var early:Session
var progress=[]
var problem=false

func _ready():
	if DisplayServer.get_name()=="headless":
		set_process(false)
		get_tree().change_scene_to_file.call_deferred(ENTRY)
		return
	problem=ResourceLoader.load_threaded_request(ENTRY,"PackedScene",true)!=OK

	if not problem and not OS.has_feature("editor") and OS.get_name() in ["Windows","Linux"]:
		early=Session.new()
		early.prepare_cloud()

func _exit_tree():
	if early:
		early.stop_preparation()
		early.free()

func _process(_dt):
	if early:early.tunnel.pump_launch()
	if not problem:
		match ResourceLoader.load_threaded_get_status(ENTRY,progress):
			ResourceLoader.THREAD_LOAD_LOADED:
				var scene=ResourceLoader.load_threaded_get(ENTRY)
				set_process(false)
				var game=scene.instantiate()
				if early:
					game.net.free()
					game.net=early
					early=null
				game.opening=true
				get_tree().change_scene_to_node(game)
				return
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:pass
			_:problem=true
	queue_redraw()
	if problem:
		if early:early.stop_preparation()
		set_process(false)

func _draw():
	Meter.opening(self,"JEU INCOMPLET   /   VÉRIFIE LE ZIP" if problem else "OUVERTURE DU JEU",.55*progress[0] if progress else 0.)
