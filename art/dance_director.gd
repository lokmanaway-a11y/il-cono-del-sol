extends RefCounted

# Les émotes lisent les commandes et l’état validé du combat, sans jamais
# écrire dans la simulation, la caméra ou la capsule du personnage.
const DANCES=preload("res://art/emotes.gd").DANCES
const Wheel=preload("res://ui/roue.gd")
var wheel=Wheel.new()
var game
var serial:=0
var local:Dictionary={}
var audio

func setup(owner_game,layer):
	game=owner_game
	wheel.director=self
	layer.add_child(wheel)
	game.net.dance_allowed=allowed

func begin():
	local.clear()
	audio=preload("res://art/dance_audio.gd").new()
	game.arena.add_child(audio)

func clear():
	wheel.cancel()
	local.clear()
	if is_instance_valid(audio):audio.clear()
	audio=null

func all_dances()->Dictionary:
	return local if game.solo else game.net.dances

func local_active()->bool:
	return all_dances().has(game.mine)

func can_start()->bool:
	return game.screen=="game" and allowed(game.mine)

func allowed(peer:int)->bool:
	if not game.playing or game.remaining>game.duration() or game.remaining<=0.:return false
	if game.last_standing() and game.net.round_over:return false
	if not game.state.has("players") or not game.state.players.has(peer):return false
	var p:Dictionary=game.state.players[peer]
	if p.hp<=0 or p.respawn>0 or p.stun>0 or p.pin>0 or p.inv>0 or p.rewind>0 or p.charge>0:return false
	if p.get("sliding",false) or p.crouch or p.get("barrage_locked",false) or p.get("astre_locked",false):return false
	if p.get("dashing",false) or p.get("mantle",0.)>0 or p.get("wall_mode",0)!=0:return false
	if not p.get("grounded",true) or Vector2(p.vel.x,p.vel.z).length()>7.1:return false
	if game.arena.barrages.has(peer):return false
	var actor=game.arena.actors.get(peer)
	if is_instance_valid(actor) and (actor.ultimate_time>=0. or actor.punch_time>0. or actor.gesture>0.):return false
	return true

func request(id:int)->bool:
	if id < -1 or id>=DANCES.size() or (id>=0 and not can_start()):return false
	if not game.solo:return game.net.request_dance(id)
	if id<0:local.erase(game.mine)
	else:
		serial+=1
		local[game.mine]={"id":id,"serial":serial,"start":Time.get_ticks_msec()*.001}
	return true

func age(entry:Dictionary)->float:
	return maxf(0.,Time.get_ticks_msec()*.001-entry.start)

func stop(peer:int):
	if game.solo:local.erase(peer)
	elif game.net.hosting:game.net.stop_dance(peer)

func check_commands(commands:Dictionary):
	var dancers=all_dances()
	if dancers.is_empty():return
	for peer in dancers.keys():
		var c:Dictionary=commands.get(peer,{})
		if c.get("run",false) and c.get("move",Vector2.ZERO).length_squared()>.001:
			stop(peer)
		elif c.get("cast",-1)>=0 or c.get("punch",false) or c.get("dash",false) or c.get("jump",false) or c.get("crouch",false):
			stop(peer)

func update(dt:float):
	if not is_instance_valid(audio):return
	var dancers=all_dances()
	if not dancers.is_empty():
		for peer in dancers.keys():
			var entry:Dictionary=dancers[peer]
			var clip=DANCES[entry.id]
			# Côté invité, une expiration locale coupe le son même si la
			# confirmation du serveur n’est pas encore arrivée.
			if not clip.loop and age(entry)>=clip.duration:
				if game.solo or game.net.hosting:stop(peer)
				else:dancers.erase(peer)
			elif (game.solo or game.net.hosting) and not allowed(peer):stop(peer)
	audio.update(game.arena,dancers,dt)

func pose(actor,peer:int):
	var entry=all_dances().get(peer)
	if entry!=null:actor.set_dance(entry.id,entry.serial,age(entry))
	elif actor.dance.current>=0:actor.set_dance(-1,-1,0.)

func audible()->bool:
	return is_instance_valid(audio) and audio.is_audible()
