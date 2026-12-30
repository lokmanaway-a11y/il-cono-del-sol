extends SceneTree

const Voice = preload("res://voice/voice.gd")
const Codec = preload("res://voice/adpcm.gd")
const CLEAN_KIT := [0, 1, 2, 3, 12]

var _voice: Node
var _wav_root: String
var _results: Array[Dictionary] = []
var _feedback: Array[String] = []
var _packets: Array[PackedByteArray] = []
var _packet_times: Array[int] = []
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_wav_root = OS.get_environment("DICTUM_VOICE_TEST_WAVS")
	if _wav_root.is_empty():
		printerr("Définir DICTUM_VOICE_TEST_WAVS sur le dossier produit par verify_audio.py.")
		quit(2)
		return
	Engine.max_fps = 120
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	_voice = Voice.new()
	root.add_child(_voice)
	_voice.recognized.connect(func(spell: int, word: String):
		_results.append({"spell": spell, "word": word, "at": Time.get_ticks_msec()}))
	_voice.feedback.connect(func(message: String): _feedback.append(message))
	_voice.packet.connect(func(data: PackedByteArray):
		_packets.append(data)
		_packet_times.append(Time.get_ticks_usec()))
	_check(_voice.status == "Micro inactif" and _voice._capture == null, "micro coupé au démarrage")
	_voice.configure(CLEAN_KIT, "Default", 0.65, true, false, true, 0.5)
	var deadline := Time.get_ticks_msec() + 30000
	while _voice._worker_port == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	if _voice._worker_port == 0:
		printerr("Service tinyASR non disponible : %s" % _voice.status)
		quit(2)
		return
	var latencies: Array[int] = []
	for spell in Voice.WORDS.size():
		_voice.configure(_kit_for(spell), "Default", 0.65, true, false, true, 0.5)
		var report: Dictionary = await _sample("france", spell)
		_check(report.get("spell", -1) == spell, "tinyASR via AudioEffectCapture : %s (%s)" % [Voice.WORDS[spell], _voice.detail])
		if report.get("spell", -1) == spell:
			latencies.append(report.latency)
	latencies.sort()
	if not latencies.is_empty():
		print("Reconnaissance Godot → tinyASR : %d/%d, fin du signal → événement médiane %d ms, max %d ms" % [
			latencies.size(), Voice.WORDS.size(), latencies[latencies.size() >> 1], latencies.back()])
	_voice.configure(range(Voice.WORDS.size()), "Default", 0.65, true, false, true, 0.5)
	var weak_count := 0
	var weak_samples := [1, 4, 8, 12, 14, 15]
	for spell: int in weak_samples:
		var report: Dictionary = await _sample("france", spell, false, -24.0)
		var matches: bool = report.get("spell", -1) == spell
		_check(matches, "signal faible (−24 dB) : " + Voice.WORDS[spell])
		weak_count += int(matches)
	print("Signaux faibles à −24 dB : %d/%d" % [weak_count, weak_samples.size()])
	_voice.configure(CLEAN_KIT, "Default", 0.65, true, false, true, 0.5)
	var isolated: Dictionary = await _sample("france", 8)
	_check(isolated.is_empty(), "sort hors du kit rejeté")
	_check(_feedback.size() == 1 and "kit" in _feedback[0], "message pour le sort hors kit")
	_check_rejection()
	_voice.configure(CLEAN_KIT, "Default", 0.65, false, false, true, 0.5)
	_check(_voice._capture == null, "pas de capture en mode poussé au repos")
	_voice.hold(true)
	var pushed: Dictionary = await _sample("france", 1, true)
	_check(pushed.get("spell", -1) == 1, "pousser à incanter reconnaît Paralysie")
	if pushed.has("latency"):
		print("Pousser à incanter : relâchement → événement %d ms" % pushed.release_latency)
	_check(_voice._capture == null, "relâcher arrête la capture sans chat")
	_check_repetition()
	await _check_calibration()
	await _check_chat()
	_voice.queue_free()
	await process_frame
	print("Vérifications Godot : %d échec(s)" % _failures)
	quit(int(_failures > 0))

