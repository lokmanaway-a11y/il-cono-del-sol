extends Node

signal recognized(spell: int, word: String)
signal packet(bytes: PackedByteArray)

const Codec = preload("res://voice/adpcm.gd")
const WORDS := ["Effacement", "Paralysie", "Répulsion", "Permutation", "Retour", "Gravité",
	"Inversion", "Ancrage", "Silence", "Ricochet", "Duplication", "Compression",
	"Rupture spatiale", "Singularité", "Boucle temporelle"]
const MODEL := "vosk-model-small-fr-0.22"
const FRAME_MS := 40
const MIN_SEND_INTERVAL_US := 22000
const PRE_ROLL_FRAMES := 3
const VAD_TRAILING_FRAMES := 7
const MAX_UTTERANCE_FRAMES := 65
const RECOGNITION_TIMEOUT_MS := 2500
const SAME_WORD_INTERVAL_MS := 650

class ChatPeer:
	var player: AudioStreamPlayer3D
	var stream: AudioStreamGeneratorPlayback
	var frames: Dictionary = {}
	var sequence := -1
	var priming_until := 0
	var next_frame := 0
	var last_arrival := 0

var level := 0.0
var status := "Micro inactif"

var _kit: Array = []
var _device := "Default"
var _sensitivity := 0.65
var _auto_listen := false
var _chat_enabled := false
var _transmit := true
var _recognition_enabled := false
var _volume := 1.0
var _held := false
var _mic_bus := ""
var _capture: AudioEffectCapture
var _microphone: AudioStreamPlayer
var _samples := PackedByteArray()
var _sample_index := 0
var _sample_phase := 0.0
var _sample_area := 0.0
var _source_ratio := 1.0
var _previous_sample := 0.0
var _high_pass := 0.0
var _energy := 0.0
var _noise_floor := 0.003
var _calibration: Array[float] = []
var _calibration_until := 0
var _notice := ""
var _notice_until := 0

var _chat_sequence := 0
var _chat_tail := 0
var _chat_outbox: Array[PackedByteArray] = []
var _last_chat_sent := -MIN_SEND_INTERVAL_US
var _peers: Dictionary = {}
var _positions: Dictionary = {}
var _muted: Dictionary = {}
var _silence := PackedVector2Array()
var _pcm_silence := PackedByteArray()

var _worker: PacketPeerUDP
var _worker_port := 0
var _worker_pid := -1
var _worker_started := 0
var _worker_last_seen := 0
var _worker_last_ping := 0
var _worker_problem := ""
var _recognition_preroll: Array[PackedByteArray] = []
var _pending: Dictionary = {}
var _last_spell := -1
var _last_spell_at := 0
var _serial := 0
var _utterance := -1
var _voiced_frames := 0
var _utterance_frames := 0
var _quiet_frames := 0
var _wait_for_quiet := false

func _ready() -> void:
	_samples.resize(Codec.FRAME * 2)
	_silence.resize(Codec.FRAME)
	_pcm_silence.resize(Codec.FRAME * 2)

func configure(kit: Array, device: String, sensitivity: float, auto_listen: bool,
		chat_enabled: bool, recognition_enabled: bool, volume: float) -> void:
	var selected_device := device if device in AudioServer.get_input_device_list() else "Default"
	if _device != selected_device:
		_stop_capture()
		_device = selected_device
		_noise_floor = 0.003
		_reset_recognition()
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
	if _recognition_enabled != recognition_enabled:
		_recognition_enabled = recognition_enabled
		if recognition_enabled:
			_start_worker()
		else:
			_stop_worker()
			_held = false
	_refresh_capture()
	_update_status(Time.get_ticks_msec())

func calibrate() -> void:
	_reset_recognition()
	_calibration.clear()
	_calibration_until = Time.get_ticks_msec() + 1400
	_refresh_capture()
	_update_status(Time.get_ticks_msec())

func hold(pressed: bool) -> void:
	if pressed == _held:
		return
	if not pressed and _recognition_enabled and not _auto_listen and _capture != null:
		_process_capture()
		if _utterance >= 0 and _sample_index > 0 and _worker_port > 0:
			_worker_audio(_utterance, _samples.slice(0, _sample_index * 2))
	_held = pressed
	if _recognition_enabled and not _auto_listen:
		if pressed:
			_recognition_preroll.clear()
			_wait_for_quiet = false
		else:
			_finish_utterance()
			_recognition_preroll.clear()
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
	_poll_worker(now)
	if _capture != null:
		_process_capture()
	if _calibration_until > 0 and now >= _calibration_until:
		_finish_calibration(now)
	_send_chat()
	_play_chat(now)
	_update_status(now)

func _exit_tree() -> void:
	_stop_capture()
	_stop_worker()

