extends SceneTree
# Lit à cadence réelle des trames PCM produites par la capture. L'horloge
# commence à la dernière trame parlée selon le détecteur, avant le silence.
const Voice = preload("res://voice/voice.gd")
var voice:Node
var heard: Array=[]
var last_speech:=0
var result_time:=0

func _initialize():
	run.call_deferred()

func run():
	var source=OS.get_environment("ICS_VOICE_CASES")
	if not FileAccess.file_exists(source):
		printerr("Définir ICS_VOICE_CASES sur le manifeste des incantations.")
		quit(2)
		return
	var clips=JSON.parse_string(FileAccess.get_file_as_string(source))
	if not clips is Array or clips.is_empty():
		quit(2)
		return
	voice=Voice.new()
	root.add_child(voice)
	voice.configure(range(voice.WORDS.size()),"Default",.65,false,false,true,0.)
	voice.recognized.connect(func(id,_word):
		heard.append(id)
		result_time=Time.get_ticks_msec())
	var limit=Time.get_ticks_msec()+20000
	while voice._worker_port==0 and Time.get_ticks_msec()<limit:await process_frame
	if not voice._worker_port:
		quit(2)
		return
	var errors:=0
	for run_index in 3:
		for clip in clips:
			voice._reset_recognition()
			voice._ambient.clear()
			voice._ambient_floor=Voice.DEFAULT_NOISE_FLOOR
			heard.clear()
			result_time=0
			last_speech=0
			var path:String=clip[0]
			if not path.is_absolute_path():path=source.get_base_dir().path_join(path)
			var audio=AudioStreamWAV.load_from_file(path)
			if not audio or audio.mix_rate!=16000 or audio.stereo or audio.format!=AudioStreamWAV.FORMAT_16_BITS:
				printerr("WAV attendu en PCM mono 16 kHz 16 bits.")
				voice.free()
				quit(2)
				return
			var data=audio.data
			data.resize((ceili(data.size()/1280.)+10)*1280)
			var start=Time.get_ticks_msec()
			for offset in range(0,data.size(),1280):
				while Time.get_ticks_msec()<start+offset/32.:await process_frame
				var block=data.slice(offset,offset+1280)
				var power:=0.
				for i in range(0,1280,2):power+=pow(block.decode_s16(i)/32768.,2.)
				voice._recognition_audio(block,sqrt(power/640.))
				if voice._utterance>=0 and voice._quiet_frames==0:last_speech=Time.get_ticks_msec()
			while not voice._pending.is_empty():await process_frame
			var ok=heard==[int(clip[1])] and last_speech>0
			print("DELAI\t",run_index,"\t",clip[2],"\t",heard,"\t",result_time-last_speech if ok else -1)
			if not ok:errors+=1
	voice.free()
	quit(int(errors>0))
