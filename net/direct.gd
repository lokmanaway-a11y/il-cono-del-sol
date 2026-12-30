extends RefCounted

signal signal_out(payload: Array)
signal packet_received(packet: PackedByteArray)

const MAX_SIGNAL_BYTES := 3072
const MAX_PACKET_BYTES := 1200
const MAX_ICE := 16
const MAX_BUFFERED_BYTES := MAX_PACKET_BYTES * 4
const MAX_PACKETS_PER_POLL := 64
const MAX_SDP_BYTES := 2048
const MAX_CANDIDATE_BYTES := 256
const CHANNEL_ID := 0
const MEDIA_ID := "0"
const STUN := "stun:stun.cloudflare.com:3478"

# SDP produit par webrtc-native pour un canal de données sans audio ni vidéo.
const SDP_FIXED := [
	"v=0", "s=-", "t=0 0", "a=group:BUNDLE 0", "a=msid-semantic:WMS *",
	"a=ice-options:ice2 trickle", "m=application 9 UDP/DTLS/SCTP webrtc-datachannel",
	"c=IN IP4 0.0.0.0", "a=mid:0", "a=sendrecv", "a=sctp-port:5000",
]

var _peer: WebRTCPeerConnection
var _channel: WebRTCDataChannel
var _offerer := false
var _remote_description := false
var _local_description := false
var _local_error := false
var _incoming_ice := {}
var _outgoing_ice := {}
var _pending_ice: Array[String] = []
var _outgoing: Array[Array] = []

func start(offerer: bool, internet: bool) -> bool:
	close()
	if not ClassDB.class_exists("WebRTCLibPeerConnection"):
		return false
	_peer = WebRTCPeerConnection.new()
	if _peer == null:
		return false
	_offerer = offerer
	var config := {"iceServers": [{"urls": [STUN]}]} if internet else {}
	if _peer.initialize(config) != OK:
		close()
		return false
	_peer.session_description_created.connect(_description_created)
	_peer.ice_candidate_created.connect(_candidate_created)
	_channel = _peer.create_data_channel("ics", {
		"negotiated": true, "id": CHANNEL_ID, "ordered": false, "maxRetransmits": 0,
	})
	if _channel == null:
		close()
		return false
	_channel.write_mode = WebRTCDataChannel.WRITE_MODE_BINARY
	if _offerer and _peer.create_offer() != OK:
		close()
		return false
	return true

func accept(payload: Array) -> void:
	if _peer == null or payload.is_empty() or typeof(payload[0]) != TYPE_STRING:
		return
	match payload[0]:
		"offer", "answer":
			_accept_description(payload)
		"ice":
			_accept_candidate(payload)

func poll() -> void:
	if _peer == null:
		return
	var peer := _peer
	if peer.poll() != OK or _local_error:
		close()
		return
	var state := peer.get_connection_state()
	var channel_state := _channel.get_ready_state()
	if state == WebRTCPeerConnection.STATE_FAILED or state == WebRTCPeerConnection.STATE_CLOSED \
			or channel_state == WebRTCDataChannel.STATE_CLOSING or channel_state == WebRTCDataChannel.STATE_CLOSED:
		close()
		return
	if _local_description:
		while not _outgoing.is_empty():
			signal_out.emit(_outgoing.pop_front())
			if _peer != peer:
				return
	for _packet in range(MAX_PACKETS_PER_POLL):
		if not is_open() or _channel.get_available_packet_count() == 0:
			return
		var bytes := _channel.get_packet()
		if _channel.get_packet_error() == OK and not _channel.was_string_packet() \
				and not bytes.is_empty() and bytes.size() <= MAX_PACKET_BYTES:
			packet_received.emit(bytes)
			if _peer != peer:
				return

func send_packet(packet: PackedByteArray) -> bool:
	if packet.is_empty() or packet.size() > MAX_PACKET_BYTES or not is_open():
		return false
	if _channel.get_buffered_amount() > MAX_BUFFERED_BYTES - packet.size():
		return false
	return _channel.put_packet(packet) == OK

func is_open() -> bool:
	return _peer != null and _channel != null \
		and _peer.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED \
		and _channel.get_ready_state() == WebRTCDataChannel.STATE_OPEN