func _refresh_capture() -> void:
	var needed := (_chat_enabled and _transmit) or _calibration_until > 0 or (
		_recognition_enabled and (_auto_listen or _held) and _worker != null)
	if needed and _capture == null and is_inside_tree():
		_start_capture()
	elif not needed and _capture != null:
		_stop_capture()

func _start_capture() -> void:
	AudioServer.input_device = _device
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	_mic_bus = "DICTUM Micro %s" % get_instance_id()
	AudioServer.set_bus_name(index, _mic_bus)
	# Capture avant le volume du bus. Aucun retour micro vers les haut-parleurs.
	AudioServer.set_bus_volume_db(index, -80.0)
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 0.30
	AudioServer.add_bus_effect(index, _capture)
	_microphone = AudioStreamPlayer.new()
	_microphone.stream = AudioStreamMicrophone.new()
	_microphone.bus = _mic_bus
	add_child(_microphone)
	_source_ratio = Codec.RATE / AudioServer.get_mix_rate()
	_reset_sampler()
	_microphone.play()

func _stop_capture() -> void:
	if is_instance_valid(_microphone):
		_microphone.stop()
		_microphone.queue_free()
		_microphone = null
	if not _mic_bus.is_empty():
		var index := AudioServer.get_bus_index(_mic_bus)
		if index >= 0:
			AudioServer.remove_bus(index)
		_mic_bus = ""
	_capture = null
	_reset_sampler()
	level = 0.0

func _reset_sampler() -> void:
	_sample_index = 0
	_sample_phase = 0.0
	_sample_area = 0.0
	_previous_sample = 0.0
	_high_pass = 0.0
	_energy = 0.0

func _process_capture() -> void:
	var available := _capture.get_frames_available()
	if available == 0:
		return
	var frames := _capture.get_buffer(available)
	for frame: Vector2 in frames:
		_resample((frame.x + frame.y) * 0.5)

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
	_sample_index += 1
	if _sample_index == Codec.FRAME:
		_on_audio(_samples, sqrt(_energy / Codec.FRAME))
		_sample_index = 0
		_energy = 0.0

func _on_audio(pcm: PackedByteArray, rms: float) -> void:
	level = clampf(maxf(rms * 4.0, level * 0.66), 0.0, 1.0)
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
	if _recognition_enabled and (_auto_listen or _held) and _worker_port > 0:
		_recognition_audio(pcm, rms)

func _finish_calibration(now: int) -> void:
	_calibration_until = 0
	if _calibration.size() >= 10:
		_calibration.sort()
		var ambient := _calibration[int((_calibration.size() - 1) * 0.7)]
		if _calibration.back() > 0.00001:
			_noise_floor = maxf(0.001, ambient)
			_notice = "Calibrage terminé" if _noise_floor < 0.09 else "Bruit ambiant élevé"
		else:
			_notice = "Micro sans signal"
	else:
		_notice = "Micro indisponible"
	_notice_until = now + 2500
	_refresh_capture()

func _recognition_audio(pcm: PackedByteArray, rms: float) -> void:
	var gate := clampf(maxf(lerpf(0.042, 0.005, _sensitivity),
		_noise_floor * lerpf(3.6, 1.65, _sensitivity)), 0.005, 0.32)
	if _wait_for_quiet:
		if rms < gate * 0.65:
			_quiet_frames += 1
		else:
			_quiet_frames = 0
		if _quiet_frames >= VAD_TRAILING_FRAMES:
			_wait_for_quiet = false
		return
	if _utterance < 0 and rms >= gate:
		_serial = (_serial + 1) & 0x7fffffff
		_utterance = _serial
		_voiced_frames = 0
		_utterance_frames = 0
		_quiet_frames = 0
		for earlier: PackedByteArray in _recognition_preroll:
			_worker_audio(_utterance, earlier)
		_recognition_preroll.clear()
	if _utterance >= 0:
		_worker_audio(_utterance, pcm)
		_utterance_frames += 1
		if rms >= gate * 0.65:
			_voiced_frames += 1
			_quiet_frames = 0
		else:
			_quiet_frames += 1
		if _quiet_frames >= VAD_TRAILING_FRAMES or _utterance_frames >= MAX_UTTERANCE_FRAMES:
			_wait_for_quiet = _quiet_frames < VAD_TRAILING_FRAMES
			_finish_utterance()
	else:
		_recognition_preroll.append(pcm.duplicate())
		if _recognition_preroll.size() > PRE_ROLL_FRAMES:
			_recognition_preroll.pop_front()

func _finish_utterance() -> void:
	if _utterance >= 0 and _voiced_frames >= 2 and _worker_port > 0:
		# Au relâchement, fournir le contexte final sans garder le micro ouvert.
		for _frame in maxi(0, 3 - _quiet_frames):
			_worker_audio(_utterance, _pcm_silence)
		_pending[_utterance] = Time.get_ticks_msec() + RECOGNITION_TIMEOUT_MS
		var ending := PackedByteArray([69, 0, 0, 0, 0])
		ending.encode_u32(1, _utterance)
		_worker.put_packet(ending)
	_utterance = -1

