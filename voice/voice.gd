extends Node

signal recognized(spell: int, word: String)
signal packet(bytes: PackedByteArray)
signal feedback(message: String)

const Codec = preload("res://voice/adpcm.gd")
const Incantations = preload("res://voice/incantations.gd")
const WORDS = Incantations.WORDS
const MODEL := "tinyasr-fr"
const FRAME_MS := 40
const MIN_SEND_INTERVAL_US := 22000
const PRE_ROLL_FRAMES := 4
# Une courte pause entre deux groupes de mots reste dans la même incantation.
const VAD_TRAILING_FRAMES := 8
const PREVIEW_FRAMES := 5
const MANUAL_PREVIEW_INTERVAL_MS := 6 * FRAME_MS
const MAX_UTTERANCE_FRAMES := 93
const RECOGNITION_TIMEOUT_MS := 2500
const RETRY_MAX_PCM_BYTES := 2 * Codec.RATE * 2
const RETRY_MIN_REMAINING_MS := 500
const RETRY_LEVEL_WINDOW := Codec.FRAME >> 1
const TUSK_RETRY_MAX_PCM_BYTES := Codec.RATE * 2
const TUSK_RETRY_RATES := [0.76, 0.90, 0.68]
const SAME_WORD_INTERVAL_MS := 650
const DEFAULT_NOISE_FLOOR := 0.0007
const MIC_CHECK_INTERVAL_MS := 500
const MIC_SIGNAL_TIMEOUT_MS := 1600
const MIC_REOPEN_DELAY_MS := 150

class ChatPeer:
	var player: AudioStreamPlayer3D
	var stream: AudioStreamGeneratorPlayback
	var frames: Dictionary = {}
	var sequence := -1
	var priming_until := 0
	var next_frame := 0
	var last_arrival := 0

var level := 0.0
var meter_peak := 0.0
var status := "Micro inactif"
var mic_detail := "Choisissez une entrée et parlez pour vérifier son niveau."
var detail := ""

var _kit: Array = []
var _device := "Default"
var _preferred_device := "Default"
var _sensitivity := 0.65
var _auto_listen := false
var _chat_enabled := false
var _transmit := true
var _recognition_enabled := false
var _model_needed := false
var _volume := 1.0
var _held := false
var _mic_bus := ""
var _capture: AudioEffectCapture
var _suspended_capture: AudioEffectCapture
var _microphone: AudioStreamPlayer
var _capture_started := 0
var _capture_last_frames := 0
var _capture_last_signal := 0
var _mic_next_check := 0
var _capture_restart_at := 0
var _samples := PackedByteArray()
var _sample_index := 0
var _sample_phase := 0.0
var _sample_area := 0.0
var _source_ratio := 1.0
var _previous_sample := 0.0
var _high_pass := 0.0
var _energy := 0.0
var _peak := 0.0
var _noise_floor := DEFAULT_NOISE_FLOOR
var _calibration: Array[float] = []
var _calibration_until := 0
var _notice := ""
var _notice_until := 0
var _ambient: Array[float] = []
var _ambient_tick := 0
var _ambient_floor := DEFAULT_NOISE_FLOOR
var _manual_signal := 0.0

var _chat_sequence := 0
var _chat_tail := 0
var _chat_outbox: Array[PackedByteArray] = []
var _last_chat_sent := -MIN_SEND_INTERVAL_US
var _peers: Dictionary = {}
var _positions: Dictionary = {}
var _muted: Dictionary = {}
var _silence := PackedVector2Array()

var _browser
var _worker: PacketPeerUDP
var _worker_port := 0
var _worker_context := false
var _preview := -1
var _last_manual_preview_ms := -MANUAL_PREVIEW_INTERVAL_MS
var _worker_pid := -1
var _worker_started := 0
var _worker_last_seen := 0
var _worker_last_ping := 0
var _worker_problem := ""
var _worker_candidates: Array[Dictionary] = []
var _worker_next := 0
var _worker_restarted := false
var _recognition_preroll: Array[PackedByteArray] = []
var _pending: Dictionary = {}
var _last_spell_at: Dictionary[int, int] = {}
var last_decode_ms := 0
var _serial := 0
var _utterance := -1
var _voiced_frames := 0
var _utterance_frames := 0
var _quiet_frames := 0
var _pause_min_rms := 0.0
var _wait_for_quiet := false
var _vad_gate := 0.0
var _utterance_peak_rms := 0.0
var _onset_frames := 0
var _utterance_pcm := PackedByteArray()

func _ready() -> void:
	if OS.has_feature("web"):_browser=JavaScriptBridge.get_interface("kasumi")
	_samples.resize(Codec.FRAME * 2)
	_silence.resize(Codec.FRAME)

func configure(kit: Array, device: String, sensitivity: float, auto_listen: bool,
		chat_enabled: bool, recognition_enabled: bool, volume: float, preheat := false) -> void:
	_preferred_device = device
	var selected_device := device if device in AudioServer.get_input_device_list() else "Default"
	if _device != selected_device:
		_select_device(selected_device)
	if _kit != kit or _auto_listen != auto_listen or _recognition_enabled != recognition_enabled:
		_reset_recognition()
	_kit = kit.duplicate()
	_sensitivity = clampf(sensitivity, 0.0, 1.0)
	_auto_listen = auto_listen
	_volume = clampf(volume, 0.0, 1.0)
	if _chat_enabled and not chat_enabled:
		_stop_chat()
	_chat_enabled = chat_enabled
	for peer: ChatPeer in _peers.values():
		peer.player.volume_db = _playback_db()
	_recognition_enabled = recognition_enabled
	if not recognition_enabled:
		_held = false
	# Charger les poids pendant le choix des pouvoirs, sans ouvrir l’entrée audio.
	if OS.has_feature("web"):
		_browser.listen(recognition_enabled and (_auto_listen or _held),not recognition_enabled)
	var needed := (recognition_enabled or preheat) and not OS.has_feature("web")
	if _model_needed != needed:
		_model_needed = needed
		if needed: _start_worker()
		else: _stop_worker()
	_refresh_capture()
	_update_status(Time.get_ticks_msec())