func close() -> void:
	var peer := _peer
	var channel := _channel
	_peer = null
	_channel = null
	_offerer = false
	_remote_description = false
	_local_description = false
	_local_error = false
	_incoming_ice.clear()
	_outgoing_ice.clear()
	_pending_ice.clear()
	_outgoing.clear()
	if channel != null:
		channel.close()
	if peer != null:
		if peer.session_description_created.is_connected(_description_created):
			peer.session_description_created.disconnect(_description_created)
		if peer.ice_candidate_created.is_connected(_candidate_created):
			peer.ice_candidate_created.disconnect(_candidate_created)
		peer.close()

func _accept_description(payload: Array) -> void:
	var expected := "answer" if _offerer else "offer"
	if _remote_description or payload.size() != 2 or payload[0] != expected or typeof(payload[1]) != TYPE_STRING:
		return
	var sdp: String = payload[1]
	if not _valid_sdp(expected, sdp) or not _fits_signal(payload):
		return
	if _peer.set_remote_description(expected, sdp) != OK:
		close()
		return
	_remote_description = true
	for candidate in _pending_ice:
		_peer.add_ice_candidate(MEDIA_ID, 0, candidate)
	_pending_ice.clear()

func _accept_candidate(payload: Array) -> void:
	if _incoming_ice.size() >= MAX_ICE or payload.size() != 4 or typeof(payload[1]) != TYPE_STRING \
			or payload[1] != MEDIA_ID or typeof(payload[3]) != TYPE_STRING:
		return
	# JSON fournit des floats, même pour l'indice entier.
	if (typeof(payload[2]) != TYPE_INT and typeof(payload[2]) != TYPE_FLOAT) or payload[2] != 0:
		return
	var candidate: String = payload[3]
	if not _valid_candidate(candidate) or _incoming_ice.has(candidate) or not _fits_signal(payload):
		return
	_incoming_ice[candidate] = true
	if _remote_description:
		_peer.add_ice_candidate(MEDIA_ID, 0, candidate)
	else:
		_pending_ice.append(candidate)

func _description_created(kind: String, sdp: String) -> void:
	var payload := [kind, sdp]
	var expected := "offer" if _offerer else "answer"
	if _local_description or kind != expected:
		return
	if not _valid_sdp(kind, sdp) or not _fits_signal(payload) or _peer.set_local_description(kind, sdp) != OK:
		_local_error = true
		return
	_local_description = true
	_outgoing.push_front(payload)

func _candidate_created(mid: String, index: int, candidate: String) -> void:
	if mid != MEDIA_ID or index != 0 or _outgoing_ice.size() >= MAX_ICE \
			or not _valid_candidate(candidate) or _outgoing_ice.has(candidate):
		return
	var payload := ["ice", mid, index, candidate]
	if _fits_signal(payload):
		_outgoing_ice[candidate] = true
		_outgoing.append(payload)

static func _fits_signal(payload: Array) -> bool:
	return JSON.stringify(payload).to_utf8_buffer().size() <= MAX_SIGNAL_BYTES

static func _valid_sdp(kind: String, sdp: String) -> bool:
	if sdp.is_empty() or sdp.length() > MAX_SDP_BYTES:
		return false
	var lines := sdp.replace("\r\n", "\n").trim_suffix("\n").split("\n")
	if lines.size() != SDP_FIXED.size() + 6 or lines[0] != "v=0":
		return false
	var seen := {}
	for line in lines:
		if line in SDP_FIXED:
			if seen.has(line):
				return false
			seen[line] = true
			continue
		var field := line.get_slice(":", 0)
		var value := line.trim_prefix(field + ":")
		if seen.has(field):
			return false
		match field:
			"a=fingerprint":
				if not _valid_fingerprint(value): return false
			"a=ice-ufrag":
				if not _valid_token(value, 4, 256, "+/"): return false
			"a=ice-pwd":
				if not _valid_token(value, 22, 256, "+/"): return false
			"a=max-message-size":
				if not _valid_uint(value, MAX_PACKET_BYTES, 1048576): return false
			"a=setup":
				if (kind == "offer" and value != "actpass") or (kind == "answer" and value not in ["active", "passive"]):
					return false
			_:
				if not _valid_origin(line): return false
				field = "o="
				if seen.has(field): return false
		seen[field] = true
	return true

