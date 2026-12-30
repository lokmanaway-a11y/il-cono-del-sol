extends SceneTree

const Emotes := preload("res://art/emotes.gd")
const DanceAudio := preload("res://art/dance_audio.gd")

class TestArena extends Node3D:
	var game := {"mine": 1, "cfg": {"music": true}}
	var actors := {}
	var camera := Camera3D.new()

var arena := TestArena.new()
var audio := DanceAudio.new()
var dancers := {}
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var base_buses := AudioServer.bus_count
	root.add_child(arena)
	arena.add_child(arena.camera)
	arena.add_child(audio)
	for x in [0.0, 4.0, -4.4]:
		var actor := Node3D.new()
		actor.position.x = x
		arena.add_child(actor)
		arena.actors[arena.actors.size() + 1] = actor
	_catalogue()
	await _play_each()
	await _selection_and_wall()
	await _clock_and_fades()
	audio.free()
	# La sortie audio du système est asynchrone, laisser passer ses derniers tampons.
	await create_timer(.16).timeout
	_check(AudioServer.bus_count == base_buses, "Décharger l’arène libère les deux bus de danse")
	print("Danses audio · %d vérifications, %d échec(s)." % [checks, failures])
	quit(failures)

func _catalogue() -> void:
	_check(Emotes.DANCES.size() == 9, "Le catalogue contient neuf extraits")
	for id in Emotes.DANCES.size():
		var dance: Dictionary = Emotes.DANCES[id]
		var stream := audio._stream(dance)
		_check(dance.id == id and dance.slot == id + 1 and dance.loop == (id == 8)
			and stream != null and stream.loop == dance.loop and absf(stream.get_length() - dance.duration) < 0.1,
			"L’extrait %d est lisible, à la durée et dans le mode du catalogue" % (id + 1))

func _play_each() -> void:
	for id in Emotes.DANCES.size():
		dancers[1] = _record(id, id, 0.0)
		await _ticks(0.06)
		_check(_voice().id == id and _voice().player.stream == audio._stream(Emotes.DANCES[id])
			and audio.is_audible() and _playing() <= 2,
			"La danse %d joue son extrait pendant les changements rapides" % (id + 1))
	audio.clear()

func _selection_and_wall() -> void:
	dancers = {2: _record(0, 1, 1.8), 3: _record(1, 1, 2.4)}
	await _ticks(0.10)
	_check(_voice().peer == 2 and audio.is_audible() and _voice().panner.pan > 0.9
		and is_equal_approx(_voice().gain, 0.79 * 7.0 / 8.0),
		"Le danseur le plus proche à droite est audible au gain de distance")
	_check(absf(_voice().player.get_playback_position() - (_now() - dancers[2].start)) < 0.4,
		"Un danseur déjà en cours démarre au temps écoulé")
	arena.actors[3].position.x = -3.55
	await _ticks(0.04)
	_check(_voice().peer == 2, "Un écart inférieur à 0,7 m conserve le danseur précédent")
	arena.actors[3].position.x = -3.0
	await _ticks(0.10)
	_check(_voice().peer == 3 and _voice().panner.pan < -0.9 and _playing() == 1,
		"Un danseur suffisamment plus proche prend la priorité et l’ancienne piste s’arrête")
	var wall := _wall()
	# Jolt enregistre le nouvel obstacle au pas physique suivant.
	await physics_frame
	await _ticks(0.32)
	_check(absf(_voice().gain - 0.79 * 0.34) < 0.04 and _voice().filter.cutoff_hz < 1600.0,
		"Un mur applique le gain de 0,34 et ramène la coupure près de 1 450 Hz")
	wall.free()
	dancers[1] = _record(5, 1, 0.15)
	await _ticks(0.1)
	_check(_voice().peer == 1 and is_zero_approx(_voice().panner.pan) and is_equal_approx(_voice().gain, 1.0),
		"La danse personnelle a priorité, reste centrée et garde son gain nominal")
	arena.game.cfg.music = false
	audio.update(arena, dancers, 0.0)
	_check(not audio.is_audible() and _playing() == 0, "La sourdine arrête immédiatement les deux sources")
	arena.game.cfg.music = true
	dancers.erase(1)
	arena.actors[2].position.x = 11.1
	arena.actors[3].position.x = -13.1
	await _ticks(0.05)
	_check(not audio.is_audible() and _playing() == 0, "Les danses distantes de plus de 11 m restent silencieuses")

