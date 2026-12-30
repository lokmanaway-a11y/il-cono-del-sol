extends Control
const Meter=preload("res://ui/chargement.gd")
const ENTRY="res://main.tscn"
var progress=[]
var problem=false

func _ready():
	if DisplayServer.get_name()=="headless":
		set_process(false)
		get_tree().change_scene_to_file.call_deferred(ENTRY)
		return
	problem=ResourceLoader.load_threaded_request(ENTRY,"PackedScene",true)!=OK

func _process(_dt):
	if not problem:
		match ResourceLoader.load_threaded_get_status(ENTRY,progress):
			ResourceLoader.THREAD_LOAD_LOADED:
				var scene=ResourceLoader.load_threaded_get(ENTRY)
				set_process(false)
				var game=scene.instantiate()
				game.opening=true
				get_tree().change_scene_to_node(game)
				return
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:pass
			_:problem=true
	queue_redraw()
	if problem:set_process(false)

func _draw():
	Meter.opening(self,"JEU INCOMPLET   /   VÉRIFIE LE ZIP" if problem else "OUVERTURE DU JEU",.55*progress[0] if progress else 0.)
