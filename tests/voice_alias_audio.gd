extends SceneTree

const Voice = preload("res://voice/voice.gd")
const Codec = preload("res://voice/adpcm.gd")

var _voice: Node
var _events: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var corpus := "stress" if "stress" in OS.get_cmdline_user_args() else "aliases"
	var fixtures := OS.get_environment("ICS_FIXTURES").path_join(corpus)
	var cases: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixtures.path_join("cases.json")))
	if not cases is Array or cases.is_empty():
		printerr("Définir ICS_FIXTURES sur le dossier produit par verify_audio.py --", corpus, ".")
		quit(2)
		return
	_voice = Voice.new()
	root.add_child(_voice)
	_voice.configure(range(Voice.WORDS.size()), "Default", 0.65, false, false, true, 0.0)
	_voice.recognized.connect(func(spell: int, word: String): _events.append([spell, word]))
	var ready_by := Time.get_ticks_msec() + 30000
	while _voice._worker_port == 0 and Time.get_ticks_msec() < ready_by:
		await process_frame
	if _voice._worker_port == 0:
		printerr(_voice.status)
		quit(2)
		return

	var failures := 0
	var commands := 0
	var witnesses := 0
	var rejected := 0
	var latencies: Array[int] = []
	for sample: Dictionary in cases:
		var file: String = sample.wav
		var spell: int = sample.spell
		var expected := [[spell, Voice.WORDS[spell]]] if spell >= 0 else []
		commands += int(spell >= 0)
		witnesses += int(spell < 0)
		var decoded := await _play(fixtures.path_join(file))
		if not decoded or _events != expected:
			failures += 1
			printerr("ÉCHEC %s · attendu %s · reçu %s · %s" % [file, expected, _events, _voice.detail])
		elif spell >= 0:
			latencies.append(_voice.last_decode_ms)
		else:
			rejected += 1
	print("Formules courtes et noms officiels · %d/%d commandes · %d/%d témoins rejetés" % [
		latencies.size(), commands, rejected, witnesses])
	if not latencies.is_empty():
		latencies.sort()
		print("Envoi → réponse tinyASR · médiane %d ms · maximum %d ms" % [
			latencies[latencies.size() >> 1], latencies.back()])
	_voice.free()
	quit(int(failures > 0))

func _play(file: String) -> bool:
	_voice._reset_recognition()
	_voice.detail = ""
	_voice.last_decode_ms = -1
	_events.clear()
	var stream := AudioStreamWAV.load_from_file(file)
	if stream == null or stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.stereo or stream.mix_rate != Codec.RATE:
		return false
	var frame_bytes := 2 * Codec.FRAME
	var samples := stream.data
	samples.resize((ceili(float(samples.size()) / frame_bytes) + Voice.VAD_TRAILING_FRAMES) * frame_bytes)
	for offset in range(0, samples.size(), frame_bytes):
		var pcm := samples.slice(offset, offset + frame_bytes)
		var energy := 0.0
		for sample in range(0, frame_bytes, 2):
			var value := pcm.decode_s16(sample) / 32768.0
			energy += value * value
		_voice._recognition_audio(pcm, sqrt(energy / Codec.FRAME))
	while not _voice._pending.is_empty():
		await process_frame
	return _voice.last_decode_ms >= 0