func calibrate() -> void:
	_reset_recognition()
	_chat_outbox.clear()
	_chat_tail = 0
	_calibration.clear()
	_calibration_until = Time.get_ticks_msec() + 1400
	_refresh_capture()
	_update_status(Time.get_ticks_msec())

func cancel_calibration() -> void:
	_calibration_until = 0
	_calibration.clear()
	_notice_until = 0
	_refresh_capture()

func hold(pressed: bool) -> void:
	if pressed == _held:
		return
	if OS.has_feature("web"):
		_held=pressed
		if _recognition_enabled and not _auto_listen:_browser.listen(pressed,false)
		return
	if not pressed and _recognition_enabled and not _auto_listen and _capture != null:
		_process_capture()
		if _utterance >= 0 and _sample_index > 0:
			var partial := _samples.slice(0, _sample_index * 2)
			partial.resize(Codec.FRAME * 2)
			_send_recognition_frame(partial)
	_held = pressed
	if _recognition_enabled and not _auto_listen:
		if pressed:
			_clear_preroll()
			_wait_for_quiet = false
			_onset_frames = 0
			_manual_signal = 0.0
		else:
			var no_signal := _utterance < 0 and _manual_signal < _current_gate()
			var too_short := _utterance < 0 and _onset_frames > 0
			_finish_utterance()
			_clear_preroll()
			if no_signal:
				_report("Signal trop faible. Rapprochez le micro ou augmentez son volume.")
			elif too_short:
				_report("Son trop bref. Prononcez le nom complet du sort.")
	_refresh_capture()
	_update_status(Time.get_ticks_msec())

func set_transmit(on: bool) -> void:
	_transmit = on
	if not on:
		_chat_outbox.clear()
		_chat_tail = 0
	_refresh_capture()
	_update_status(Time.get_ticks_msec())

func receive(id: int, bytes: PackedByteArray) -> void:
	if not _chat_enabled or _muted.has(id) or not _positions.has(id) or not Codec.valid(bytes):
		return
	var peer: ChatPeer = _peers.get(id)
	if peer == null:
		peer = _make_peer(_positions[id])
		_peers[id] = peer
	var now := Time.get_ticks_msec()
	var sequence := bytes.decode_u16(1)
	if peer.sequence < 0 or now - peer.last_arrival > 210:
		_prime(peer, sequence, now)
	var offset := posmod(sequence - peer.sequence + 32768, 65536) - 32768
	if offset < -4 or (offset < 0 and peer.priming_until == 0) or peer.frames.has(sequence):
		return
	if offset > 8:
		_prime(peer, sequence, now)
	elif offset < 0:
		peer.sequence = sequence
	peer.frames[sequence] = bytes
	peer.last_arrival = now

func locate(id: int, pos: Vector3) -> void:
	_positions[id] = pos
	var peer: ChatPeer = _peers.get(id)
	if peer != null:
		peer.player.position = pos

func mute(id: int, muted: bool) -> void:
	if muted:
		_muted[id] = true
		_drop_peer(id)
	else:
		_muted.erase(id)

func clear_peers() -> void:
	_stop_chat()
	_positions.clear()
	_muted.clear()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if OS.has_feature("web") and _recognition_enabled:
		var spoken=str(_browser.take())
		if spoken!="":_identify(spoken,now)
	_poll_worker(now)
	if _capture_restart_at > 0 and now >= _capture_restart_at:
		_capture_restart_at = 0
		_refresh_capture()
	if _capture != null:
		_process_capture()
		if now >= _mic_next_check:
			_check_microphone(now)
	if _calibration_until > 0 and now >= _calibration_until:
		_finish_calibration(now)
	_expire_recognition(now)
	_send_chat()
	_play_chat(now)
	_update_status(now)

func _exit_tree() -> void:
	_stop_capture()
	_stop_worker()

func _refresh_capture() -> void:
	var needed := (_chat_enabled and _transmit) or _calibration_until > 0 or (not OS.has_feature("web") and
		_recognition_enabled and (_auto_listen or _held))
	if needed and _capture == null and is_inside_tree():
		if _suspended_capture != null:
			_capture = _suspended_capture
			_suspended_capture = null
			_reset_capture_reading()
		elif _capture_restart_at == 0:
			_start_capture()
	elif not needed and _capture != null:
		# Deux écrans peuvent couper puis rouvrir l’écoute au cours de la même frame.
		_suspended_capture = _capture
		_capture = null
		_reset_capture_reading()
		_close_suspended_capture.call_deferred()

func _close_suspended_capture() -> void:
	if _suspended_capture != null:
		_stop_capture()

func _select_device(selected: String) -> void:
	_device = selected
	_noise_floor = DEFAULT_NOISE_FLOOR
	_ambient_floor = DEFAULT_NOISE_FLOOR
	_ambient.clear()
	_reset_recognition()
	if _capture != null or _suspended_capture != null:
		_stop_capture()
		_refresh_capture()

var _direct: PacketPeerUDP
var _direct_pid := -1

func _stop_direct() -> void:
	if _direct_pid>0 and OS.is_process_running(_direct_pid):
		OS.kill(_direct_pid)
	_direct_pid=-1
	if _direct:
		_direct.close()
		_direct=null

