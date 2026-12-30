extends SceneTree
# Fichiers mono PCM 16 bits / 16 kHz. Mesure la segmentation et le décodage
# sans temporisation du mixeur. La latence en jeu se mesure séparément.
const SYNTHETIC_WITNESSES := 52
var voice
var recognized=[]
var wrong:=0
var miss:=0
var false_hits:=0
var seen:=0
var voice_dir=OS.get_environment("ICS_FIXTURES")
func _initialize():run.call_deferred()

func run():
	if voice_dir.is_empty():
		printerr("ICS_FIXTURES doit désigner le dossier des fichiers WAV.")
		quit(2)
		return
	voice=preload("res://voice/voice.gd").new()
	root.add_child(voice)
	voice.configure(range(voice.WORDS.size()),"Default",.65,false,false,true,0.)
	voice.recognized.connect(func(id,_text):recognized.append(id))
	var until=Time.get_ticks_msec()+15000
	while not voice._worker_port and Time.get_ticks_msec()<until:await process_frame
	if not voice._worker_port:
		printerr(voice.status)
		quit(2)
		return
	for who in ["siwis","tom"]:
		for i in voice.WORDS.size() + SYNTHETIC_WITNESSES:
			await check(voice_dir.path_join("fixtures/%s/%d.wav"%[who,i]),i if i<voice.WORDS.size() else -1)
	print("Synthèse · ",seen-miss-wrong," / ",seen," commandes · ",wrong," confusions · ",false_hits,
		" / ",2*SYNTHETIC_WITNESSES," témoins déclenchés")
	var faults=wrong+miss+false_hits
	wrong=0
	miss=0
	false_hits=0
	seen=0
	for file in DirAccess.get_files_at(voice_dir.path_join("humans")):
		if file.ends_with(".wav"):
			var id=-1
			for i in voice.WORDS.size():
				if file.get_basename().left(-1)==voice.WORDS[i].to_lower():id=i
			await check(voice_dir.path_join("humans/"+file),id)
	print("Voix humaines · ",seen-miss-wrong," / ",seen," commandes · ",wrong," confusions · ",false_hits," faux positifs")
	quit(1 if wrong+miss+false_hits+faults else 0)

func check(path:String,expected:int):
	voice._reset_recognition()
	voice.detail=""
	recognized.clear()
	var audio=AudioStreamWAV.load_from_file(path)
	if audio==null or audio.mix_rate!=16000 or audio.stereo:
		printerr("Format incorrect ",path)
		quit(2)
		return
	var samples=audio.data
	samples.resize((ceili(samples.size()/1280.)+10)*1280)
	for start in range(0,samples.size(),1280):
		var pcm=samples.slice(start,start+1280)
		var energy=0.
		for i in range(0,1280,2):energy+=pow(pcm.decode_s16(i)/32768.,2.)
		voice._recognition_audio(pcm,sqrt(energy/640.))
	while not voice._pending.is_empty():await process_frame
	if expected>=0:seen+=1
	if expected<0 and recognized.is_empty():return
	if expected>=0 and recognized==[expected]:return
	if expected<0:false_hits+=1
	elif recognized.is_empty():miss+=1
	else:wrong+=1
	print(path," attendu ",expected," reçu ",recognized," ",voice.detail)
