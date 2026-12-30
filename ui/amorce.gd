extends Control
const Meter=preload("res://ui/chargement.gd")
const DISPLAY=preload("res://art/OpenSans-ExtraBoldItalic.ttf")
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
				get_tree().change_scene_to_packed(scene)
				return
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:pass
			_:problem=true
	queue_redraw()
	if problem:set_process(false)

func _draw():
	draw_rect(Rect2(0,0,1440,810),Color("0c0f1c"))
	Meter.band(self,Vector2(0,386),1440,3,Meter.RED)
	draw_string(DISPLAY,Vector2(406,371),"IL CONO DEL SOL",HORIZONTAL_ALIGNMENT_CENTER,628,70,Meter.LIGHT)
	Meter.draw(self,"JEU INCOMPLET   /   VÉRIFIE LE ZIP" if problem else "OUVERTURE DU JEU",Vector2(444,473),552,progress[0] if progress else 0.)