func _sample(variant: String, spell: int, pushed := false, input_db := 0.0) -> Dictionary:
	_results.clear()
	_feedback.clear()
	var folder := _wav_root.path_join(variant)
	var stream := AudioStreamWAV.load_from_file(folder.path_join("%d.wav" % spell))
	await _wait_for_capture()
	if stream == null or _voice._capture == null:
		_check(false, "entrée WAV et bus micro disponibles")
		return {}
	var ends := FileAccess.get_file_as_string(folder.path_join("ends.txt")).split("\n")
	var speech_end_ms := roundi(int(ends[spell]) * 1000.0 / Codec.RATE)
	# Une source WAV traverse le même AudioEffectCapture et le même mixeur qu’un micro.
	_voice._microphone.stop()
	_voice._microphone.volume_db = input_db
	_voice._microphone.stream = stream
	_voice._capture.clear_buffer()
	_voice._microphone.play()
	var started := Time.get_ticks_msec()
	var measured_end := 0
	var released := 0
	while Time.get_ticks_msec() - started < int(stream.get_length() * 1000.0) + 1200:
		var now := Time.get_ticks_msec()
		var position := 0
		if _voice._microphone != null:
			position = roundi(_voice._microphone.get_playback_position() * 1000.0)
		if measured_end == 0 and position >= speech_end_ms:
			measured_end = now
		if pushed and released == 0 and position >= speech_end_ms + 55:
			released = now
			_voice.hold(false)
		if measured_end > 0 and now - measured_end >= 1200 and _voice._pending.is_empty():
			break
		await process_frame
	if _results.is_empty():
		return {}
	_check(_results.size() == 1, "un seul signal par énoncé")
	var report := _results[0].duplicate()
	report.latency = int(report.at) - (measured_end if measured_end > 0 else started + speech_end_ms)
	report.release_latency = int(report.at) - released
	return report

func _check_rejection() -> void:
	_feedback.clear()
	var now := Time.get_ticks_msec()
	_voice._pending[42] = {"expires":now + 2500}
	_voice._handle_recognition({"kind":"transcript", "utterance":42, "text":"projection"}, now)
	_check(_feedback.size() == 1 and "projection" in _feedback[0], "message pour un mot non reconnu")
	_check(_results.is_empty(), "un mot non reconnu ne déclenche aucun sort")

func _check_repetition() -> void:
	_results.clear()
	_voice._reset_recognition()
	var now := Time.get_ticks_msec()
	for serial in [40, 41]:
		_voice._pending[serial] = {"expires":now + 2500}
		_voice._handle_recognition({"kind":"transcript", "utterance":serial, "text":"effacement"}, now)
	_check(_results.size() == 1, "répétition immédiate du même sort bloquée")

func _check_calibration() -> void:
	_voice.calibrate()
	await _wait_for_capture()
	if _voice._capture == null:
		_check(false, "micro ouvert pour le calibrage")
		return
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = Codec.RATE
	var random := RandomNumberGenerator.new()
	random.seed = 713
	var ambient := PackedByteArray()
	ambient.resize(Codec.RATE * 4)
	for sample in range(Codec.RATE * 2):
		ambient.encode_s16(sample * 2, random.randi_range(-1600, 1600))
	stream.data = ambient
	_voice._microphone.stop()
	_voice._microphone.stream = stream
	_voice._microphone.play()
	await create_timer(1.55).timeout
	_check(_voice.status == "Calibrage terminé", "calibrage avec ambiance synthétique")
	_check(_voice._noise_floor > 0.010 and _voice._noise_floor < 0.04, "estimation du bruit de fond")
	_check(_voice._capture == null, "calibrage libère le micro au repos")

func _wait_for_capture() -> void:
	var deadline := Time.get_ticks_msec() + 500
	while _voice._capture == null and Time.get_ticks_msec() < deadline:
		await process_frame

func _check_chat() -> void:
	_voice.configure(CLEAN_KIT, "Default", 0.65, false, true, false, 0.4)
	_packets.clear()
	_packet_times.clear()
	await _sample("france", 13)
	_check(_packets.size() >= 5, "émission chat sans tinyASR")
	var packet_bytes := PackedByteArray()
	for index in _packets.size():
		packet_bytes = _packets[index]
		_check(packet_bytes.size() <= 1100 and Codec.valid(packet_bytes), "format du paquet chat")
		if index > 0:
			_check(_packet_times[index] - _packet_times[index - 1] >= 20000, "cadence du chat ≤ 50/s")
	if packet_bytes.is_empty():
		return
	var decoded := Codec.decode(packet_bytes)
	_check(decoded.size() == Codec.FRAME, "décodage ADPCM")
	_voice.set_transmit(false)
	_check(_voice._capture == null, "couper l’émission arrête le micro seul")
	var before: int = _packets.size()
	_voice.locate(2, Vector3(3.0, 0.0, -4.0))
	_voice.receive(2, packet_bytes)
	_check(_voice._peers.has(2), "réception après coupure de l’émission")
	_check(_voice._peers[2].player.position == Vector3(3.0, 0.0, -4.0), "position audio 3D")
	await create_timer(0.13).timeout
	_check(_packets.size() == before, "aucune émission en réception seule")
	_voice.mute(2, true)
	_voice.receive(2, packet_bytes)
	_check(not _voice._peers.has(2), "joueur muet ignoré")
	_voice.mute(2, false)
	_voice.receive(2, packet_bytes)
	_check(_voice._peers.has(2), "réception après réactivation du joueur")
	_voice.clear_peers()
	_check(_voice._peers.is_empty(), "fin de session efface les lecteurs")

func _kit_for(spell: int) -> Array:
	if spell >= 12 and spell < 16:
		return [0, 1, 2, 3, spell]
	if spell >= 4:
		return [0, 1, 2, spell, 12]
	return CLEAN_KIT

func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr("ÉCHEC : " + description)