func _start_capture() -> void:
	# Capturer directement à 16 kHz, indépendamment du mixeur de sortie.
	var path=OS.get_executable_path().get_base_dir().path_join("voice_runtime/sol-voice/sol-mic.exe")
	if OS.get_name()=="Windows" and FileAccess.file_exists(path):
		_direct=PacketPeerUDP.new()
		if _direct.bind(0,"127.0.0.1",131072)==OK:
			_direct_pid=OS.create_process(path,[str(OS.get_process_id()),str(_direct.get_local_port()),_device],false)
			if _direct_pid>0:
				_capture=AudioEffectCapture.new()
				_reset_capture_reading()
				return
		_stop_direct()
	_start_godot_input()

func _start_godot_input() -> void:
	if AudioServer.input_device != _device:
		AudioServer.input_device = _device
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	_mic_bus = "Micro %s" % get_instance_id()
	AudioServer.set_bus_name(index, _mic_bus)
	# Capture avant le volume du bus. Aucun retour micro vers les haut-parleurs.
	AudioServer.set_bus_mute(index, true)
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 0.90
	AudioServer.add_bus_effect(index, _capture)
	_microphone = AudioStreamPlayer.new()
	_microphone.stream = AudioStreamMicrophone.new()
	_microphone.bus = _mic_bus
	add_child(_microphone)
	_source_ratio = Codec.RATE / AudioServer.get_mix_rate()
	_reset_capture_reading()
	_microphone.play()

func _stop_capture() -> void:
	_stop_direct()
	if is_instance_valid(_microphone):
		# L’ancien flux ferme l’entrée du pilote pendant le mixage suivant.
		_capture_restart_at = Time.get_ticks_msec() + MIC_REOPEN_DELAY_MS
		_microphone.stop()
		_microphone.queue_free()
		_microphone = null
	if not _mic_bus.is_empty():
		var index := AudioServer.get_bus_index(_mic_bus)
		if index >= 0:
			AudioServer.remove_bus(index)
		_mic_bus = ""
	_capture = null
	_suspended_capture = null
	_reset_capture_reading()

func _reset_capture_reading() -> void:
	_reset_sampler()
	level = 0.0
	meter_peak = 0.0
	_capture_started = Time.get_ticks_msec()
	_capture_last_frames = 0
	_capture_last_signal = 0
	_mic_next_check = _capture_started + MIC_CHECK_INTERVAL_MS
	if _capture != null:
		_capture.clear_buffer()
		mic_detail = "Ouverture du micro…"
	else:
		mic_detail = "Micro fermé. Activez l’écoute ou le calibrage pour le tester."

func _reset_sampler() -> void:
	_sample_index = 0
	_sample_phase = 0.0
	_sample_area = 0.0
	_previous_sample = 0.0
	_high_pass = 0.0
	_energy = 0.0
	_peak = 0.0

func _process_capture() -> void:
	if _direct:
		var now=Time.get_ticks_msec()
		while _direct.get_available_packet_count()>0:
			var pcm=_direct.get_packet()
			if pcm.size()!=1280:continue
			_capture_last_frames=now
			for i in range(0,1280,2):
				_append_sample(pcm.decode_s16(i)/32768.)
		if not OS.is_process_running(_direct_pid) or now-maxi(_capture_started,_capture_last_frames)>(2200 if _capture_last_frames else 5500):
			_stop_direct()
			_reset_recognition()
			_start_godot_input()
		return
	var available := _capture.get_frames_available()
	if available == 0:
		return
	_capture_last_frames = Time.get_ticks_msec()
	var frames := _capture.get_buffer(available)
	var left_energy := 0.0
	var right_energy := 0.0
	var mixed_energy := 0.0
	for frame: Vector2 in frames:
		left_energy += frame.x * frame.x
		right_energy += frame.y * frame.y
		var mixed := (frame.x + frame.y) * 0.5
		mixed_energy += mixed * mixed
	# Certaines entrées utilisent un seul canal ou une paire en opposition de phase.
	var channel := Vector2(0.5, 0.5)
	if mixed_energy < maxf(left_energy, right_energy) * 0.30:
		channel = Vector2(1.0, 0.0) if left_energy >= right_energy else Vector2(0.0, 1.0)
	for frame: Vector2 in frames:
		_resample(frame.dot(channel))

# Un joueur qui cesse de parler ne doit pas voir une alerte en plein combat.
func input_warning() -> bool:
	return _capture != null and (_device != _preferred_device or
		Time.get_ticks_msec() - maxi(_capture_last_frames, _capture_started) >= MIC_SIGNAL_TIMEOUT_MS or
		(_capture_last_signal == 0 and Time.get_ticks_msec() - _capture_started >= 3600))

func _check_microphone(now: int) -> void:
	_mic_next_check = now + MIC_CHECK_INTERVAL_MS
	var devices := AudioServer.get_input_device_list()
	var selected := _preferred_device if _preferred_device in devices else "Default"
	if selected != _device:
		_select_device(selected)
		return
	if now - maxi(_capture_last_frames, _capture_started) >= MIC_SIGNAL_TIMEOUT_MS:
		level = 0.0
		meter_peak = 0.0
		mic_detail = "Aucune donnée du micro. Vérifiez le périphérique et les autorisations du système."
	elif now - maxi(_capture_last_signal, _capture_started) >= MIC_SIGNAL_TIMEOUT_MS:
		mic_detail = "Aucun signal. Parlez puis vérifiez l’entrée, son volume et les autorisations micro si la jauge reste vide."
	elif _capture_last_signal > 0:
		if level > 0.004 and level < _current_gate() * 12.0 and detail.is_empty():
			mic_detail = "Le micro capte un signal faible. Parlez près du micro ou augmentez son volume."
		else:
			mic_detail = "Signal reçu · Windows direct" if _direct else "Signal reçu · Godot"
	else:
		mic_detail = "Ouverture du micro…"
	if OS.get_name() == "Windows" and mic_detail.begins_with("Aucun"):
		mic_detail += " Sous Windows, autorisez l’accès au micro pour les applications de bureau."
	if _device != _preferred_device:
		mic_detail = "Entrée sélectionnée introuvable. Entrée par défaut utilisée. " + mic_detail

