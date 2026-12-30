extends RefCounted
# Les tâches chargent des ressources, jamais de nœuds de l'arbre actif.
# Les références restent vivantes pour les réapparitions et les revanches.
var pending: Array[String]=[]
var retained:Array[Resource]=[]
var total=0
var next_arena
var step:=0
const STAGES:=9
const Arena=preload("res://world/arena.gd")

# La demande asynchrone de main.tscn dans amorce.gd englobe les maillages.
# Ils sont donc déjà en cache avant de créer les nœuds sur le fil principal.
const GEOMETRY=[
	preload("res://world/kasumi_static.scn"),preload("res://world/mobiles.res"),
	preload("res://art/accessoires.res"),preload("res://art/raiden/Rei.glb"),
	preload("res://art/raiden/Mika.glb"),preload("res://art/raiden/Sora.glb"),
	preload("res://art/raiden/Kai.glb")]

func start():
	var paths=[]
	var cues=Arena.FX.LAYERS+Arena.FX.STEPS+[
		"rika_eveil","rika_griffe","rika_impact","poing_charge","sort_impact",
		"parkour_propulsion","cloth_1","cloth_3","cloth_belt","drop_leather",
		"direct_1","direct_2","direct_3","ancrage","apparition","renversement","confirmation_002"]
	for clip in cues:
		paths.append("res://art/audio/"+clip+".ogg")
	if DisplayServer.get_name()!="headless" and ClassDB.class_exists(&"EffekseerEmitter3D"):
		paths.append_array([Arena.FX.Efx.SHOCKWAVE,Arena.FX.Efx.DEMOLITION])
	for path in paths:
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path)==OK:
			pending.append(path)
	total=pending.size()

func advance():
	for i in range(pending.size()-1,-1,-1):
		var path=pending[i]
		var status=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			retained.append(ResourceLoader.load_threaded_get(path))
		else:push_warning("Préchargement impossible pour "+path)
		pending.remove_at(i)

func warm(controller):
	if step>=STAGES:return
	match step:
		0:
			next_arena=Arena.new()
			next_arena.process_mode=Node.PROCESS_MODE_DISABLED
			controller.add_child(next_arena)
			next_arena.prepare(controller,true)
		1,2,3,4,5:next_arena.reserve_actor(step-1)
		6:next_arena.warm_draw()
		7:next_arena.warm_light()
		8:next_arena.finish_draw()
	step+=1

func take(controller):
	var prepared=next_arena
	next_arena=null
	step=0
	if not prepared:
		prepared=Arena.new()
		controller.add_child(prepared)
		prepared.prepare(controller,false)
	prepared.activate()
	return prepared

func fraction()->float:
	return float(total-pending.size()+step)/float(total+STAGES)

func close():
	for path in pending:ResourceLoader.load_threaded_get(path)
	pending.clear()
