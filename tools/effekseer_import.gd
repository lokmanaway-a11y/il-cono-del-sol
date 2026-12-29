extends SceneTree

const EFFECTS := ["debris", "shockwave"]


func _initialize() -> void:
	if not ClassDB.class_exists(&"EffekseerEffect"):
		push_error("L’extension Effekseer doit être chargée pour importer les effets.")
		quit(1)
		return

	for effect_name in EFFECTS:
		var path: String = "res://art/effekseer/" + effect_name
		var effect := ClassDB.instantiate(&"EffekseerEffect") as Resource
		effect.call(&"import", path + ".efkefc", true)
		var data: PackedByteArray = effect.get(&"data_bytes")
		var textures: Dictionary = effect.get(&"subresources")
		if data.is_empty() or textures.is_empty() or null in textures.values():
			push_error("Ressources Effekseer incomplètes pour " + effect_name)
			quit(1)
			return
		var error := ResourceSaver.save(effect, path + ".res", ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("Échec de l’enregistrement de " + effect_name)
			quit(1)
			return
		print("Effekseer ", effect_name, " exporté")
	quit()
