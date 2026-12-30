extends "res://sim/test_sim.gd"

func _run() -> void:
	arena=Node3D.new()
	root.add_child(arena)
	_box(Vector3(0,-.5,0),Vector3(72,1,72))
	sim=Sim.new()
	arena.add_child(sim)
	sim.fx.connect(func(event:Dictionary)->void:events.append(event))
	await _setup([0,1,2,4,13],Vector3(5.,.03,-9.),[Vector3(-5.,.4,-9.)])
	var caster=sim.players[1]
	var victim=sim.players[2]
	var cube=sim.props[0]
	caster.ult=100.
	await _cast(13,Vector3(0.,-.001,-9.))
	var center:Vector3=events.filter(func(e):return e.kind=="cast" and e.spell==13)[0].b
	print("Centre ",center)
	_expect(center.y>1.49 and center.y<1.6,"Noyau entier au-dessus du bitume")
	for i in 95:
		if i%6==0 or i in [71,72,73,74]:
			print("%4.2f s · joueur %.2f m · caisse %.2f m · vie %.0f"%[i/60.,victim.center().distance_to(center),cube.position.distance_to(center),victim.hp])
		if i==48:
			_expect(victim.center().distance_to(center)<1.5,"Joueur aspiré depuis 5 m")
			_expect(cube.position.distance_to(center)<1.5,"Caisse aspirée depuis 5 m")
		if i<71:
			# Les collisions de la caisse peuvent déjà faire mal pendant l’aspiration.
			if events.any(func(e):return e.kind=="hit" and e.spell==13 and e.msg=="Sphère de l’espace infini"):
				failures.append("Expulsion anticipée")
				break
		if i==71:_expect(victim.center().distance_to(center)<3.,"Attraction maintenue jusqu’à l’expulsion")
		await _frames(1)
	_expect(victim.center().distance_to(center)>4.,"Joueur expulsé")
	_expect(events.any(func(e):return e.kind=="hit" and e.spell==13 and e.msg=="Sphère de l’espace infini" and is_equal_approx(e.value,36.)),"36 dégâts directs")
	await _setup([0,1,2,4,13],Vector3(3.,.03,-9.),[{"kind":Sim.Prop.Kind.CAR,"at":Vector3(-5.,.7,-9.)}])
	sim.players[1].ult=100.
	sim.players[2].anchor=2.
	await _cast(13,Vector3(0.,-.001,-9.))
	await _frames(38)
	print("Voiture après 0,63 s · x = %.2f m · joueur ancré x = %.2f m"%[sim.props[0].position.x,sim.players[2].position.x])
	_expect(sim.props[0].position.x>-3.,"Voiture aspirée")
	_expect(absf(sim.players[2].position.x-3.)<.1,"Ancrage protège du déplacement")
	await _setup([0,1,2,4,13],Vector3(6.7,.03,-9.),[Vector3(-4.,.4,-9.)])
	_box(Vector3(-2,1,-9.),Vector3(.4,2.,4.))
	sim.players[1].ult=100.
	await _cast(13,Vector3(0.,-.001,-9.))
	await _frames(85)
	_expect(absf(sim.players[2].position.x-6.7)<.1 and sim.players[2].hp==100.,"Joueur hors rayon épargné")
	_expect(absf(sim.props[0].position.x+4.)<.1,"La Sphère ne traverse pas un mur")
	for failure in failures:printerr(failure)
	print(checks," vérifications · ",failures.size()," échecs")
	quit(failures.size())
