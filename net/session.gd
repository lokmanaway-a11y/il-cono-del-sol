extends Node

signal changed()
signal started()
signal ended(scores: Dictionary)
signal returned()
signal problem(message: String)
signal dropped(id: int)
signal frame(state: Dictionary, personal: Dictionary)
signal effect(event: Dictionary)
signal speech(id: int, bytes: PackedByteArray)

const Wire := preload("res://net/wire.gd")
const SERVER := 1
const PLAYER_LIMIT := 8
const TRANSPORT_LIMIT := 12
const CHANNEL_CONTROL := 1
const CHANNEL_STATE := 2
const CHANNEL_VOICE := 3
const CHANNEL_COUNT := 4
const HELLO_TIMEOUT_MS := 5000
const CONNECT_TIMEOUT_MS := 9000
const INPUT_TIMEOUT_MS := 350
const INPUT_BUDGET := Vector2(90.0, 15.0)
const VOICE_BUDGET := Vector2(50.0, 5.0)
const CONTROL_BUDGET := Vector2(8.0, 6.0)
const ID_LIMIT := 2147483647
const INPUT_FLAGS := ["jump", "run", "crouch", "punch", "alt", "dash"]
const EMPTY_TICKS := {"serial": 0, "jump": 0, "dash": 0, "cast": 0, "punch": 0, "spell": -1}
const IDLE_INPUT := {
	"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0,
	"jump": false, "run": false, "crouch": false, "punch": false, "alt": false,
	"cast": -1, "dash": false, "climb": false,
}

var mine := 0
var hosting := false
var roster := {}
var kits := {}
var pacts := {}
var phase := "idle"

var _peer: MultiplayerPeer
var tls_options: TLSOptions
var _joining_tunnel := false
var _attempt := 0
var _next_attempt := 0
var tunnel = preload("res://net/tunnel.gd").new()

func web() -> bool:
	return _peer is WebSocketMultiplayerPeer

func _socket() -> WebSocketMultiplayerPeer:
	var ws := WebSocketMultiplayerPeer.new()
	ws.inbound_buffer_size = 262144
	ws.outbound_buffer_size = 262144
	ws.handshake_timeout = 12.0
	return ws

var _room_code := ""
var _hello: Array
var _pending := {}
var _rejected := {}
var _roster_dirty := false
var _join_deadline := 0
var _epoch := 0
var _state_serial := 0
var _send_ticks := EMPTY_TICKS.duplicate()
var _punch_down := false
var _inputs := {}
var _limits := {}
var _loopback := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(tunnel)

func _exit_tree() -> void:
	if _peer != null:
		var transport := _peer
		_peer = null
		transport.close()

func host(port: int, code: String, nick: String, skin: int, cloud := false) -> bool:
	if not _check_room_details(port, code, nick, skin):
		return false
	leave()
	if cloud:
		var ws := _socket()
		if ws.create_server(port, "127.0.0.1") != OK:
			return _problem("Port local occupé. Essaie un autre port.")
		_bind(ws)
		tunnel.start(port)
	else:
		var transport := ENetMultiplayerPeer.new()
		var error := transport.create_server(port, TRANSPORT_LIMIT, CHANNEL_COUNT)
		if error != OK:
			return _problem("Impossible d’ouvrir le port UDP %d (%s)." % [port, error_string(error)])
		_bind(transport)
	_room_code = code
	mine = SERVER
	hosting = true
	phase = "lobby"
	roster[mine] = {"nick": nick.strip_edges(), "skin": skin, "ready": false}
	changed.emit()
	return true