func _resample(sample: float) -> void:
	# Moyenne pondérée avant décimation. La phase est conservée entre lectures.
	var remaining := _source_ratio
	while remaining > 0.000001:
		var portion := minf(1.0 - _sample_phase, remaining)
		_sample_area += sample * portion
		_sample_phase += portion
		remaining -= portion
		if _sample_phase >= 0.999999:
			_append_sample(_sample_area)
			_sample_phase = 0.0
			_sample_area = 0.0

func _append_sample(sample: float) -> void:
	_high_pass = 0.98 * (_high_pass + sample - _previous_sample)
	_previous_sample = sample
	var filtered := clampf(_high_pass, -1.0, 1.0)
	_samples.encode_s16(_sample_index * 2, clampi(roundi(filtered * 32768.0), -32768, 32767))
	_energy += filtered * filtered
	_peak = maxf(_peak, absf(filtered))
	_sample_index += 1
	if _sample_index == Codec.FRAME:
		meter_peak = maxf(_peak, meter_peak * 0.83)
		_on_audio(_samples, sqrt(_energy / Codec.FRAME))
		_sample_index = 0
		_energy = 0.0
		_peak = 0.0

func _on_audio(pcm: PackedByteArray, rms: float) -> void:
	level = clampf(maxf(rms * 12.0, level * 0.83), 0.0, 1.0)
	if rms >= 0.0003:
		_capture_last_signal = Time.get_ticks_msec()
	if _calibration_until > 0:
		_calibration.append(rms)
		return
	if _chat_enabled and _transmit:
		var chat_threshold := maxf(0.009, _noise_floor * 2.2)
		if rms >= chat_threshold:
			_chat_tail = 6
		if _chat_tail > 0:
			if _chat_outbox.size() >= 3:
				_chat_outbox.pop_front()
			_chat_outbox.append(Codec.encode(pcm, _chat_sequence))
			_chat_sequence = (_chat_sequence + 1) & 65535
			_chat_tail -= 1
	if not OS.has_feature("web") and (_recognition_enabled and (_auto_listen or _held)):
		_recognition_audio(pcm, rms)
	elif _utterance < 0:
		_observe_ambient(rms)

func _finish_calibration(now: int) -> void:
	_calibration_until = 0
	if _calibration.size() >= 10:
		_calibration.sort()
		var ambient := _calibration[int((_calibration.size() - 1) * 0.7)]
		if _calibration.back() > 0.00001:
			_noise_floor = maxf(0.0003, ambient)
			_ambient_floor = _noise_floor
			_ambient.clear()
			_notice = "Calibrage terminé" if _noise_floor < 0.09 else "Bruit ambiant élevé"
		else:
			_notice = "Micro sans signal"
	else:
		_notice = "Micro indisponible"
	_notice_until = now + 2500
	_refresh_capture()

func _current_gate() -> float:
	var sensitivity_floor := lerpf(0.0007, 0.012, (1.0 - _sensitivity) ** 2.9)
	# Un micro propre à faible gain peut rester sous le seuil absolu pendant
	# les premières syllabes. La marge de bruit reste prioritaire.
	var quiet_input := 1.0 - smoothstep(0.00018, 0.00053, _ambient_floor)
	sensitivity_floor *= 1.0 - 0.66 * quiet_input * smoothstep(0.3,0.65,_sensitivity)
	return maxf(sensitivity_floor, _ambient_floor * lerpf(2.9, 1.55, _sensitivity))

func _observe_ambient(rms: float) -> void:
	_ambient.append(rms)
	if _ambient.size() > 20:
		_ambient.pop_front()
	_ambient_tick = (_ambient_tick + 1) & 3
	if _ambient.size() == 4 and _ambient.max() < 0.00035 and _ambient_floor <= DEFAULT_NOISE_FLOOR:
		_ambient_floor = maxf(0.00015, _ambient.max())
	if _ambient.size() < 12 or _ambient_tick != 0:
		return
	var history := _ambient.duplicate()
	history.sort()
	# A low percentile keeps brief syllables and keyboard clicks out of the noise estimate.
	var ambient := clampf(history[history.size() >> 2], 0.00015, 0.2)
	_ambient_floor = lerpf(_ambient_floor, ambient, 0.5)

func _clear_preroll() -> void:
	_recognition_preroll.clear()

# Un souffle déjà présent à l'ouverture du micro peut franchir le seuil
# avant toute mesure du bruit ambiant, puis empêcher la fin du premier mot.
# N'apprendre que les faibles niveaux stationnaires, jamais les pics de voix.
var _initial_min := 0.0
var _initial_max := 0.0

