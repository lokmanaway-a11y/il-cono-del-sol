extends SceneTree
# godot --headless --script tools/bake_impacts.gd
# Courtes attaques PCM, sans ouvrir de décodeur Vorbis sur le premier tir.
# Les sons longs et les boucles conservent leur diffusion d’origine.
const NAMES = [
	"tusk_armement","tusk_tir","tusk_contact","contact_1","contact_2","effacement",
	"phase_jump_4","zap_1","space_trash_1","phase_jump_1","phaser_down_3","low_down",
	"phaser_up_2","metal_latch","phaser_down_1","draw_knife_2","power_up_5","power_up_9",
	"space_trash_4","zap_2","bong_001","knife_slice","chop","book_close","metal_click",
	"renversement","ancrage","apparition","parkour_propulsion","rika_eveil","rika_griffe",
	"rika_impact","direct_1","direct_2","direct_3","sort_impact","rasengan_contact",
	"hiraishin_depart","hiraishin_arrivee","paume_contact","poing_charge","cloth_1"
]

func _initialize():
	var bank=Resource.new()
	var clips={}
	var rate=int(AudioServer.get_mix_rate())
	for key in NAMES:
		var audio=load("res://art/audio/"+key+".ogg") as AudioStreamOggVorbis
		if audio==null:
			quit(1)
			return
		if audio.loop or audio.get_length()>3.:continue
		var playback=audio.instantiate_playback()
		playback.start()
		var frames=playback.mix_audio(1.,roundi(rate*audio.get_length()))
		playback.stop()
		if frames.is_empty():
			quit(2)
			return
		var stereo=false
		for sample in frames:
			if sample.x!=sample.y:
				stereo=true
				break
		var stride=4 if stereo else 2
		var data=PackedByteArray()
		data.resize(frames.size()*stride)
		for i in frames.size():
			var frame=frames[i]*32768.
			data.encode_s16(i*stride,clampi(roundi(frame.x),-32768,32767))
			if stereo:data.encode_s16(i*stride+2,clampi(roundi(frame.y),-32768,32767))
		var wave=AudioStreamWAV.new()
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate=rate
		wave.stereo=stereo
		wave.data=data
		clips[key]=wave
	bank.set_meta("clips",clips)
	print(clips.size()," bruitages à ",rate," Hz")
	quit(ResourceSaver.save(bank,"res://art/sons_brefs.res",ResourceSaver.FLAG_COMPRESS))