func join_room(address: String, port: int, code: String, nick: String, skin: int) -> bool:
	if not _check_room_details(port, code, nick, skin):
		return false
	address = address.strip_edges()
	if address.is_empty() or address.length() > 253:
		return _problem("Saisissez une adresse IP ou un nom d’hôte valide.")
	leave()
	if OS.has_feature("web") or address.contains("trycloudflare.com"):
		if not OS.has_feature("web"):
			var origin := address.trim_suffix("/").trim_prefix("https://")
			if not RegEx.create_from_string("^[a-z0-9][a-z0-9-]+[.]trycloudflare[.]com$").search(origin):
				return _problem("Lien du salon invalide.")
			address = "https://" + origin
		_hello = ["hello", Wire.VERSION, code, nick.strip_edges(), skin]
		_joining_tunnel = true
		tunnel.connect_guest(address)
		return true
	var cloud := address.begins_with("https://") or address.begins_with("wss://") or address.begins_with("ws://127.0.0.1:")
	if cloud:
		var ws := _socket()
		if ws.create_client(address.replace("https://", "wss://"), tls_options) != OK:
			return _problem("Lien du salon invalide.")
		_bind(ws)
	else:
		var transport := ENetMultiplayerPeer.new()
		var error := transport.create_client(address, port, CHANNEL_COUNT)
		if error != OK:
			return _problem("Connexion impossible à %s (%s)." % [address, error_string(error)])
		_bind(transport)
	_hello = ["hello", Wire.VERSION, code, nick.strip_edges(), skin]
	_join_deadline = Time.get_ticks_msec() + (20000 if cloud else CONNECT_TIMEOUT_MS)
	return true

func leave() -> void:
	if _peer == null and phase == "idle" and not _joining_tunnel:
		return
	_reset()
	changed.emit()

func ready_up(kit: Array, skin: int, pact: int = 0) -> bool:
	if phase != "lobby" or not roster.has(mine):
		return _problem("Le salon n’est pas disponible.")
	if pact < 0 or pact > 3 or not _valid_kit(kit) or skin < 0 or skin > 3:
		return _problem("Choisissez quatre sorts distincts et un ultime.")
	if hosting:
		_set_ready(mine, kit, skin, pact)
	else:
		_control_to(SERVER, ["ready", kit, skin, pact])
	return true

func unready() -> void:
	if phase != "lobby" or not roster.has(mine):
		return
	if hosting:
		_set_unready(mine)
	else:
		_control_to(SERVER, ["unready"])

func launch() -> bool:
	if not hosting or phase != "lobby":
		return _problem("Seul l’hôte peut lancer la partie depuis le salon.")
	if roster.size() < 2:
		return _problem("Deux joueurs sont nécessaires pour lancer la partie.")
	for id: int in roster:
		if not roster[id].ready or not kits.has(id):
			return _problem("Tous les joueurs doivent être prêts.")
	_epoch += 1
	_clear_match()
	phase = "game"
	_control_all(["start", _epoch])
	changed.emit()
	started.emit()
	return true

func finish(scores: Dictionary) -> void:
	if not hosting or phase != "game":
		return
	phase = "results"
	var public_scores := {}
	var rows := []
	for id: int in roster:
		var score: Dictionary = scores.get(id, {})
		var player: Dictionary = roster[id]
		var kills := clampi(int(score.get("kills", 0)), 0, 65535)
		var deaths := clampi(int(score.get("deaths", 0)), 0, 65535)
		public_scores[id] = {"nick": player.nick, "skin": player.skin, "kills": kills, "deaths": deaths}
		rows.append([id, player.nick, player.skin, kills, deaths])
	_control_all(["end", _epoch, rows])
	_clear_match()
	changed.emit()
	ended.emit(public_scores)

func rematch() -> bool:
	if not hosting or phase != "results":
		return _problem("Seul l’hôte peut rouvrir le salon après la partie.")
	phase = "lobby"
	kits.clear()
	pacts.clear()
	for id: int in roster:
		roster[id].ready = false
	_clear_match()
	_control_all(["return", _epoch, _roster_rows()])
	changed.emit()
	returned.emit()
	return true

