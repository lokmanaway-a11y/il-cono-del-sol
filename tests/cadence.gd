extends SceneTree
# Trajectoire de référence à 60 pas/s. Le temps simulé de dessin est distinct
# du chronomètre qui mesure le coût CPU de Arena.render, hors GPU et réseau.
var game
const HZ := 144
const RATE := 60
const SPEED := 6.0
const FRAMES := HZ*3

func _initialize():
	run.call_deferred()

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.merge({"voice":0,"music":false,"third":true,"shadow":false,"shake":0.},true)
	game.ui.music.stop()
	game.begin(true)
	for tick in 8:await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	var arena=game.arena
	var state=game.sim.snapshot()
	var body=game.sim.players[1]
	body.collision_mask=preload("res://net/prediction.gd").COLLISIONS
	var player=state.players[1]
	game.solo=false
	game.net.hosting=false
	state.players={1:player}
	player.vel=Vector3.FORWARD*SPEED
	player.grounded=true
	player.pos=Vector3(0,.035,9)
	var start:Vector3=player.pos
	for i in range(2,9):
		var other=player.duplicate()
		other.pos=Vector3((i%3-1)*2.,.035,3.-i*1.6)
		other.vel=Vector3.LEFT*3.2
		game.net.roster[i]={"skin":i%4,"nick":"Test"+str(i),"ready":true}
		state.players[i]=other
	var samples=[]
	var stopped:=0
	var max_error:=0.
	var old:=start
	var previous_step:=-1
	var smoothing:bool=arena.has_method("prepare_camera_step")
	for frame in range(-48,FRAMES+1):
		var steps:=maxi(0,frame)*float(RATE)/HZ
		var step:=floori(steps)
		var time:=step/float(RATE)
		var now:=Time.get_ticks_usec()
		if previous_step!=step:
			player.pos=start+player.vel*time
			body.position=player.pos
			body.velocity=player.vel
			if smoothing:arena.prepare_camera_step(body,player,1./RATE)
			previous_step=step
		for i in range(2,9):
			state.players[i].pos.x=cos(frame*.012+i)*3.
		if smoothing:arena.render(state,1./HZ,steps-step)
		else:arena.render(state,1./HZ)
		var elapsed:=Time.get_ticks_usec()-now
		if frame>0:
			samples.append(elapsed)
			if old.distance_squared_to(arena.displayed)<.000001:stopped+=1
			var speed:float=old.distance_to(arena.displayed)*HZ
			max_error=maxf(max_error,absf(speed-SPEED))
		old=arena.displayed
	samples.sort()
	print("CADENCE ",JSON.stringify({"median_us":samples[FRAMES/2],"p95_us":samples[int(FRAMES*.95)],"figees":stopped,"erreur_vitesse_max":max_error,"images":FRAMES}))
	var bad:=smoothing and (stopped>0 or max_error>.01)
	if smoothing:
		# Contrôler aussi les interruptions de la prévision par collision ou verrou.
		body.position=Vector3(-6.10,.06,12.)
		body.velocity=Vector3.LEFT*20.
		player.pos=body.position
		player.vel=body.velocity
		arena.prepare_camera_step(body,player,1./RATE)
		arena.render(state,1./HZ,.95)
		if arena.displayed.x < -6.16:
			printerr("Franchissement ",arena.displayed)
			bad=true
		player.pin=.5
		body.position=start
		player.pos=start
		arena.render(state,1./HZ,.9)
		if arena.displayed!=start:bad=true
	game.solo=true
	game.leave()
	game.ui.music.stop()
	game.ui.sound.stop()
	for i in 10:
		await process_frame
		OS.delay_msec(12)
	quit(int(bad))
