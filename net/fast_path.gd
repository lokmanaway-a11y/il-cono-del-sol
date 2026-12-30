extends RefCounted

# Une instance par paire hôte/invité autorisée. Le WebSocket reste ouvert et
# garde l'autorité sur l'identité, les changements de manche et les départs.
const Direct := preload("res://net/direct.gd")
const Wire := preload("res://net/wire.gd")
signal relay(packet: PackedByteArray)
signal live(packet: PackedByteArray)

var rtc := Direct.new()
var active := false
var rtt := -1.0
var ws_rtt := -1.0
var sent := 0
var received := 0
var _samples := 0
var _next := 0
var _next_ws := 0
var _last_ack := 0
var _waiting := [{}, {}]
var _last_reply := [-100, -100]
var _media_count := 0

func start(offerer: bool, internet: bool) -> void:
	rtc.packet_received.connect(_incoming)
	rtc.signal_out.connect(_signal_out)
	rtc.start(offerer, internet)

func _signal_out(payload: Array) -> void:
	var packet := Wire.control(payload)
	packet[0] = Wire.SIGNALING
	if packet.size() <= Wire.CONTROL_LIMIT:
		relay.emit(packet)

func close() -> void:
	active = false
	rtc.close()

func _incoming(packet: PackedByteArray) -> void:
	if packet[0] in [Wire.CHECK, Wire.ACK]:
		probe(packet, true)
	else:
		received += 1
		live.emit(packet)

func _send_probe(bytes: PackedByteArray, direct: bool) -> void:
	if direct:
		rtc.send_packet(bytes)
	else:
		relay.emit(bytes)

func probe(bytes: PackedByteArray, direct: bool) -> void:
	if bytes.size() != Wire.PROBE_SIZE:
		return
	var route := int(direct)
	var token := bytes.decode_u32(1)
	var now := Time.get_ticks_msec()
	if bytes[0] == Wire.CHECK:
		if now - _last_reply[route] >= 40:
			_last_reply[route] = now
			_send_probe(Wire.probe(Wire.ACK, token), direct)
		return
	var waiting: Dictionary = _waiting[route]
	if not waiting.has(token):
		return
	var elapsed := float(now - int(waiting[token]))
	waiting.erase(token)
	if direct:
		_last_ack = now
		rtt = elapsed if _samples == 0 else lerpf(rtt, elapsed, 0.32)
		_samples += 1
	else:
		ws_rtt = elapsed if ws_rtt < 0 else lerpf(ws_rtt, elapsed, 0.32)

func _check(now: int, direct: bool) -> void:
	var waiting: Dictionary = _waiting[int(direct)]
	var token := now & 0xFFFFFFFF
	if waiting.size() >= 8:
		waiting.erase(waiting.keys()[0])
	waiting[token] = now
	_send_probe(Wire.probe(Wire.CHECK, token), direct)

func poll() -> void:
	rtc.poll()
	if not rtc.is_open():
		active = false
		return
	var now := Time.get_ticks_msec()
	if now >= _next:
		_check(now, true)
		_next = now + 120
	if now >= _next_ws:
		_check(now, false)
		_next_ws = now + 850
	# Hystérésis pour ne pas osciller à chaque variation de la cadence écran.
	if now - _last_ack > clampi(int(rtt * 2.0) + 260, 320, 600):
		active = false
		_samples = 0
	elif ws_rtt >= 0 and _samples >= 2:
		active = rtt <= ws_rtt + (18.0 if active else 5.0)

func send(bytes: PackedByteArray) -> bool:
	if not active or not rtc.send_packet(bytes):
		return false
	sent += 1
	return true

func send_state(bytes: PackedByteArray) -> bool:
	if not send(bytes):
		return false
	# Garder des points de reprise sur le tunnel si l'UDP disparaît sans
	# fermeture explicite. Le numéro de trame écarte les doublons en retard.
	_media_count += 1
	return _media_count % 8 != 0
