extends SceneTree
# Même chemin de détection et même auxiliaire qu'en jeu. Seule l'entrée
# matérielle est remplacée par les WAV PCM et V par les appels à hold().
class Replay extends "res://voice/voice.gd":
	func _refresh_capture() -> void:
		pass

const BYTES := 1280 # Une trame de 40 ms, 16 kHz, mono 16 bits.
var voice := Replay.new()
var heard: Array[int] = []
var signal_at := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var source := OS.get_environment("ICS_VOICE_CASES")
	if not FileAccess.file_exists(source):
		printerr("Définir ICS_VOICE_CASES sur le manifeste des incantations.")
		quit(2)
		return
	var cases = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not cases is Array or cases.is_empty():
		quit(2)
		return
	root.add_child(voice)
	voice.configure(range(voice.WORDS.size()), "Default", .65, false, false, true, 0.)
	voice.recognized.connect(func(id: int, _name: String):
		heard.append(id)
		signal_at = Time.get_ticks_msec())
	var limit := Time.get_ticks_msec() + 20000
	while voice._worker_port == 0 and Time.get_ticks_msec() < limit:
		await process_frame
	if voice._worker_port == 0:
		printerr(voice.status)
		quit(2)
		return
	var failures := 0
	var immediate := OS.get_environment("ICS_VOICE_IMMEDIATE") == "1"
	var tail := 0 if immediate else 2
	for series in 3:
		for clip in cases:
			var path: String = clip[0]
			if not path.is_absolute_path(): path = source.get_base_dir().path_join(path)
			var wav := AudioStreamWAV.load_from_file(path)
			if not wav or wav.mix_rate != 16000 or wav.stereo or wav.format != AudioStreamWAV.FORMAT_16_BITS:
				printerr("WAV attendu en PCM mono 16 kHz 16 bits.")
				quit(2)
				return
			var levels := PackedFloat32Array()
			var pcm := wav.data
			pcm.resize((ceili(pcm.size()/float(BYTES)) + 10) * BYTES)
			for offset in range(0, pcm.size(), BYTES):
				var energy := 0.
				for i in range(offset, offset + BYTES, 2):
					energy += pow(pcm.decode_s16(i)/32768., 2.)
				levels.append(sqrt(energy/640.))
			var last := levels.size() - 1
			var threshold := maxf(float(Array(levels).max()) * .09, .001)
			while last > 0 and levels[last] < threshold:
				last -= 1
			# Les deux modes utilisent le même repère. V est relâchée après
			# deux trames ou dès la dernière trame forte dans le test immédiat.
			var modes := [true, false] if series % 2 == 0 else [false, true]
			if immediate: modes = [false]
			for auto_mode in modes:
				voice.configure(range(voice.WORDS.size()), "Default", .65, auto_mode, false, true, 0.)
				voice._reset_recognition()
				voice._ambient.clear()
				voice._ambient_tick = 0
				voice._ambient_floor = voice.DEFAULT_NOISE_FLOOR
				heard.clear()
				signal_at = 0
				var spoken_at := 0
				var release := 0
				if not auto_mode: voice.hold(true)
				var start := Time.get_ticks_msec()
				for frame in levels.size():
					while Time.get_ticks_msec() < start + frame * 40:
						await process_frame
					voice._on_audio(pcm.slice(frame * BYTES, (frame + 1) * BYTES), levels[frame])
					if frame == last: spoken_at = Time.get_ticks_msec()
					if not auto_mode and frame == last + tail:
						release = Time.get_ticks_msec()
						voice.hold(false)
						break
				while not voice._pending.is_empty():
					await process_frame
				var ok := heard == [int(clip[1])] and signal_at >= spoken_at and spoken_at > 0
				print("CHRONO\t", series, "\t", "auto" if auto_mode else "V", "\t", clip[2], "\t", heard,
					"\t", signal_at - spoken_at if ok else -1, "\t", signal_at - release if release and ok else -1)
				if not ok: failures += 1
	voice.free()
	quit(int(failures > 0))