func send_input(data: Dictionary) -> void:
	if phase != "game" or not roster.has(mine):
		return
	var input := _validated_input(data)
	if input.is_empty():
		return
	_send_ticks.serial += 1
	for key: String in ["jump", "dash", "cast"]:
		var active := bool(input[key]) if key != "cast" else int(input.cast) >= 0
		if active:
			_send_ticks[key] = _send_ticks.serial
			if key == "cast":
				_send_ticks.spell = input.cast
		elif _send_ticks.serial - int(_send_ticks[key]) >= Wire.RETRY_TICKS:
			_send_ticks[key] = 0
			if key == "cast":
				_send_ticks.spell = -1
	if input.punch and not _punch_down:
		_send_ticks.punch = _send_ticks.serial
	elif _send_ticks.serial - int(_send_ticks.punch) >= Wire.RETRY_TICKS:
		_send_ticks.punch = 0
	_punch_down = input.punch
	if hosting:
		_apply_input(mine, input, _send_ticks)
	else:
		_send(SERVER, Wire.write_input(_epoch, input, _send_ticks), CHANNEL_STATE)

func take_inputs() -> Dictionary:
	var result := {}
	if not hosting or phase != "game":
		return result
	var now := Time.get_ticks_msec()
	for id: int in roster:
		if not _inputs.has(id):
			result[id] = IDLE_INPUT.duplicate()
			continue
		var saved: Dictionary = _inputs[id]
		var latest: Dictionary = saved.data
		if now - int(saved.at) > INPUT_TIMEOUT_MS:
			var released := IDLE_INPUT.duplicate()
			released.yaw = latest.yaw
			released.pitch = latest.pitch
			result[id] = released
			saved.punch_taken = saved.ticks.punch
		else:
			var consumed := latest.duplicate()
			if saved.ticks.punch > saved.punch_taken:
				# Une prise doit distinguer le nouveau front du maintien précédent.
				consumed.punch = not saved.punch_held
				if consumed.punch:
					saved.punch_taken = saved.ticks.punch
			result[id] = consumed
		saved.punch_held = result[id].punch
		latest.jump = false
		latest.dash = false
		latest.cast = -1
	return result

func broadcast(state: Dictionary, privates: Dictionary) -> void:
	if not hosting or phase != "game":
		return
	_state_serial += 1
	var base := Wire.snapshot(_epoch, _state_serial, state)
	if not base.is_empty():
		for id: int in roster:
			if id == mine:
				continue
			var packet := base.duplicate()
			packet.append_array(Wire.personal(privates.get(id, {})))
			_send(id, packet, CHANNEL_STATE)
	frame.emit(state, privates.get(mine, {}))

func send_fx(event: Dictionary) -> void:
	if not hosting or phase != "game":
		return
	var packet := Wire.effect(_epoch, event)
	if packet.is_empty():
		return
	var kind: String = event.get("kind", "")
	if kind == "deny":
		var source: int = event.get("id", 0)
		if source == mine:
			effect.emit(event)
		elif roster.has(source):
			_send(source, packet, CHANNEL_CONTROL)
		return
	_send_all(packet, CHANNEL_CONTROL)
	effect.emit(event)

func send_voice(bytes: PackedByteArray) -> void:
	if phase != "game" or bytes.is_empty() or bytes.size() > Wire.VOICE_LIMIT:
		return
	if not _allow(mine, Wire.VOICE, VOICE_BUDGET):
		return
	var packet := Wire.voice(_epoch, mine, bytes)
	if hosting:
		_send_all(packet, CHANNEL_VOICE, mine)
	else:
		_send(SERVER, packet, CHANNEL_VOICE)

func _retry_tunnel() -> void:
	if _peer != null:
		var old := _peer
		_peer = null
		old.peer_connected.disconnect(_peer_connected)
		old.peer_disconnected.disconnect(_peer_disconnected)
		old.close()
	if _attempt >= 4:
		_lose_connection(tunnel.diagnosis())
		return
	_next_attempt = Time.get_ticks_msec() + 1200 * _attempt
	tunnel.status = "Nouvel essai · %d / 4" % (_attempt + 1)

