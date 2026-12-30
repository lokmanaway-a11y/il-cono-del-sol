extends Node

const Emotes := preload("res://art/emotes.gd")
const REACH := 11.0
const HYSTERESIS := 0.7
const WALL_GAIN := 0.34
const WALL_CUTOFF := 1450.0
const OPEN_CUTOFF := 20500.0
const ATTACK := 0.036
const NATURAL_FADE := 0.170
const RELEASE := 0.070
const MAX_DRIFT := 0.460

var _voices: Array[Dictionary] = []
const LIBRARY=preload("res://art/danses.res")
var _foreground := -1

func _ready() -> void:
	for index in 2:
		var bus := StringName("Dance_%d_%d" % [get_instance_id(), index])
		var panner := AudioEffectPanner.new()
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = OPEN_CUTOFF
		filter.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus()
		var bus_index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_index, bus)
		AudioServer.set_bus_send(bus_index,&"Danses")
		AudioServer.add_bus_effect(bus_index, panner)
		AudioServer.add_bus_effect(bus_index, filter)
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_voices.append({"player": player, "bus": bus, "panner": panner, "filter": filter,
			"level": 0.0, "release_at": 0.0, "release_gain": 0.0})

func _exit_tree() -> void:
	clear()
	for voice in _voices:
		var index := AudioServer.get_bus_index(voice.bus)
		if index > 0:
			AudioServer.remove_bus(index)
	_voices.clear()

func clear() -> void:
	_foreground = -1
	for voice in _voices:
		_stop(voice)

func is_audible() -> bool:
	return _voices.any(func(voice): return voice.player.playing and voice.level > 0.0001)

func update(arena: Node3D, dancers: Dictionary, dt: float) -> void:
	if _voices.is_empty():
		return
	if not arena.game.cfg.music or arena.game.cfg.get("dance_gain",.25)<=0.:
		clear()
		return
	var now := Time.get_ticks_msec() * 0.001
	for voice in _voices:
		if voice.release_at <= 0.0:
			continue
		var remaining: float = voice.release_at - now
		if remaining <= 0.0 or not voice.player.playing:
			_stop(voice)
		else:
			_set_level(voice, voice.release_gain * (remaining / RELEASE))
	var audible := _choose(arena, dancers, now)
	if audible.is_empty():
		_retire(now)
		return
	var record: Dictionary = dancers[audible.peer]
	var dance: Dictionary = Emotes.DANCES[record.id]
	var elapsed := maxf(0.0, now - float(record.start))
	var phase := fposmod(elapsed, dance.duration) if dance.loop else elapsed
	if _foreground < 0 or _needs_sync(_voices[_foreground], audible.peer, record, dance, phase):
		_switch(audible, record, dance, phase, now)
	if _foreground >= 0:
		var voice := _voices[_foreground]
		var blend := 1.0 - exp(-dt / 0.08)
		voice.gain = lerpf(voice.gain, audible.gain, blend)
		voice.panner.pan = lerpf(voice.panner.pan, audible.pan, blend)
		voice.filter.cutoff_hz = exp(lerpf(log(voice.filter.cutoff_hz), log(audible.cutoff), blend))
		var attack := clampf((now - float(voice.opened)) / ATTACK, 0.0, 1.0)
		var ending := 1.0 if dance.loop else clampf((dance.duration - elapsed) / NATURAL_FADE, 0.0, 1.0)
		_set_level(voice, voice.gain * attack * ending)

func _active(record: Dictionary, now: float) -> bool:
	var id: int = record.get("id", -1)
	return id >= 0 and id < Emotes.DANCES.size() \
		and (Emotes.DANCES[id].loop or now - float(record.start) < Emotes.DANCES[id].duration)

