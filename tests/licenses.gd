extends SceneTree
func _initialize():
	var output=FileAccess.open("res://art/Godot.txt",FileAccess.WRITE)
	output.store_line(Engine.get_license_text())
	for info in Engine.get_copyright_info():
		output.store_line(info.name)
		for p in info.parts:
			output.store_line(p.license)
			for copyright in p.copyright:output.store_line(copyright)
			output.store_line("")
	var licenses=Engine.get_license_info()
	for key in licenses:output.store_line(key+"\n"+licenses[key]+"\n")
	output.close()
	quit()
