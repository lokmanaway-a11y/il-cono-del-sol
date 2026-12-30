extends Node3D
# Réplique locale de déplacement. Elle n'exécute ni dégâts ni pouvoirs.
const Fighter = preload("res://sim/fighter.gd")
const DELAY_MS = 100
var body := Fighter.new()
var history := {}
var proxies: Array[StaticBody3D] = []
var frames: Array[Dictionary] = []
var correction := Vector3.ZERO
var initialized := false
var last_ack := -1

func setup(id: int, pact: int) -> void:
	body.id = id
	body.pact = pact
	add_child(body)
	body.collision_mask = 1 | 4

# Répliques passives. La dynamique des voitures et caisses reste sur l’hôte.
func _update_props(props: Array) -> void:
	for i in props.size():
		if i >= proxies.size():
			var prop=preload("res://sim/prop.gd").new()
			prop.initialize(Vector3.ZERO,preload("res://world/kasumi.gd").prop_kind(i))
			var proxy=StaticBody3D.new()
			proxy.collision_layer=4
			proxy.collision_mask=0
			prop.remove_child(prop.collider)
			proxy.add_child(prop.collider)
			prop.free()
			add_child(proxy)
			proxies.append(proxy)
		proxies[i].transform=Transform3D(Basis.from_euler(props[i].rot),props[i].pos)

func receive(state: Dictionary, mine: int, ack: int) -> void:
	_update_props(state.props)
	var now := Time.get_ticks_msec()
	frames.append({"at":now,"players":state.players.duplicate(true)})
	while frames.size() > 2 and (frames[1].at < now - DELAY_MS or frames.size() > 10):
		frames.pop_front()
	if not state.players.has(mine):return
	var p: Dictionary = state.players[mine]
	var locked: bool = p.get("barrage_locked", false)
	var forced: bool = p.respawn > 0 or p.stun > 0 or p.pin > 0 or p.rewind > 0 or body.inverted != (p.inv > 0) \
		or locked or body.barrage_locked != locked
	if not initialized or forced or not history.has(ack):
		if not initialized or forced or body.position.distance_to(p.pos) > 2.0:
			_snap(p)
	elif ack > last_ack:
		var delta_pos: Vector3 = p.pos - history[ack].pos
		var delta_vel: Vector3 = p.vel - history[ack].vel
		if delta_pos.length() > 1.6 or delta_vel.length() > 12.0:
			_snap(p)
		else:
			correction = delta_pos.limit_length(.65)
			if delta_vel.length() > 4.:body.velocity += delta_vel * .4
	for key in history.keys():
		if key < ack:history.erase(key)
	last_ack = ack
	for key in ["inv","stun","pin","respawn","hp"]:
		body.set(key,p[key])
	body.barrage_locked = locked

func _snap(p: Dictionary) -> void:
	body.reset_to(p.pos)
	if p.inv > 0:body.set_inverted(true)
	body.position = p.pos
	body.velocity = p.vel
	body.force_update_transform()
	correction = Vector3.ZERO
	history.clear()
	initialized = true

func predict(dt: float, input: Dictionary, p: Dictionary, serial: int) -> void:
	if not initialized or p.respawn > 0 or p.rewind > 0 or p.pin > 0:return
	body.update_timers(dt)
	body.move_tick(dt,input)
	var shift := correction * (1.-exp(-12.*dt))
	if not body.barrage_locked and shift.length_squared() > .000001:
		body.move_and_collide(shift)
		correction -= shift
	history[serial] = {"pos":body.position,"vel":body.velocity}
	if history.size() > 180:history.erase(history.keys()[0])
	if body.barrage_locked:return
	p.pos = body.position
	p.vel = body.velocity
	p.grounded = body.is_on_floor()
	p.air_jump = body.air_jump_used
	p.wall_mode = body.wall_mode
	p.wall_normal = body.wall_normal
	p.crouch = body.crouch
	p.sliding = body.slide > 0.
	p.dashing = body.dash_timer > 1.06
	p.charge = body.charge
	p.mantle = body.mantle
	p.vault = body.mantle_vault
	p.high_ledge = body.high_ledge

func interpolate(state: Dictionary, mine: int) -> Dictionary:
	if frames.size() < 2:return state
	var now := Time.get_ticks_msec()-DELAY_MS
	var a: Dictionary = frames[0]
	var b: Dictionary = frames[1]
	for i in range(1,frames.size()):
		a=frames[i-1]
		b=frames[i]
		if b.at >= now:break
	var weight := clampf(float(now-a.at)/maxi(1,b.at-a.at),0.,1.)
	var result := state.duplicate()
	result.players = state.players.duplicate()
	for id in result.players:
		if id == mine or not a.players.has(id) or not b.players.has(id):continue
		var start: Dictionary = a.players[id]
		var end: Dictionary = b.players[id]
		if start.pos.distance_squared_to(end.pos)>9. or (start.respawn>0)!=(end.respawn>0):continue
		var render := start.duplicate()
		render.pos = start.pos.lerp(end.pos,weight)
		render.yaw = lerp_angle(start.yaw,end.yaw,weight)
		render.pitch = lerpf(start.pitch,end.pitch,weight)
		result.players[id] = render
	return result