func _process(_delta: float) -> void:
	if _joining_tunnel and phase == "idle":
		if tunnel.failed:
			_lose_connection(tunnel.status)
			return
		if _peer == null and tunnel.local_url != "" and Time.get_ticks_msec() >= _next_attempt:
			_attempt += 1
			tunnel.status = "Connexion au salon · %d / 4" % _attempt
			var ws := _socket()
			if ws.create_client(tunnel.local_url) != OK:
				_retry_tunnel()
				return
			_bind(ws)
			_join_deadline = Time.get_ticks_msec() + 15500
	if _peer == null:
		return
	var transport := _peer
	transport.poll()
	if hosting and _peer == transport and _roster_dirty:
		_roster_dirty = false
		_sync_roster()
	while _peer == transport and transport.get_available_packet_count() > 0:
		var source := transport.get_packet_peer()
		var channel := transport.get_packet_channel()
		var mode := transport.get_packet_mode()
		var packet := transport.get_packet()
		# WebSocket transporte un seul flux fiable. Le type détermine le canal logique.
		if web() and not packet.is_empty():
			mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
			match packet[0]:
				Wire.INPUT, Wire.SNAPSHOT: channel = CHANNEL_STATE
				Wire.VOICE: channel = CHANNEL_VOICE
				_: channel = CHANNEL_CONTROL
		if not packet.is_empty():
			_receive(source, channel, mode, packet)
	if _peer != transport:
		return
	var now := Time.get_ticks_msec()
	if hosting:
		for id: int in _pending.keys():
			if now >= int(_pending[id]):
				_reject(id, "Délai d’identification dépassé.")
		for id: int in _rejected.keys():
			if now >= int(_rejected[id]):
				_rejected.erase(id)
				transport.disconnect_peer(id, true)
	elif _joining_tunnel and phase == "idle" and (now >= _join_deadline or transport.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED):
		_retry_tunnel()
	elif phase == "idle" and now >= _join_deadline:
		_lose_connection("Aucune réponse du salon. Vérifie le lien ou l’adresse.")
	elif transport.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_lose_connection("Connexion avec l’hôte interrompue.")

func _bind(transport: MultiplayerPeer) -> void:
	_peer = transport
	transport.peer_connected.connect(_peer_connected)
	transport.peer_disconnected.connect(_peer_disconnected)

func _peer_connected(id: int) -> void:
	if hosting and _pending.size() + roster.size() + _rejected.size() >= TRANSPORT_LIMIT + 1:
		_peer.disconnect_peer(id, true)
		return
	var packet_peer := (_peer as ENetMultiplayerPeer).get_peer(id) if not web() else null
	if packet_peer != null:
		packet_peer.set_timeout(8, 2500, 8000)
		var address := packet_peer.get_remote_address()
		var loopback := address == "::1" or address.begins_with("127.") or address.begins_with("::ffff:127.")
		# Même sur 127.0.0.1, ENet peut plafonner les envois non fiables à 1/32.
		# Sur une seule machine, chaque canal passe en fiable sans pénalité de trajet.
		if loopback:
			_loopback[id] = true
		else:
			packet_peer.throttle_configure(5000, 8, 1)
	if hosting:
		_pending[id] = Time.get_ticks_msec() + HELLO_TIMEOUT_MS
	elif id == SERVER:
		_control_to(SERVER, _hello)

func _peer_disconnected(id: int) -> void:
	_loopback.erase(id)
	_pending.erase(id)
	_rejected.erase(id)
	_limits.erase(id)
	if not hosting or not roster.has(id):
		return
	roster.erase(id)
	kits.erase(id)
	pacts.erase(id)
	_inputs.erase(id)
	dropped.emit(id)
	_roster_dirty = true