func _recognition_audio(pcm: PackedByteArray, rms: float) -> void:
	_manual_signal = maxf(_manual_signal, rms)
	var gate := _current_gate() if _utterance < 0 else _vad_gate
	var quiet_gate := maxf(gate * 0.38, _ambient_floor * 1.23)
	if _utterance >= 0:
		# Après une pause, une consonne douce (le « c » de « céleste »)
		# peut reprendre sous le seuil relatif de la première voyelle.
		# Exiger aussi une remontée franche au-dessus du bruit de la pause.
		var resuming := _quiet_frames >= PREVIEW_FRAMES and rms > maxf(_pause_min_rms, _ambient_floor) * 2.6
		quiet_gate = maxf(quiet_gate, _utterance_peak_rms * (0.045 if resuming else 0.09))
	if _wait_for_quiet:
		_observe_ambient(rms)
		# Steady background becomes the new baseline after a long rejected signal.
		_quiet_frames = _quiet_frames + 1 if rms < maxf(quiet_gate, _ambient_floor * 1.35) else 0
		if _quiet_frames >= VAD_TRAILING_FRAMES:
			_wait_for_quiet = false
		return
	if _utterance < 0:
		# Deux trames consécutives, même pour les micros à gain automatique.
		_onset_frames = _onset_frames + 1 if rms >= gate * (1.0 if _onset_frames == 0 else .72) else 0
		if _onset_frames < 2:
			if _onset_frames == 0:
				_observe_ambient(rms)
			_recognition_preroll.append(pcm.duplicate())
			if _recognition_preroll.size() > PRE_ROLL_FRAMES:
				_recognition_preroll.pop_front()
			return
		_serial = (_serial + 1) & 0x7fffffff
		_utterance = _serial
		_voiced_frames = 1
		_utterance_frames = 0
		_initial_min = rms
		_initial_max = rms
		_quiet_frames = 0
		_vad_gate = gate
		_utterance_peak_rms = rms
		_utterance_pcm.clear()
		for earlier: PackedByteArray in _recognition_preroll:
			_utterance_pcm.append_array(earlier)
		_clear_preroll()
	_send_recognition_frame(pcm)
	_utterance_peak_rms = maxf(_utterance_peak_rms, rms)
	_utterance_frames += 1
	if _utterance_frames <= 9:
		_initial_min = minf(_initial_min, rms)
		_initial_max = maxf(_initial_max, rms)
		if _utterance_frames == 9 and _initial_max < 0.018 and _initial_max < _initial_min * 1.24:
			_ambient_floor = (_initial_max + _initial_min) * 0.5
			_ambient.clear()
			_utterance = -1
			_onset_frames = 0
			_utterance_pcm.clear()
			return
	if rms >= quiet_gate:
		_cancel_preview()
		_voiced_frames += 1
		_quiet_frames = 0
	else:
		_pause_min_rms = rms if _quiet_frames == 0 else minf(_pause_min_rms, rms)
		_quiet_frames += 1
	if _utterance_frames >= MAX_UTTERANCE_FRAMES:
		_cancel_preview()
		_wait_for_quiet = true
		_utterance = -1
		_utterance_pcm.clear()
		_onset_frames = 0
		_report("Signal continu")
	elif _quiet_frames >= VAD_TRAILING_FRAMES:
		_finish_utterance()
	elif _worker_port > 0 and _voiced_frames >= 3:
		if _quiet_frames == PREVIEW_FRAMES:
			_predecode()
		elif _quiet_frames == 1 and _held and not _auto_listen and _voiced_frames >= 8:
			# Pendant V, commencer dès la première pause nette. La réponse
			# reste provisoire jusqu'au relâchement ou à la fin de parole.
			# Borner le travail si plusieurs syllabes sont séparées.
			var now := Time.get_ticks_msec()
			if _pending.is_empty() and now - _last_manual_preview_ms >= MANUAL_PREVIEW_INTERVAL_MS:
				_last_manual_preview_ms = now
				# Deux trames en tout, comme un relâchement bref, pour
				# éviter de faire décoder 320 ms de silence artificiel.
				_predecode(2)

# Lancer l’inférence pendant la fin du silence. Aucun résultat n’est émis
# avant la fin d’énoncé. « Répulsion … céleste » garde ainsi son suffixe.
func _predecode(trailing_frames: int = VAD_TRAILING_FRAMES) -> void:
	if not _pending.is_empty():
		return
	_serial = (_serial + 1) & 0x7fffffff
	_preview = _serial
	var clip := _utterance_pcm.duplicate()
	clip.resize(clip.size() + (trailing_frames - _quiet_frames) * Codec.FRAME * 2)
	_pending[_preview] = {"expires": Time.get_ticks_msec() + RECOGNITION_TIMEOUT_MS, "pcm": clip}
	_dispatch(_preview)

func _cancel_preview() -> void:
	if _preview >= 0:
		_pending.erase(_preview)
		_preview = -1

func _send_recognition_frame(pcm: PackedByteArray) -> void:
	_utterance_pcm.append_array(pcm)

func _finish_utterance() -> void:
	if _utterance < 0:
		return
	var serial := _utterance
	_utterance = -1
	_onset_frames = 0
	var pcm := _utterance_pcm
	_utterance_pcm = PackedByteArray()
	if _voiced_frames < 3 or _worker == null:
		_cancel_preview()
		return
	var candidate := _preview
	_preview = -1
	if _pending.has(candidate):
		var now := Time.get_ticks_msec()
		var attempt: Dictionary = _pending[candidate]
		attempt.pcm = pcm
		attempt.expires = now + RECOGNITION_TIMEOUT_MS
		if attempt.has("answer"):
			_handle_recognition(attempt.answer, now)
		return
	# Conserver brièvement la première incantation pendant le chargement du modèle.
	_pending[serial] = {"expires": Time.get_ticks_msec() + RECOGNITION_TIMEOUT_MS, "pcm": pcm}
	if _worker_port > 0:
		_dispatch(serial)