func _clock_and_fades() -> void:
	dancers = {1: _record(1, 1, 2.0)}
	await _ticks(0.1)
	var previous := audio._foreground
	dancers[1] = _record(1, 2, 0.0)
	audio.update(arena, dancers, 0.0)
	_check(audio._foreground != previous and _voice().serial == 2 and _voice().level == 0.0
		and _playing() == 2, "Un nouveau numéro rejoue la même piste avec un fondu entrant")
	await _ticks(0.12)
	_check(_playing() == 1 and _voice().player.get_playback_position() < 0.5 and audio.is_audible(),
		"La piste relancée revient à zéro et libère la source précédente après 90 ms")
	previous = audio._foreground
	_voice().player.seek(4.0)
	await _ticks(0.1)
	_check(audio._foreground != previous and _voice().player.get_playback_position() < 1.0,
		"Une dérive supérieure à 460 ms resynchronise sans garder une deuxième piste")
	var period: float = Emotes.DANCES[8].duration
	dancers[1] = _record(8, 3, 3.0 * period + period - 0.17)
	await _ticks(0.06)
	previous = audio._foreground
	var player: AudioStreamPlayer = _voice().player
	_check(is_equal_approx(player.pitch_scale * period, player.stream.get_length())
		and player.get_playback_position() > period - 0.4,
		"Une arrivée tardive dans Back on 74 reprend la phase du quatrième tour")
	await _ticks(0.28)
	_check(audio._foreground == previous and player.playing and player.get_playback_position() < 0.5,
		"La boucle reprend naturellement au début à sa période musicale")
	dancers[1] = _record(7, 4, Emotes.DANCES[7].duration - 0.29)
	await _ticks(0.09)
	# Comparer trois positions du même extrait. L'ordonnanceur peut sauter
	# la fenêtre du fondu si on se contente d'attendre 110 ms.
	var full:float = _voice().gain
	for fraction in [.9,.5,.1]:
		dancers[1].start = _now() - Emotes.DANCES[7].duration + .170*fraction
		audio.update(arena, dancers, 0.)
		_check(absf(_voice().level-full*fraction)<.02, "Fondu de 170 ms, fraction attendue %.1f" % fraction)
	await _ticks(0.23)
	_check(not audio.is_audible() and _playing() == 0, "Une fin naturelle ne redémarre jamais d’elle-même")
	dancers[1] = _record(8, 5, 0.2)
	await _ticks(0.1)
	dancers.clear()
	audio.update(arena, dancers, 0.0)
	_check(audio.is_audible() and audio._foreground == -1, "L’arrêt lance une sortie brève")
	await _ticks(0.095)
	_check(not audio.is_audible() and _playing() == 0, "L’arrêt libère la source à la fin de la sortie")

func _record(id: int, serial: int, elapsed: float) -> Dictionary:
	return {"id": id, "serial": serial, "start": _now() - elapsed}

func _now() -> float:
	return Time.get_ticks_msec() * 0.001

func _ticks(seconds: float) -> void:
	var previous := _now()
	var until := previous + seconds
	while previous < until:
		await physics_frame
		var now := _now()
		audio.update(arena, dancers, now-previous)
		previous=now

func _voice() -> Dictionary:
	return audio._voices[audio._foreground]

func _playing() -> int:
	return audio._voices.filter(func(voice): return voice.player.playing).size()

func _wall() -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.position.x = -1.5
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 4.0, 4.0)
	collision.shape = box
	wall.add_child(collision)
	arena.add_child(wall)
	return wall

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC · " + label)