func _reset() -> void:
	tunnel.stop()
	_joining_tunnel = false
	_attempt = 0
	_next_attempt = 0
	var transport := _peer
	_peer = null
	if transport != null:
		transport.peer_connected.disconnect(_peer_connected)
		transport.peer_disconnected.disconnect(_peer_disconnected)
		transport.close()
	mine = 0
	hosting = false
	phase = "idle"
	roster = {}
	kits = {}
	pacts = {}
	_room_code = ""
	_hello = []
	_pending.clear()
	_rejected.clear()
	_roster_dirty = false
	_limits.clear()
	_loopback.clear()
	_join_deadline = 0
	_epoch = 0
	_clear_match()

func _clear_match() -> void:
	_send_ticks = EMPTY_TICKS.duplicate()
	_punch_down = false
	_state_serial = 0
	_inputs.clear()

func _lose_connection(message: String) -> void:
	_reset()
	changed.emit()
	problem.emit(message)

func _stream_mode(id: int, channel: int) -> int:
	if _loopback.has(id) or channel == CHANNEL_CONTROL:
		return MultiplayerPeer.TRANSFER_MODE_RELIABLE
	if channel == CHANNEL_VOICE:
		return MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	return MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED

func _send(id: int, bytes: PackedByteArray, channel: int) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if web():
		var socket := (_peer as WebSocketMultiplayerPeer).get_peer(id)
		if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return
		if channel != CHANNEL_CONTROL and socket.get_current_outbound_buffered_amount() > 65536:
			return
		_peer.set_target_peer(id)
		_peer.put_packet(bytes)
		return
	var target := (_peer as ENetMultiplayerPeer).get_peer(id)
	if target == null or target.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return
	_peer.set_target_peer(id)
	_peer.set_transfer_channel(channel)
	_peer.set_transfer_mode(_stream_mode(id,channel))
	_peer.put_packet(bytes)

func _send_all(bytes: PackedByteArray, channel: int, except: int = 0) -> void:
	for id: int in roster:
		if id != mine and id != except:
			_send(id, bytes, channel)

func _control_to(id: int, values: Array) -> void:
	_send(id, Wire.control(values), CHANNEL_CONTROL)

func _control_all(values: Array) -> void:
	_send_all(Wire.control(values), CHANNEL_CONTROL)

func _receive(source: int, channel: int, mode: int, packet: PackedByteArray) -> void:
	# Un relais UDP local apparaît sur 127.0.0.1 pour un seul des deux pairs.
	# Le mode choisi à l’envoi pour les flux peut donc différer du nôtre.
	if channel == CHANNEL_CONTROL and mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE:
		return
	var kind := int(packet[0])
	if kind == Wire.CONTROL and channel == CHANNEL_CONTROL:
		if hosting:
			if (roster.has(source) or _pending.has(source)) and _allow(source, kind, CONTROL_BUDGET):
				_receive_client_control(source, Wire.read_control(packet))
		elif source == SERVER:
			_receive_host_control(Wire.read_control(packet))
		return
	if phase != "game":
		return
	if hosting:
		if not roster.has(source):
			return
		if kind == Wire.INPUT and channel == CHANNEL_STATE:
			if _allow(source, kind, INPUT_BUDGET):
				var parsed := Wire.read_input(packet, _epoch)
				if not parsed.is_empty():
					_apply_input(source, parsed.data, parsed.ticks)
		elif kind == Wire.VOICE and channel == CHANNEL_VOICE:
			if _allow(source, kind, VOICE_BUDGET):
				var voice := Wire.read_voice(packet, _epoch)
				if not voice.is_empty():
					var relayed := Wire.voice(_epoch, source, voice.bytes)
					_send_all(relayed, CHANNEL_VOICE, source)
					speech.emit(source, voice.bytes)
	elif source == SERVER:
		_receive_host_game(kind, channel, packet)