func _reset_recognition() -> void:
	_pending.clear()
	_recognition_preroll.clear()
	_utterance = -1
	_wait_for_quiet = false
	_last_spell = -1

func _start_worker() -> void:
	_worker_problem = ""
	var python_relative := "venv/Scripts/python.exe" if OS.get_name() == "Windows" else "venv/bin/python"
	var bundled_relative := "dictum-voice/dictum-voice"
	if OS.get_name() == "Windows":
		bundled_relative += ".exe"
	var candidates := [OS.get_environment("DICTUM_VOICE_DIR"),
		ProjectSettings.globalize_path("user://voice_runtime"),
		OS.get_executable_path().get_base_dir().path_join("voice_runtime"),
		ProjectSettings.globalize_path("res://voice/.runtime")]
	if OS.get_name() == "macOS":
		# App.app/Contents/MacOS vers le dossier qui contient App.app.
		candidates.insert(2, OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir()
			.get_base_dir().path_join("voice_runtime"))
	for root: String in candidates:
		if root.is_empty():
			continue
		var python := root.path_join(python_relative)
		var worker_script := root.path_join("recognizer.py")
		var executable := root.path_join(bundled_relative)
		var model := root.path_join(MODEL)
		if not FileAccess.file_exists(model.path_join("am/final.mdl")):
			continue
		var args := PackedStringArray()
		if not FileAccess.file_exists(executable):
			if not FileAccess.file_exists(python) or not FileAccess.file_exists(worker_script):
				continue
			executable = python
			args.append_array(["-B", worker_script])
		_worker = PacketPeerUDP.new()
		if _worker.bind(0, "127.0.0.1", 131072) != OK:
			_worker = null
			_worker_problem = "Service vocal indisponible"
			return
		args.append_array(["--model", model, "--owner-port", str(_worker.get_local_port())])
		_worker_pid = OS.create_process(executable, args, false)
		if _worker_pid < 0:
			_stop_worker()
			_worker_problem = "Service vocal indisponible"
			return
		_worker_started = Time.get_ticks_msec()
		return
	_worker_problem = "Vosk FR à installer"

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

func _worker_audio(serial: int, pcm: PackedByteArray) -> void:
	var data := PackedByteArray([65, 0, 0, 0, 0])
	data.encode_u32(1, serial)
	data.append_array(pcm)
	_worker.put_packet(data)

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
		if message is Dictionary and message.get("protocol") == 1:
			_worker_last_seen = now
			if message.get("kind") == "ready" and _worker_port == 0:
				_worker_port = port
				_worker.set_dest_address("127.0.0.1", port)
			elif message.get("kind") == "error":
				_worker_failed("Modèle Vosk FR indisponible")
				return
			elif _worker_port > 0:
				_handle_recognition(message, now)
	if not OS.is_process_running(_worker_pid) or (_worker_port == 0 and (
		now - _worker_started > 15000)) or (_worker_port > 0 and now - _worker_last_seen > 6500):
		_worker_failed("Service vocal interrompu")
		return
	if _worker_port > 0 and now - _worker_last_ping > 2000:
		_worker.put_packet(PackedByteArray([80]))
		_worker_last_ping = now
	for serial: int in _pending.keys():
		if now >= _pending[serial]:
			_pending.erase(serial)

func _handle_recognition(message: Dictionary, now: int) -> void:
	var kind: Variant = message.get("kind")
	if kind != "command" and kind != "rejected":
		return
	var serial := int(message.get("utterance", -1))
	if not _pending.has(serial):
		return
	var expires: int = _pending[serial]
	_pending.erase(serial)
	if kind != "command" or now >= expires:
		return
	var spell := int(message.get("spell", -1))
	if spell < 0 or spell >= WORDS.size() or spell not in _kit:
		return
	if spell == _last_spell and now - _last_spell_at < SAME_WORD_INTERVAL_MS:
		return
	_last_spell = spell
	_last_spell_at = now
	recognized.emit(spell, WORDS[spell])

func _worker_failed(message: String) -> void:
	_stop_worker()
	_reset_recognition()
	_worker_problem = message
	_refresh_capture()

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
	if _calibration_until > 0:
		status = "Calibrage : restez silencieux"
	elif now < _notice_until:
		status = _notice
	elif _recognition_enabled and not _worker_problem.is_empty():
		status = _worker_problem
	elif _recognition_enabled and _worker_port == 0:
		status = "Chargement de Vosk FR"
	elif _recognition_enabled and (_auto_listen or _held):
		status = "Écoute des sorts"
	elif _recognition_enabled:
		status = "Prêt à incanter"
	elif _chat_enabled:
		status = "Chat vocal actif" if _transmit else "Chat en réception seule"
	else:
		status = "Micro inactif"