func _choose(arena: Node3D, dancers: Dictionary, now: float) -> Dictionary:
	var mine: int = arena.game.mine
	if dancers.has(mine) and _active(dancers[mine], now):
		return {"peer": mine, "gain": 1.0, "pan": 0.0, "cutoff": OPEN_CUTOFF}
	var camera: Camera3D = arena.camera
	var local: Node3D = arena.actors.get(mine)
	var ear := local.global_position + Vector3.UP * 1.25 if is_instance_valid(local) else camera.global_position
	var previous_peer: int = _voices[_foreground].peer if _foreground >= 0 else 0
	var closest := REACH
	var previous_distance := INF
	var peer := 0
	for candidate: int in dancers:
		var actor: Node3D = arena.actors.get(candidate)
		if not is_instance_valid(actor) or not _active(dancers[candidate], now):
			continue
		var distance := ear.distance_to(actor.global_position + Vector3.UP * 1.25)
		if candidate == previous_peer and distance < REACH:
			previous_distance = distance
		if distance < closest or (distance == closest and candidate < peer):
			closest = distance
			peer = candidate
	if previous_distance < REACH and previous_distance <= closest + HYSTERESIS:
		peer = previous_peer
		closest = previous_distance
	if peer == 0:
		return {}
	var point: Vector3 = arena.actors[peer].global_position + Vector3.UP * 1.25
	var ray := PhysicsRayQueryParameters3D.create(ear, point, 1)
	var blocked := ear.distance_squared_to(point) > 0.0001 \
		and not arena.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var gain := 0.79 * clampf((REACH - closest) / 8.0, 0.0, 1.0)
	var pan := ear.direction_to(point).dot(camera.global_basis.x.normalized())
	return {"peer": peer, "gain": gain * (WALL_GAIN if blocked else 1.0),
		"pan": clampf(pan, -1.0, 1.0), "cutoff": WALL_CUTOFF if blocked else OPEN_CUTOFF}

func _needs_sync(voice: Dictionary, peer: int, record: Dictionary, dance: Dictionary, phase: float) -> bool:
	if voice.peer != peer or voice.serial != record.serial or voice.id != record.id:
		return true
	var player: AudioStreamPlayer = voice.player
	if not player.playing:
		return dance.loop or phase < dance.duration - NATURAL_FADE
	var playback := player.get_playback_position() / player.pitch_scale \
		+ AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var drift := playback - phase
	if dance.loop:
		var period: float = dance.duration
		drift = fposmod(drift + period * 0.5, period) - period * 0.5
	return absf(drift) > MAX_DRIFT

func _switch(audible: Dictionary, record: Dictionary, dance: Dictionary, phase: float, now: float) -> void:
	var next := 1 - _foreground if _foreground >= 0 else int(_voices[0].player.playing)
	_retire(now)
	var stream := _stream(dance)
	if stream == null:
		return
	var voice := _voices[next]
	_stop(voice)
	var player: AudioStreamPlayer = voice.player
	player.stream = stream
	player.pitch_scale = stream.get_length() / dance.duration if dance.loop else 1.0
	voice.peer = audible.peer
	voice.serial = record.serial
	voice.id = record.id
	voice.opened = now
	voice.gain = audible.gain
	voice.panner.pan = audible.pan
	voice.filter.cutoff_hz = audible.cutoff
	_set_level(voice, 0.0)
	player.play(phase * player.pitch_scale)
	_foreground = next

func _stream(dance: Dictionary) -> AudioStreamMP3:
	return LIBRARY.get_animation(str(dance.id)).get_meta("son") as AudioStreamMP3

func _retire(now: float) -> void:
	if _foreground < 0:
		return
	var voice := _voices[_foreground]
	_foreground = -1
	if not voice.player.playing or voice.level <= 0.0001:
		_stop(voice)
		return
	voice.release_at = now + RELEASE
	voice.release_gain = voice.level

func _stop(voice: Dictionary) -> void:
	voice.player.stop()
	voice.player.stream = null
	voice.level = 0.0
	voice.release_at = 0.0

func _set_level(voice: Dictionary, level: float) -> void:
	voice.level = level
	voice.player.volume_db = linear_to_db(maxf(0.0001, level))