func _receive_client_control(source: int, values: Array) -> void:
	if _pending.has(source):
		_register(source, values)
		return
	if phase != "lobby" or values.is_empty():
		return
	match values[0]:
		"ready":
			if values.size() != 4 or not values[1] is Array:
				return
			var kit := _parse_kit(values[1])
			var skin := _integer(values[2], 0, 3)
			var pact := _integer(values[3], 0, 3)
			if not kit.is_empty() and skin >= 0 and pact >= 0:
				_set_ready(source, kit, skin, pact)
			else:
				_control_to(source, ["notice", "Composition du kit invalide."])
		"unready":
			if values.size() == 1:
				_set_unready(source)

func _register(source: int, values: Array) -> void:
	if values.size() != 5 or values[0] != "hello":
		_reject(source, "Identification du salon invalide.")
		return
	if _integer(values[1], Wire.VERSION, Wire.VERSION) == -1:
		_reject(source, "Les versions d’Il Cono del Sol sont incompatibles.")
		return
	if not values[2] is String or values[2] != _room_code:
		_reject(source, "Code du salon incorrect.")
		return
	if phase != "lobby":
		_reject(source, "La partie est en cours. Réessayez au retour au salon.")
		return
	if roster.size() >= PLAYER_LIMIT:
		_reject(source, "Le salon est complet (8 joueurs).")
		return
	var skin := _integer(values[4], 0, 3)
	if not values[3] is String or not _valid_nick(values[3]) or skin == -1:
		_reject(source, "Pseudo ou avatar invalide.")
		return
	_pending.erase(source)
	roster[source] = {"nick": values[3].strip_edges(), "skin": skin, "ready": false}
	var rows := _roster_rows()
	_control_to(source, ["welcome", source, rows])
	_send_all(Wire.control(["roster", rows]), CHANNEL_CONTROL, source)
	changed.emit()

func _reject(source: int, message: String) -> void:
	_pending.erase(source)
	_rejected[source] = Time.get_ticks_msec() + 1000
	_control_to(source, ["reject", message])
	var packet_peer := (_peer as ENetMultiplayerPeer).get_peer(source) if not web() else null
	if packet_peer != null:
		packet_peer.peer_disconnect_later()

func _receive_host_control(values: Array) -> void:
	if values.is_empty():
		return
	match values[0]:
		"welcome":
			if phase != "idle" or values.size() != 3:
				return
			var id := _integer(values[1], 2, ID_LIMIT)
			var list := _read_roster(values[2])
			if id == _peer.get_unique_id() and list.has(id) and list.has(SERVER):
				mine = id
				_hello = []
				phase = "lobby"
				_replace_roster(list)
		"reject":
			if phase == "idle" and values.size() == 2 and values[1] is String:
				_lose_connection(values[1])
		"notice":
			if values.size() == 2 and values[1] is String:
				problem.emit(values[1])
		"roster":
			if phase != "idle" and values.size() == 2:
				var list := _read_roster(values[1])
				if list.has(mine) and list.has(SERVER):
					_replace_roster(list)
		"start":
			if phase == "lobby" and values.size() == 2 and _integer(values[1], _epoch + 1, ID_LIMIT) != -1:
				_epoch = int(values[1])
				_clear_match()
				phase = "game"
				changed.emit()
				started.emit()
		"end":
			if phase == "game" and values.size() == 3 and _integer(values[1], _epoch, _epoch) != -1:
				var scores := _read_scores(values[2])
				if not scores.is_empty():
					phase = "results"
					_clear_match()
					changed.emit()
					ended.emit(scores)
		"return":
			if phase == "results" and values.size() == 3 and _integer(values[1], _epoch, _epoch) != -1:
				var list := _read_roster(values[2])
				if list.has(mine) and list.has(SERVER):
					phase = "lobby"
					_replace_roster(list)
					returned.emit()

