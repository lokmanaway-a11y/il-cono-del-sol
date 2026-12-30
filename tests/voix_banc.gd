extends SceneTree

const Voice = preload("res://voice/voice.gd")
var events: Array = []
var voice: Node
var commands := 0
var correct := 0
var witnesses := 0
var rejected := 0
var corpus := OS.get_environment("ICS_VOICE_CASES")

# Liste JSON de [WAV, identifiant attendu ou -1, description]. Test audio
# uniquement, en amont de la détection du silence, sans ouvrir de micro.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not FileAccess.file_exists(corpus):
		printerr("Définir ICS_VOICE_CASES sur le manifeste JSON.")
		quit(2)
		return
	voice = Voice.new()
	root.add_child(voice)
	voice.recognized.connect(func(id: int, _word: String): events.append(id))
	voice.configure(range(voice.WORDS.size()), "Default", 0.65, false, false, true, 0.0)
	var ready_by := Time.get_ticks_msec() + 20000
	while voice._worker_port == 0 and Time.get_ticks_msec() < ready_by:
		await process_frame
	if voice._worker_port == 0:
		printerr(voice.status)
		quit(2)
		return
	var cases: Variant = JSON.parse_string(FileAccess.get_file_as_string(corpus))
	if not cases is Array or cases.is_empty():
		quit(2)
		return
	for fixture: Array in cases:
		var path: String = fixture[0]
		if not path.is_absolute_path(): path = corpus.get_base_dir().path_join(path)
		if not await trial(path, int(fixture[1]), fixture[2]):
			quit(2)
			return
	print("BILAN ASR %d/%d commandes, %d/%d refus corrects" % [correct,commands,rejected,witnesses])
	voice.free()
	quit(int(commands != correct or witnesses != rejected))

func trial(path: String, expected: int, key: String) -> bool:
	voice._reset_recognition()
	voice._ambient.clear()
	voice._ambient_floor = Voice.DEFAULT_NOISE_FLOOR
	voice.detail = ""
	voice.last_decode_ms = -1
	events.clear()
	var audio := AudioStreamWAV.load_from_file(path)
	if audio == null or audio.mix_rate != 16000 or audio.stereo or audio.format != AudioStreamWAV.FORMAT_16_BITS:
		printerr("Le fichier doit être au format PCM mono 16 kHz, 16 bits. ", key)
		return false
	var samples := audio.data
	samples.resize((ceili(samples.size()/1280.)+10)*1280)
	for start in range(0,samples.size(),1280):
		var pcm := samples.slice(start,start+1280)
		var energy := 0.
		for i in range(0,1280,2): energy+=pow(pcm.decode_s16(i)/32768.,2.)
		voice._recognition_audio(pcm,sqrt(energy/640.))
	while not voice._pending.is_empty(): await process_frame
	print(expected, "\t", events, "\t", key, "\t", voice.detail, "\t", voice.last_decode_ms)
	if expected < 0:
		witnesses += 1
		rejected += int(events.is_empty())
	else:
		commands += 1
		correct += int(events == [expected])
	return true
