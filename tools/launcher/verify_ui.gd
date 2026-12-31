extends SceneTree
# godot --headless --main-pack display.pck --script /chemin/verify_ui.gd
var failures:=0
func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		printerr("ÉCHEC ",msg)

func _initialize():
	var scene=load("res://ui.tscn")
	for result in ["ready","updated","error"]:
		var panel=scene.instantiate()
		panel.latest={"State":result,"Version":"0.3.27","Target":"0.3.27","Previous":"0.3.26","Done":101,"Total":101}
		var phases=["check"]
		for i in 100:
			panel.present(1./30.)
			var state=panel.data.State
			if state!=phases.back():phases.append(state)
			var active=panel.button(panel.PLAY.get_center())==0
			check(active==(state==result),"accès à Jouer ou Réessayer")
		check(phases==(["check","download","verify","updated"] if result=="updated" else ["check",result]),"étapes "+result)
		print("Réponse immédiate ",result,"  ",phases)
		panel.free()
	var panel=scene.instantiate()
	panel.latest={"State":"download","Version":"0.3.26","Target":"0.3.27","Previous":"","Done":250,"Total":1000}
	for i in 150:panel.present(1./30.)
	check(is_equal_approx(panel.fill,.25),"le transfert incomplet reste à 25 %")
	check(panel.button(panel.PLAY.get_center())==-1,"lancement bloqué pendant le transfert")
	panel.latest.State="verify"
	panel.latest.Done=1000
	for i in 100:panel.present(1./30.)
	check(panel.data.State=="verify" and panel.button(panel.PLAY.get_center())==-1,"pas de validation prématurée")
	panel.latest.State="error"
	panel.present(.03)
	check(panel.data.State=="error","échec visible immédiatement")
	panel.free()
	print("Erreurs ",failures)
	quit(int(failures!=0))