func _dispatch(serial: int) -> void:
	var pcm: PackedByteArray = _pending[serial].pcm
	for offset in range(0, pcm.size(), Codec.FRAME * 2):
		var data := PackedByteArray([65, 0, 0, 0, 0])
		data.encode_u32(1,serial)
		data.append_array(pcm.slice(offset,offset+Codec.FRAME*2))
		if _worker.put_packet(data) != OK:
			_pending.erase(serial)
			_report("Trame audio perdue")
			return
	var ending := PackedByteArray([69,0,0,0,0])
	ending.encode_u32(1,serial)
	var weight: int = _pending[serial].get("context",0)
	if _worker_context and weight>0:
		ending.append(weight)
	if _worker.put_packet(ending) != OK:
		_pending.erase(serial)
		_report("Fin de trame perdue")

func _reset_recognition() -> void:
	_preview = -1
	_pending.clear()
	_clear_preroll()
	_utterance_pcm.clear()
	_utterance = -1
	_onset_frames = 0
	_wait_for_quiet = false
	_last_spell_at.clear()

func retry_worker() -> void:
	if _model_needed and _worker == null:
		_start_worker()

func _start_worker() -> void:
	_worker_problem = ""
	_worker_candidates.clear()
	_worker_next = 0
	_worker_restarted = false
	var binary := "sol-voice/sol-voice" + (".exe" if OS.get_name()=="Windows" else "")
	for root: String in [OS.get_environment("DICTUM_VOICE_DIR"),
			OS.get_executable_path().get_base_dir().path_join("voice_runtime"),
			ProjectSettings.globalize_path("res://voice/.runtime"),
			ProjectSettings.globalize_path("user://voice_runtime")]:
		if root.is_empty():
			continue
		var path := root.path_join(binary)
		var model := root.path_join(MODEL)
		if FileAccess.file_exists(path) and FileAccess.file_exists(model.path_join("fr-de.tzf")) and FileAccess.file_exists(model.path_join("silero_vad.onnx")):
			_worker_candidates.append({"path":path,"model":model})
	if _worker_candidates.is_empty():
		_worker_problem = "tinyASR FR introuvable. Gardez voice_runtime à côté du jeu."
		return
	_launch_worker("Impossible de démarrer la reconnaissance vocale.")

func _launch_worker(failure: String) -> void:
	while _worker_next < _worker_candidates.size():
		var candidate := _worker_candidates[_worker_next]
		_worker_next += 1
		_worker = PacketPeerUDP.new()
		if _worker.bind(0, "127.0.0.1", 131072) != OK:
			_worker = null
			_worker_problem = "Connexion locale au service vocal indisponible."
			return
		var args: PackedStringArray = PackedStringArray()
		args.append_array(["--model", candidate.model, "--owner-port", str(_worker.get_local_port())])
		_worker_pid = OS.create_process(candidate.path, args, false)
		if _worker_pid > 0:
			_worker_started = Time.get_ticks_msec()
			_worker_last_ping = 0
			_worker_problem = ""
			return
		_stop_worker()
	_worker_problem = failure

func _stop_worker() -> void:
	if _worker != null:
		if _worker_port > 0:
			_worker.put_packet(PackedByteArray([88]))
		_worker.close()
		_worker = null
	if _worker_pid > 0 and OS.is_process_running(_worker_pid):
		OS.kill(_worker_pid)
	_worker_pid = -1
	_worker_port = 0

func _poll_worker(now: int) -> void:
	if _worker == null:
		return
	while _worker.get_available_packet_count() > 0:
		var data := _worker.get_packet()
		var port := _worker.get_packet_port()
		if data.size() > 1024 or _worker.get_packet_ip() != "127.0.0.1" or (
			_worker_port != 0 and port != _worker_port):
			continue
		var message: Variant = JSON.parse_string(data.get_string_from_utf8())
		if message is Dictionary and message.get("protocol") == 2:
			_worker_last_seen = now
			if message.get("kind") == "ready" and _worker_port == 0:
				_worker_port = port
				_worker_context = message.get("context",false) == true
				_worker.set_dest_address("127.0.0.1", port)
				_expire_recognition(now)
				for serial: int in _pending.keys():
					_dispatch(serial)
			elif message.get("kind") == "error":
				_worker_failed("Modèle tinyASR FR illisible. Vérifiez le dossier voice_runtime.")
				return
			elif _worker_port > 0:
				_handle_recognition(message, now)
	if not OS.is_process_running(_worker_pid):
		var code := OS.get_process_exit_code(_worker_pid)
		_worker_pid = -1
		_worker_failed("tinyASR FR arrêté (code %d)." % code)
		return
	if _worker_port == 0 and now - _worker_started > 30000:
		_worker_failed("tinyASR FR ne démarre pas (30 s).")
		return
	if _worker_port > 0 and now - _worker_last_seen > 15000:
		_worker_failed("tinyASR FR ne répond plus (15 s).")
		return
	if _worker_port > 0 and now - _worker_started > 60000:
		_worker_restarted = false
	if _worker_port > 0 and now - _worker_last_ping > 2000:
		_worker.put_packet(PackedByteArray([80]))
		_worker_last_ping = now

func _expire_recognition(now: int) -> void:
	for serial: int in _pending.keys():
		if now >= _pending[serial].expires:
			_pending.erase(serial)
			_report("Délai de reconnaissance dépassé")

