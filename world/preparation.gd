extends RefCounted
# Les tâches chargent des ressources, jamais de nœuds de l'arbre actif.
# Les références restent vivantes pour les réapparitions et les revanches.
var pending: Array[String]=[]
var retained:Array[Resource]=[]
var total=0

func start():
	var paths=["res://world/kasumi_static.scn","res://art/accessoires.res"]
	for skin in ["Rei","Mika","Sora","Kai"]:
		paths.append("res://art/raiden/"+skin+".glb")
	for clip in ["rika_bague","rika_eveil","rika_griffe","rika_impact","poing_charge","sort_impact","parkour_propulsion","footstep_0","footstep_1","footstep_3","footstep_5","footstep_8","cloth_1","cloth_3","chop","book_close","bong_001","knife_slice","zap_1","space_trash_1","low_down","direct_1","direct_2","direct_3","ancrage","apparition","renversement"]:
		paths.append("res://art/audio/"+clip+".ogg")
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

# Une invitation suivie d'un lancement immédiat peut précéder la fin du
# préchargement. Finir la scène statique avant toute instanciation synchrone.
func finish_map():
	var path=preload("res://world/kasumi.gd").DECOR
	if path in pending:
		var city=ResourceLoader.load_threaded_get(path)
		if city!=null:retained.append(city)
		pending.erase(path)

func fraction()->float:
	return 1.-float(pending.size())/maxi(1,total)

func close():
	for path in pending:ResourceLoader.load_threaded_get(path)
	pending.clear()
