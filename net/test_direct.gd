extends SceneTree

const Direct := preload("res://net/direct.gd")
const OPEN_TIMEOUT_MS := 8000
const PACKET_TIMEOUT_MS := 2000

var _host := Direct.new()
var _guest := Direct.new()
var _host_signals: Array[Array] = []
var _guest_signals: Array[Array] = []
var _host_packets: Array[PackedByteArray] = []
var _guest_packets: Array[PackedByteArray] = []
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_host.signal_out.connect(_host_signals.append)
	_guest.signal_out.connect(_guest_signals.append)
	_host.packet_received.connect(_host_packets.append)
	_guest.packet_received.connect(_guest_packets.append)
	if not ClassDB.class_exists("WebRTCLibPeerConnection"):
		_expect(not _host.start(true, false) and not _guest.start(false, false), "absence de l’extension gérée")
		_expect(not _host.is_open() and not _host.send_packet(PackedByteArray([1])), "canal indisponible sans extension")
		_finish("extension absente")
		return
	_expect(_guest.start(false, false), "démarrage invité sans STUN")
	if not _expect(_host.start(true, false), "démarrage hôte sans STUN"):
		_finish()
		return
	_expect(not _host.is_open() and not _host.send_packet(PackedByteArray([1])), "envoi refusé avant ouverture")
	var deadline := Time.get_ticks_msec() + OPEN_TIMEOUT_MS
	while (_host_signals.size() < 2) and Time.get_ticks_msec() < deadline:
		_host.poll()
		await process_frame
	if not _expect(_host_signals.size() >= 2, "offre et candidat produits sur le réseau local"):
		_finish()
		return
	var offer: Array = _host_signals.pop_front()
	var first_candidate: Array = _host_signals.pop_front()
	_expect(offer[0] == "offer" and first_candidate[0] == "ice", "l’offre précède les candidats locaux")
	_test_invalid_signals(offer, first_candidate)
	_guest.accept(_json(first_candidate))
	_guest.accept(_json(first_candidate))
	_expect(_guest._pending_ice.size() == 1, "un candidat reçu avant l’offre est tamponné une seule fois")
	_guest.accept(_json(offer))
	_expect(_guest._remote_description and _guest._pending_ice.is_empty(), "l’offre applique les candidats tamponnés")
	_guest.accept(_json(offer))
	deadline = Time.get_ticks_msec() + OPEN_TIMEOUT_MS
	while not (_host.is_open() and _guest.is_open()) and Time.get_ticks_msec() < deadline:
		_pump()
		await process_frame
	if not _expect(_host.is_open() and _guest.is_open(), "ouverture WebRTC bidirectionnelle après signalisation JSON"):
		_finish()
		return
	var channel := _host._channel
	_expect(channel.is_negotiated() and not channel.is_ordered() and channel.get_id() == Direct.CHANNEL_ID \
		and channel.get_max_retransmits() == 0 and channel.write_mode == WebRTCDataChannel.WRITE_MODE_BINARY,
		"canal binaire négocié, non ordonné, sans retransmission")
	await _test_packets()
	_host.close()
	_guest.close()
	_host.close()
	_pump()
	_expect(not _host.is_open() and not _guest.is_open() and not _host.send_packet(PackedByteArray([1])),
		"fermeture idempotente et refus d’envoyer")
	_expect(_host._peer == null and _guest._channel == null and _guest._incoming_ice.is_empty(), "ressources libérées")
	_expect(_host.start(false, false), "une instance fermée peut accueillir une nouvelle connexion")
	_finish()

func _test_invalid_signals(offer: Array, candidate: Array) -> void:
	var description: String = offer[1]
	_guest.accept(_json(["answer", description]))
	_guest.accept(_json(["offer", description, "extra"]))
	_guest.accept(["offer", "a".repeat(Direct.MAX_SIGNAL_BYTES + 1)])
	_guest.accept(_json(["offer", description.replace("a=mid:0", "a=mid:0\na=" + candidate[3])]))
	_guest.accept(_json(["offer", description.replace("c=IN IP4 0.0.0.0", "c=IN IP4 127.0.0.1")]))
	_expect(not _guest._remote_description, "SDP hors rôle, hors taille ou à champs non autorisés ignorés")
	_guest.accept(_json(["ice", candidate[1], 0.1, candidate[3]]))
	_guest.accept(_json(["ice", candidate[1], false, candidate[3]]))
	_guest.accept(_json(["ice", "2", 0, candidate[3]]))
	_guest.accept(_json(["ice", candidate[1], 0, candidate[3] + "\na=setup:passive"]))
	_guest.accept(_json(["ice", "0", 0, "candidate:1 1 UDP 4294967296 127.0.0.1 65536 typ host"]))
	_guest.accept(_json(["ice", "0", 0, "candidate:1 1 UDP 4294967295 example.invalid 9 typ host"]))
	_expect(_guest._pending_ice.is_empty(), "ICE hors média, hors format ou à destination non numérique ignorés")

func _test_packets() -> void:
	var smallest := PackedByteArray([0, 1, 128, 255])
	var largest := PackedByteArray()
	largest.resize(Direct.MAX_PACKET_BYTES)
	for index in range(largest.size()):
		largest[index] = index % 256
	var oversized := largest.duplicate()
	oversized.append(1)
	_expect(not _host.send_packet(PackedByteArray()) and not _guest.send_packet(oversized), "tailles d’envoi invalides refusées")
	_expect(_host.send_packet(smallest) and _guest.send_packet(largest), "envoi binaire dans les deux sens jusqu’à 1200 octets")
	var deadline := Time.get_ticks_msec() + PACKET_TIMEOUT_MS
	while (_host_packets.is_empty() or _guest_packets.is_empty()) and Time.get_ticks_msec() < deadline:
		_pump()
		await process_frame
	_expect(_guest_packets == [smallest] and _host_packets == [largest], "paquets livrés à l’identique dans les deux sens")
	_expect(_guest._channel.put_packet(oversized) == OK, "paquet brut de test trop grand émis par SCTP")
	_guest._channel.write_mode = WebRTCDataChannel.WRITE_MODE_TEXT
	_expect(_guest._channel.put_packet("texte".to_utf8_buffer()) == OK, "paquet texte brut de test émis par SCTP")
	_guest._channel.write_mode = WebRTCDataChannel.WRITE_MODE_BINARY
	deadline = Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < deadline:
		_pump()
		await process_frame
	_expect(_host_packets == [largest], "paquets texte ou hors limite rejetés à la réception")

func _pump() -> void:
	_host.poll()
	_guest.poll()
	while not _host_signals.is_empty():
		_guest.accept(_json(_host_signals.pop_front()))
	while not _guest_signals.is_empty():
		_host.accept(_json(_guest_signals.pop_front()))

func _json(payload: Array) -> Array:
	var wire := JSON.stringify(payload)
	_expect(wire.to_utf8_buffer().size() <= Direct.MAX_SIGNAL_BYTES, "enveloppe de signalisation dans la limite JSON")
	var decoded: Array = JSON.parse_string(wire)
	if decoded[0] == "ice" and typeof(payload[2]) == TYPE_INT:
		_expect(typeof(decoded[2]) == TYPE_FLOAT, "l’indice ICE décodé depuis JSON est un float")
	return decoded

func _expect(condition: bool, label: String) -> bool:
	if not condition:
		_failures += 1
		push_error(label)
	return condition

func _finish(detail: String = "deux pairs locaux") -> void:
	_host.close()
	_guest.close()
	print("WebRTC direct — %s (%s)" % ["OK" if _failures == 0 else "ÉCHEC", detail])
	quit(int(_failures > 0))