static func _valid_origin(line: String) -> bool:
	var parts := line.split(" ")
	return parts.size() == 6 and parts[0] == "o=rtc" \
		and _valid_uint(parts[1], 0, 9223372036854775807) and _valid_uint(parts[2], 0, 4294967295) \
		and parts[3] == "IN" and parts[4] == "IP4" and parts[5] in ["127.0.0.1", "0.0.0.0"]

static func _valid_fingerprint(value: String) -> bool:
	if not value.begins_with("sha-256 "):
		return false
	var bytes := value.trim_prefix("sha-256 ").split(":")
	if bytes.size() != 32:
		return false
	for byte in bytes:
		if byte.length() != 2 or not _is_hex(byte):
			return false
	return true

static func _valid_candidate(candidate: String) -> bool:
	if candidate.length() > MAX_CANDIDATE_BYTES or not candidate.begins_with("candidate:"):
		return false
	var fields := candidate.split(" ")
	if fields.size() < 8 or fields.size() > 20 or fields.size() % 2 != 0:
		return false
	if not _valid_token(fields[0].trim_prefix("candidate:"), 1, 32, "+/") or fields[1] != "1" \
			or fields[2].to_upper() != "UDP" or not _valid_uint(fields[3], 1, 4294967295) \
			or not _valid_ip(fields[4]) or not _valid_uint(fields[5], 1, 65535) \
			or fields[6] != "typ" or fields[7] not in ["host", "srflx", "prflx"]:
		return false
	var seen := {}
	for index in range(8, fields.size(), 2):
		var key := fields[index]
		var value := fields[index + 1]
		if seen.has(key):
			return false
		match key:
			"raddr":
				if value not in ["0.0.0.0", "::"] and not _valid_ip(value): return false
			"rport", "generation", "network-id", "network-cost":
				if not _valid_uint(value, 0, 65535): return false
			"ufrag":
				if not _valid_token(value, 4, 256, "+/"): return false
			_:
				return false
		seen[key] = true
	return seen.has("raddr") == seen.has("rport")

static func _valid_ip(address: String) -> bool:
	if address.length() > 45 or not address.is_valid_ip_address() or address.contains("%"):
		return false
	if address.contains(":"):
		return _valid_ipv6(address.to_lower())
	var octets := address.split(".")
	if octets.size() != 4 or not _valid_uint(octets[0], 1, 223):
		return false
	for octet in octets:
		if not _valid_uint(octet, 0, 255):
			return false
	return true

static func _valid_ipv6(address: String) -> bool:
	var halves := address.split("::")
	if halves.size() > 2:
		return false
	var groups := PackedStringArray()
	for half in halves:
		if not half.is_empty():
			groups.append_array(half.split(":"))
	if (halves.size() == 1 and groups.size() != 8) or (halves.size() == 2 and groups.size() > 7):
		return false
	var nonzero := false
	for group in groups:
		if group.is_empty() or group.length() > 4 or not _is_hex(group):
			return false
		nonzero = nonzero or not group.lstrip("0").is_empty()
	return nonzero and not (groups[0].length() == 4 and address.begins_with("ff"))

static func _valid_uint(value: String, lower: int, upper: int) -> bool:
	var max_text := str(upper)
	if value.is_empty() or value.length() > max_text.length() or not value.is_valid_int() \
			or value.begins_with("+") or value.begins_with("-") or (value.length() > 1 and value.begins_with("0")):
		return false
	if value.length() == max_text.length() and value > max_text:
		return false
	var parsed := value.to_int()
	return parsed >= lower and str(parsed) == value

static func _is_hex(value: String) -> bool:
	for letter in value.to_lower():
		if not "0123456789abcdef".contains(letter):
			return false
	return true

static func _valid_token(value: String, lower: int, upper: int, extra: String) -> bool:
	if value.length() < lower or value.length() > upper:
		return false
	for index in range(value.length()):
		var code := value.unicode_at(index)
		if not ((code >= 48 and code <= 57) or (code >= 65 and code <= 90) \
				or (code >= 97 and code <= 122) or extra.contains(value[index])):
			return false
	return true