func _handle_recognition(message: Dictionary, now: int) -> void:
	var serial := int(message.get("utterance", -1))
	if message.get("kind") != "transcript" or not _pending.has(serial):
		return
	var attempt: Dictionary = _pending[serial]
	if serial == _preview:
		attempt.answer = message
		return
	_pending.erase(serial)
	var expiry: int = attempt.expires
	if now >= expiry:
		return
	var raw := str(message.get("text", "")).strip_edges()
	var first_pass := not attempt.has("first_transcript")
	if first_pass and _retry_recognition(attempt, raw, now):
		return
	if raw.is_empty() and _retry_tusk(attempt, now):
		return
	last_decode_ms = now - (expiry - RECOGNITION_TIMEOUT_MS)
	if not first_pass:
		var spell := Incantations.identify(raw)
		if spell < 0 and Incantations.confirms_variant(raw, attempt.expected_spell):
			# Ces prononciations ambiguës exigent deux lectures concordantes.
			spell = attempt.expected_spell
			raw = WORDS[spell]
		if spell < 0 or (attempt.expected_spell >= 0 and spell != attempt.expected_spell):
			raw = attempt.first_transcript
	_identify(raw, now)

func _retry_recognition(attempt: Dictionary, raw: String, now: int) -> bool:
	if _worker_port == 0 or not attempt.has("pcm") or now + RETRY_MIN_REMAINING_MS >= attempt.expires:
		return false
	var pcm: PackedByteArray = attempt.pcm
	if pcm.size() > RETRY_MAX_PCM_BYTES or _kit.is_empty():
		return false
	var expected_spell := Incantations.retry_spell(raw)
	if not raw.is_empty() and (expected_spell < 0 or expected_spell not in _kit):
		return false
	# Une légère accélération peut séparer des phonèmes confondus par tinyASR,
	# sur les commandes incertaines qui restent à vérifier.
	var rate := 1.12 if raw.is_empty() else Incantations.retry_rate(raw)
	var samples := pcm
	if Incantations.clarify_consonants(raw):
		samples = _short_consonants(pcm, rate, 0)
		if samples.is_empty():return false
	elif rate != 1.0 or raw.is_empty():
		samples = _resample_retry(pcm, rate, raw.is_empty())
	_serial = (_serial + 1) & 0x7fffffff
	_pending[_serial] = {"expires": attempt.expires, "pcm": samples, "first_transcript": raw,
		"expected_spell": expected_spell,
		"context": Incantations.context_weight(raw)}
	if raw.is_empty() and Incantations.TUSK in _kit and pcm.size() <= TUSK_RETRY_MAX_PCM_BYTES:
		_pending[_serial].tusk_pcm = pcm
	_dispatch(_serial)
	return true

# Les consonnes finales très brèves ont beaucoup moins d’énergie que la
# voyelle. Compression douce uniquement sur la copie destinée au décodeur.
func _short_consonants(pcm: PackedByteArray, rate: float, tail_ms: int = 150) -> PackedByteArray:
	var peak := 0
	var count := pcm.size() >> 1
	for i in count:
		peak = maxi(peak, absi(pcm.decode_s16(i*2)))
	if peak < 600:return PackedByteArray()
	var samples := PackedByteArray()
	var length := floori((count - 1) / rate) + 1
	samples.resize((length + roundi(Codec.RATE * tail_ms / 1000.)) * 2)
	var gain := minf(24000.0, peak * 3.0) / pow(peak, .72)
	var previous := 0.0
	var left := -1
	var right := 0.0
	for i in length:
		var at := i * rate
		var index := floori(at)
		if index != left:
			var a := pcm.decode_s16(index*2)
			var b := pcm.decode_s16(mini(index+1,count-1)*2)
			previous = signi(a)*pow(absi(a),.72)
			right = signi(b)*pow(absi(b),.72)
			left = index
		samples.encode_s16(i*2,int(lerpf(previous,right,at-index)*gain))
	return samples

func _retry_tusk(attempt: Dictionary, now: int) -> bool:
	if _worker_port == 0 or not attempt.has("tusk_pcm") or now + RETRY_MIN_REMAINING_MS >= attempt.expires:
		return false
	# Une lecture ralentie préserve les consonnes finales d’un appel très court.
	# La tentative ordinaire a déjà terminé sans produire de transcription.
	var index: int = attempt.get("tusk_retry", 0)
	var pcm: PackedByteArray = attempt.tusk_pcm
	var samples := _short_consonants(pcm, TUSK_RETRY_RATES[index]) if index == 2 else _resample_retry(pcm, TUSK_RETRY_RATES[index], index == 0)
	if samples.is_empty():return false
	_serial = (_serial + 1) & 0x7fffffff
	_pending[_serial] = {"expires": attempt.expires, "pcm": samples, "first_transcript": "",
		"expected_spell": Incantations.TUSK, "context": Incantations.context_weight("")}
	if index + 1 < TUSK_RETRY_RATES.size():
		_pending[_serial].tusk_pcm = pcm
		_pending[_serial].tusk_retry = index + 1
	_dispatch(_serial)
	return true

func _resample_retry(pcm: PackedByteArray, rate: float, rebalance: bool) -> PackedByteArray:
	var source_count := pcm.size() >> 1
	var sample_count := floori((source_count - 1) / rate) + 1
	var gains := PackedFloat32Array()
	if rebalance:
		# Sur une réponse vide, rapprocher doucement les syllabes faibles des fortes.
		# Les bornes évitent d'amplifier fortement le souffle ou de saturer les pics.
		for start in range(0, source_count, RETRY_LEVEL_WINDOW):
			var energy := 0.0
			for index in range(start, mini(start + RETRY_LEVEL_WINDOW, source_count)):
				var sample := float(pcm.decode_s16(2 * index))
				energy += sample * sample
			var rms := sqrt(energy / RETRY_LEVEL_WINDOW)
			gains.append(clampf(sqrt(1200.0 / (rms + 140.0)), 0.7, 2.8))
	var samples := PackedByteArray()
	samples.resize(2 * sample_count)
	for i in sample_count:
		var position := i * rate
		var index := floori(position)
		var first := pcm.decode_s16(2 * index)
		var next := pcm.decode_s16(2 * mini(index + 1, source_count - 1))
		var sample := lerpf(first, next, position - index)
		if rebalance:
			var window := maxf(position / RETRY_LEVEL_WINDOW - 0.5, 0.0)
			var lower := mini(floori(window), gains.size() - 1)
			var upper := mini(lower + 1, gains.size() - 1)
			sample *= lerpf(gains[lower], gains[upper], window - lower)
		samples.encode_s16(2 * i, clampi(roundi(sample), -32768, 32767))
	return samples