func _receive_host_game(kind: int, channel: int, packet: PackedByteArray) -> void:
	if kind == Wire.SNAPSHOT and channel == CHANNEL_STATE:
		var parsed := Wire.read_snapshot(packet, _epoch, _state_serial)
		if parsed.is_empty():
			return
		_state_serial = parsed.serial
		var players: Dictionary = parsed.state.players
		for id: int in players.keys():
			if not roster.has(id):
				players.erase(id)
		frame.emit(parsed.state, parsed.personal)
	elif kind == Wire.EFFECT and channel == CHANNEL_CONTROL:
		var event := Wire.read_effect(packet, _epoch)
		if not event.is_empty() and (event.kind != "deny" or event.id == mine):
			effect.emit(event)
	elif kind == Wire.VOICE and channel == CHANNEL_VOICE:
		var voice := Wire.read_voice(packet, _epoch)
		if not voice.is_empty() and voice.id != mine and roster.has(voice.id):
			speech.emit(voice.id, voice.bytes)

func _validated_input(data: Dictionary) -> Dictionary:
	var move: Variant = data.get("move")
	var yaw: Variant = data.get("yaw")
	var pitch: Variant = data.get("pitch")
	var cast: Variant = data.get("cast")
	var climb: Variant = data.get("climb", false)
	if not move is Vector2 or not move.is_finite():
		return {}
	if not (yaw is float or yaw is int) or not is_finite(yaw):
		return {}
	if not (pitch is float or pitch is int) or not is_finite(pitch):
		return {}
	if not cast is int or cast < -1 or cast > 14:
		return {}
	if not climb is bool:
		return {}
	var result := {
		"move": move.limit_length(), "yaw": wrapf(yaw, -PI, PI),
		"pitch": clampf(pitch, -PI / 2.0, PI / 2.0), "cast": cast, "climb": climb,
	}
	for key: String in INPUT_FLAGS:
		if not data.get(key) is bool:
			return {}
		result[key] = data[key]
	return result

func _apply_input(source: int, data: Dictionary, ticks: Dictionary) -> void:
	var saved: Dictionary = _inputs.get(source, {
		"data": IDLE_INPUT, "ticks": EMPTY_TICKS, "punch_taken": 0, "punch_held": false,
	})
	var previous_ticks: Dictionary = saved.ticks
	if int(ticks.serial) <= int(previous_ticks.serial):
		return
	var previous: Dictionary = saved.data
	var accepted_ticks := previous_ticks.duplicate()
	accepted_ticks.serial = ticks.serial
	accepted_ticks.punch = maxi(ticks.punch, previous_ticks.punch)
	var next := data.duplicate()
	for key: String in ["jump", "dash", "cast"]:
		var fresh := int(ticks[key]) > int(previous_ticks[key])
		if fresh:
			accepted_ticks[key] = ticks[key]
		if key == "cast":
			var kit: Array = kits.get(source, [])
			next.cast = ticks.spell if fresh and kit.has(ticks.spell) else previous.cast
		else:
			next[key] = fresh or bool(previous[key])
	saved.data = next
	saved.ticks = accepted_ticks
	saved.at = Time.get_ticks_msec()
	_inputs[source] = saved

func _allow(id: int, kind: int, budget: Vector2) -> bool:
	if not _limits.has(id):
		_limits[id] = {}
	var by_kind: Dictionary = _limits[id]
	var now := Time.get_ticks_msec()
	var meter: Array = by_kind.get(kind, [now, budget.y])
	var tokens := minf(budget.y, float(meter[1]) + (now - int(meter[0])) * budget.x / 1000.0)
	var allowed := tokens >= 1.0
	by_kind[kind] = [now, tokens - 1.0 if allowed else tokens]
	return allowed

func _set_ready(id: int, kit: Array, skin: int, pact: int) -> void:
	if roster[id].ready and roster[id].skin == skin and kits.get(id) == kit and pacts.get(id) == pact:
		return
	kits[id] = kit.duplicate()
	pacts[id] = pact
	roster[id].skin = skin
	roster[id].ready = true
	_sync_roster()

func _set_unready(id: int) -> void:
	if not roster[id].ready:
		return
	kits.erase(id)
	pacts.erase(id)
	roster[id].ready = false
	_sync_roster()