func _identify(raw: String, now: int) -> void:
	var spell := Incantations.identify(raw)
	if spell < 0:
		_report("Sort non reconnu" if raw.is_empty() else "Entendu « %s »" % raw.left(74))
		return
	if spell not in _kit:
		_report("%s hors kit" % WORDS[spell])
		return
	detail = "« %s »   →   %s" % [raw.left(74), WORDS[spell]]
	if now - _last_spell_at.get(spell, -SAME_WORD_INTERVAL_MS) < SAME_WORD_INTERVAL_MS:
		return
	_last_spell_at[spell] = now
	recognized.emit(spell, WORDS[spell])

func _report(message: String) -> void:
	detail = message
	feedback.emit(message)

func _worker_failed(message: String) -> void:
	if not _worker_restarted:
		_worker_restarted = true
		_worker_next -= 1
	_stop_worker()
	_pending.clear()
	_launch_worker(message)

func _make_peer(pos: Vector3) -> ChatPeer:
	var peer := ChatPeer.new()
	peer.player = AudioStreamPlayer3D.new()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = Codec.RATE
	generator.buffer_length = 0.16
	peer.player.stream = generator
	peer.player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	peer.player.unit_size = 5.0
	peer.player.max_distance = 34.0
	peer.player.max_db = 0.0
	peer.player.volume_db = _playback_db()
	add_child(peer.player)
	peer.player.position = pos
	peer.player.play()
	peer.stream = peer.player.get_stream_playback() as AudioStreamGeneratorPlayback
	return peer

func _prime(peer: ChatPeer, sequence: int, now: int) -> void:
	peer.frames.clear()
	peer.sequence = sequence
	peer.priming_until = now + 65
	peer.next_frame = 0

func _play_chat(now: int) -> void:
	for id: int in _peers.keys():
		var peer: ChatPeer = _peers[id]
		if now - peer.last_arrival > 10000:
			_drop_peer(id)
			continue
		if peer.stream == null or peer.sequence < 0:
			continue
		if peer.priming_until > 0:
			if now < peer.priming_until and peer.frames.size() < 2:
				continue
			peer.priming_until = 0
			peer.next_frame = now
			if peer.frames.size() >= 2 and peer.stream.can_push_buffer(Codec.FRAME * 2):
				_push_chat_frame(peer)
		if now < peer.next_frame or not peer.stream.can_push_buffer(Codec.FRAME):
			continue
		if peer.frames.is_empty() and now - peer.last_arrival > 100:
			peer.sequence = -1
			continue
		_push_chat_frame(peer)
		peer.next_frame = maxi(peer.next_frame + FRAME_MS, now)

func _push_chat_frame(peer: ChatPeer) -> void:
	var data: PackedByteArray = peer.frames.get(peer.sequence, PackedByteArray())
	peer.frames.erase(peer.sequence)
	peer.stream.push_buffer(_silence if data.is_empty() else Codec.decode(data))
	peer.sequence = (peer.sequence + 1) & 65535

func _drop_peer(id: int) -> void:
	var peer: ChatPeer = _peers.get(id)
	if peer != null:
		peer.player.stop()
		peer.player.queue_free()
		_peers.erase(id)

func _playback_db() -> float:
	return linear_to_db(maxf(_volume, 0.0001))

func _send_chat() -> void:
	if _chat_outbox.is_empty():
		return
	var now := Time.get_ticks_usec()
	if now - _last_chat_sent >= MIN_SEND_INTERVAL_US:
		_last_chat_sent = now
		packet.emit(_chat_outbox.pop_front())

func _stop_chat() -> void:
	for id: int in _peers.keys():
		_drop_peer(id)
	_chat_outbox.clear()
	_chat_tail = 0

func _update_status(now: int) -> void:
	if OS.has_feature("web") and _recognition_enabled:
		status=str(_browser.status())
		mic_detail="Voix de Chrome · clavier disponible"
		return
	if _calibration_until > 0:
		status = "Calibrage : restez silencieux"
	elif now < _notice_until:
		status = _notice
	elif _recognition_enabled and not _worker_problem.is_empty():
		status = _worker_problem
	elif _recognition_enabled and _worker_port == 0 and _worker_problem.is_empty():
		status = "Chargement de tinyASR FR"
	elif _recognition_enabled and (_auto_listen or _held):
		if _utterance >= 0:
			status = "Parole détectée"
		elif not _pending.is_empty():
			status = "Reconnaissance du sort…"
		elif _auto_listen and _wait_for_quiet:
			status = "Signal continu. Calibrez le micro ou réduisez la sensibilité."
		else:
			status = "Écoute automatique" if _auto_listen else "Écoute des sorts"
	elif _recognition_enabled:
		status = "Prêt à incanter"
	elif _chat_enabled:
		status = "Chat vocal actif" if _transmit else "Chat en réception seule"
	else:
		status = "Micro inactif"