func _sync_roster() -> void:
	_control_all(["roster", _roster_rows()])
	changed.emit()

func _replace_roster(next: Dictionary) -> void:
	var before := roster.keys()
	roster = next
	for id: int in before:
		if not roster.has(id):
			dropped.emit(id)
	changed.emit()

func _roster_rows() -> Array:
	var rows := []
	for id: int in roster:
		var player: Dictionary = roster[id]
		rows.append([id, player.nick, player.skin, player.ready])
	return rows

func _read_roster(rows: Variant) -> Dictionary:
	if not rows is Array or rows.size() > PLAYER_LIMIT:
		return {}
	var result := {}
	for row: Variant in rows:
		if not row is Array or row.size() != 4:
			return {}
		var id := _integer(row[0], SERVER, ID_LIMIT)
		var skin := _integer(row[2], 0, 3)
		if id == -1 or result.has(id) or skin == -1 or not row[1] is String or not _valid_nick(row[1]) or not row[3] is bool:
			return {}
		result[id] = {"nick": row[1], "skin": skin, "ready": row[3]}
	return result

func _read_scores(rows: Variant) -> Dictionary:
	if not rows is Array or rows.size() > PLAYER_LIMIT:
		return {}
	var result := {}
	for row: Variant in rows:
		if not row is Array or row.size() != 5:
			return {}
		var id := _integer(row[0], SERVER, ID_LIMIT)
		var skin := _integer(row[2], 0, 3)
		var kills := _integer(row[3], 0, 65535)
		var deaths := _integer(row[4], 0, 65535)
		if id == -1 or result.has(id) or skin == -1 or kills == -1 or deaths == -1 or not row[1] is String or not _valid_nick(row[1]):
			return {}
		result[id] = {"nick": row[1], "skin": skin, "kills": kills, "deaths": deaths}
	return result

func _parse_kit(values: Array) -> Array:
	if values.size() != 5:
		return []
	var kit := []
	for value: Variant in values:
		kit.append(_integer(value, 0, 14))
	return kit if _valid_kit(kit) else []

func _valid_kit(kit: Array) -> bool:
	if kit.size() != 5:
		return false
	var seen := {}
	for index in range(5):
		var spell: Variant = kit[index]
		if not spell is int or seen.has(spell):
			return false
		if index < 4 and (spell < 0 or spell > 11):
			return false
		if index == 4 and (spell < 12 or spell > 14):
			return false
		seen[spell] = true
	return true

func _integer(value: Variant, lower: int, upper: int) -> int:
	if not (value is int or value is float) or not is_finite(value):
		return -1
	if value < lower or value > upper or float(value) != floor(value):
		return -1
	return int(value)

func _check_room_details(port: int, code: String, nick: String, skin: int) -> bool:
	if port < 1 or port > 65535:
		return _problem("Le port doit être compris entre 1 et 65535.")
	if not _valid_code(code):
		return _problem("Le code doit contenir 1 à 12 lettres ASCII, chiffres, tirets ou soulignements.")
	if not _valid_nick(nick) or skin < 0 or skin > 3:
		return _problem("Choisissez un pseudo de 1 à 24 caractères et un avatar valide.")
	return true

func _valid_code(code: String) -> bool:
	if code.is_empty() or code.length() > 12:
		return false
	for index in range(code.length()):
		var ch := code.unicode_at(index)
		if not ((ch >= 48 and ch <= 57) or (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122) or ch == 45 or ch == 95):
			return false
	return true

func _valid_nick(nick: String) -> bool:
	var clean := nick.strip_edges()
	if clean.is_empty() or clean.length() > 24 or nick.length() > 24:
		return false
	for index in range(nick.length()):
		var ch := nick.unicode_at(index)
		if ch < 32 or (ch >= 127 and ch <= 159) or (ch >= 8232 and ch <= 8238) or (ch >= 8294 and ch <= 8297):
			return false
	return true

func _problem(message: String) -> bool:
	problem.emit(message)
	return false
