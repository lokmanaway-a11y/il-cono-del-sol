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
signal round_changed()

const Wire := preload("res://net/wire.gd")
const Spells := preload("res://sim/spells.gd")
const SERVER := 1
const PLAYER_LIMIT := 8
const TRANSPORT_LIMIT := 12
const CHANNEL_CONTROL := 1
const CHANNEL_STATE := 2
const CHANNEL_VOICE := 3
const PORT := 7777
const Invite := preload("res://net/invite.gd")
const HELLO_TIMEOUT_MS := 5000
const CONNECT_TIMEOUT_MS := 20000
const HEARTBEAT_MS := 1000
const SILENCE_MS := 10000
const INPUT_TIMEOUT_MS := 350
const INPUT_BUDGET := Vector2(90.0, 15.0)
const VOICE_BUDGET := Vector2(50.0, 5.0)
const CONTROL_BUDGET := Vector2(8.0, 6.0)
const STATE_BACKLOG_LIMIT := 8192
const VOICE_BACKLOG_LIMIT := 4096
const ID_LIMIT := 2147483647
const DANCE_COUNT := 9
# L’index 4 est réservé au mannequin d’entraînement.
const SKINS := [0, 1, 2, 3]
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
var dances := {}
var dance_allowed: Callable
var phase := "idle"
var team_mode := false
var teams := {}
var team_scores := [0, 0]
var one_life := false
var round_no := 1
var round_wins := {}
var round_winner := 0
var round_over := false
var _round_players := {}
const FastPath := preload("res://net/fast_path.gd")
var direct_allowed := false
var _paths := {}
var _recent: Array[PackedByteArray] = []
const StateStream := preload("res://net/state_stream.gd")
var _stream := StateStream.new()
var _fx_serial := 0
var _pending_fx := {}
var _dance_revision := 0
var ping_ms: int:
	get:
		if hosting: return 0
		if using_direct(SERVER): return roundi(_paths[SERVER].rtt)
		return roundi(_ping_ms)

func using_direct(id: int) -> bool:
	return _paths.has(id) and _paths[id].active

var _peer: WebSocketMultiplayerPeer
var _standby: WebSocketMultiplayerPeer
var cloud_room := false
var match_seed := 0
var _bots := false
var bots: bool:
	get: return _bots
	set(enabled): set_bots(enabled)
var _heard := {}
var _heartbeat_at := 0
var _ping_token := 0
var _ping_at := 0
var _ping_ms := -1.0
var _lost := ""
var tunnel = preload("res://net/tunnel.gd").new()

func _socket() -> WebSocketMultiplayerPeer:
	var ws := WebSocketMultiplayerPeer.new()
	ws.inbound_buffer_size = 262144
	ws.outbound_buffer_size = 262144
	ws.handshake_timeout = 20.0
	return ws


var _hello: Array
var _pending := {}
var _rejected := {}
var _roster_dirty := false
var _join_deadline := 0
var _join_address := ""
var _retry_at := 0
var _attempt := 0
var _hello_sent := false
const CloudRoute := preload("res://net/cloud_route.gd")
var _route: CloudRoute
var _handshake_until := 0
var _epoch := 0
var _state_serial := 0
var _bot_serial := 0
var _enemies := {}
var _send_ticks := EMPTY_TICKS.duplicate()
var _previous_input := {}
var _punch_down := false
var _inputs := {}
var _limits := {}
var serial: int:
	get: return _send_ticks.serial

func _init() -> void:
	add_child(tunnel)

func _ready() -> void:
	name = "Session"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	multiplayer.server_relay = false
	multiplayer.allow_object_decoding = false
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_disconnect)
	multiplayer.connection_failed.connect(_on_disconnect)

func _on_disconnect() -> void:
	if _peer != null and not hosting and _lost.is_empty():
		# Une erreur DNS ou une réponse 502 en amont de la poignée de main
		# ne signifie pas que l'hôte a quitté le salon.
		if phase == "idle" and cloud_room and not _hello_sent:
			_retry_join()
			return
		_lost = "Salon inaccessible. Vérifie le lien et que l’hôte est en ligne." if phase == "idle" else "Connexion avec l’hôte interrompue."

# Réserver le port AVANT de lancer le tunnel. Si une autre application
# écoute déjà, elle ne doit jamais être exposée par le jeu.
func prepare_cloud() -> void:
	if _peer != null or _standby != null:return
	var ws := _socket()
	if ws.create_server(PORT, "127.0.0.1") != OK:return
	_standby = ws
	_standby.refuse_new_connections = true
	tunnel.start(PORT, true)

func stop_preparation() -> void:
	tunnel.stop()
	if _standby != null:
		_standby.close()
		_standby = null

func _exit_tree() -> void:
	_close_paths()
	stop_preparation()
	if _peer != null:
		_peer.close()

func host(nick: String, skin: int, cloud := true, lan := false) -> bool:
	if not _check_profile(nick, skin):
		return false
	leave()
	if not cloud:
		stop_preparation()
	var ws := _standby
	if ws == null:
		ws = _socket()
		if ws.create_server(PORT, "*" if lan and not cloud else "127.0.0.1") != OK:
			return _problem("Le port 7777 est occupé. Ferme l’autre salon et réessaie.")
	else:
		_standby = null
		ws.refuse_new_connections = false
	mine = SERVER
	hosting = true
	cloud_room = cloud
	_bind(ws)
	if cloud and (tunnel.failed or (tunnel.link.is_empty() and tunnel.status.is_empty())):
		tunnel.start(PORT)
	if cloud:
		tunnel.activate()
	phase = "lobby"
	roster[mine] = {"nick": nick.strip_edges(), "skin": skin, "ready": false}
	changed.emit()
	return true

func join_room(address: String, nick: String, skin: int) -> bool:
	if not _check_profile(nick, skin):
		return false
	var parsed := Invite.parse(address)
	if parsed.is_empty():
		return _problem("Lien invalide. Colle le lien Cloudflare, son nom ou une IP locale.")
	leave()
	stop_preparation()
	cloud_room = parsed.address.begins_with("wss://")
	_hello = ["hello", Wire.VERSION, nick.strip_edges(), skin]
	_join_address = parsed.address
	_join_deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT_MS
	return _open_guest()

func _open_guest() -> bool:
	_attempt += 1
	_retry_at = 0
	var ws := _socket()
	var address:=_join_address
	if cloud_room:
		var hostname:=address.trim_prefix("wss://")
		IP.clear_cache(hostname)
		_handshake_until = Time.get_ticks_msec()+(2500 if _attempt==1 else 5500)
		ws.handshake_timeout = 6.
		if _attempt % 2 == 0 and address.begins_with("wss://"):
			_route = CloudRoute.new()
			add_child(_route)
			var local := _route.open(hostname)
			if not local.is_empty():address=local
	if ws.create_client(address) == OK:
		_bind(ws)
		return true
	if cloud_room:
		_retry_join()
		return true
	_reset()
	return _problem("Impossible de joindre ce salon.")

func connection_label() -> String:
	if not cloud_room or _attempt<=1:return "RECHERCHE DU SALON"
	if _route!=null:return "CLOUDFLARE    /    DNS DE SECOURS"
	return "CONNEXION CLOUDFLARE    /    ESSAI %d"%_attempt

func _retry_join() -> void:
	if not _retry_at:
		_retry_at = Time.get_ticks_msec() + mini(2200, 450 * _attempt)

func _detach_peer() -> void:
	if _route != null:
		_route.stop()
		_route.queue_free()
		_route=null
	_handshake_until=0
	var transport := _peer
	_peer = null
	if transport != null:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		transport.close()

func leave() -> void:
	if _peer == null and phase == "idle" and _join_deadline == 0:
		return
	_reset()
	changed.emit()

func ready_up(kit: Array, skin: int) -> bool:
	if phase != "lobby" or not roster.has(mine):
		return _problem("Le salon n’est pas disponible.")
	if not _valid_kit(kit) or skin not in SKINS:
		return _problem("Choisissez quatre sorts distincts et un ultime.")
	if hosting:
		_set_ready(mine, kit, skin)
	else:
		_control_to(SERVER, ["ready", kit, skin])
	return true

func unready() -> void:
	if phase != "lobby" or not roster.has(mine):
		return
	if hosting:
		_set_unready(mine)
	else:
		_control_to(SERVER, ["unready"])

func set_team_mode(enabled: bool) -> bool:
	if not hosting or phase != "lobby":
		return _problem("Seul l’hôte peut choisir le mode dans le salon.")
	if team_mode != enabled:
		team_mode = enabled
		_arrange_teams()
		_reset_ready()
		_sync_roster()
	return true

func set_one_life(enabled: bool) -> bool:
	if not hosting or phase != "lobby":
		return _problem("Seul l’hôte peut régler les vies dans le salon.")
	if one_life != enabled:
		one_life = enabled
		_reset_ready()
		_sync_roster()
	return true

func set_bots(enabled: bool) -> bool:
	if not hosting or phase != "lobby":
		return _problem("Seul l’hôte peut régler les IA dans le salon.")
	if _bots != enabled:
		_bots = enabled
		if team_mode:
			_update_bot_teams()
			_reset_ready()
		_sync_roster()
	return true

func switch_team() -> bool:
	if phase != "lobby" or not team_mode or not roster.has(mine):
		return _problem("Le changement d’équipe est disponible dans le salon par équipes.")
	if hosting:
		_switch_team(mine)
	else:
		_control_to(SERVER, ["switch_team"])
	return true

func launch() -> bool:
	if not hosting or phase != "lobby":
		return _problem("Seul l’hôte peut lancer la partie depuis le salon.")
	if roster.size() < 2:
		return _problem("Deux joueurs sont nécessaires pour lancer la partie.")
	if team_mode and not _balanced_teams(teams):
		return _problem("Répartissez les joueurs dans les deux équipes avec au plus un joueur d’écart.")
	for id: int in roster:
		if not roster[id].ready or not kits.has(id):
			return _problem("Tous les joueurs doivent être prêts.")
	_epoch += 1
	_clear_match()
	team_scores = [0, 0]
	_capture_round_players(roster, bots)
	var round_reset := _replace_round(1, {}, false, 0)
	phase = "game"
	match_seed = randi() & ID_LIMIT
	_control_all(["start", _epoch, match_seed, _room_state()])
	changed.emit()
	if round_reset:
		round_changed.emit()
	started.emit()
	return true

func update_team_scores(scores: Array) -> void:
	if not hosting or phase != "game" or not team_mode or scores == team_scores:
		return
	var valid := _read_team_scores(scores)
	if valid.is_empty():
		return
	team_scores = valid
	_control_all(["team_scores", _epoch, team_scores])
	changed.emit()

func update_round(number: int, wins: Dictionary, over: bool, winner: int) -> void:
	if not hosting or phase != "game" or not one_life or (number == round_no and wins == round_wins and over == round_over and winner == round_winner):
		return
	var rows := []
	for id: Variant in wins:
		rows.append([id, wins[id]])
	var state := _read_round(number, rows, over, winner)
	if not state.is_empty() and _replace_round(state.number, state.wins, state.over, state.winner):
		_control_all(["round", _epoch, state.number, rows, state.over, state.winner])
		round_changed.emit()

func finish(scores: Dictionary) -> void:
	if not hosting or phase != "game":
		return
	phase = "results"
	var public_scores := {}
	var rows := []
	var entrants := roster.duplicate()
	if bots:
		for id in [-2,-3]:
			entrants[id] = {"nick": "Hibari" if id == -2 else "Minato", "skin": -id}
	for id: int in entrants:
		var score: Dictionary = scores.get(id, {})
		var player: Dictionary = entrants[id]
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
	_arrange_teams()
	_reset_ready()
	team_scores = [0, 0]
	_round_players.clear()
	var round_reset := _replace_round(1, {}, false, 0)
	_clear_match()
	_control_all(["return", _epoch, _room_state()])
	changed.emit()
	if round_reset:
		round_changed.emit()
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
		_send_ticks.punch_angles = Vector2(input.yaw, input.pitch)
	elif _send_ticks.serial - int(_send_ticks.punch) >= Wire.RETRY_TICKS:
		_send_ticks.punch = 0
	_punch_down = input.punch
	if hosting:
		_apply_input(mine, input, _send_ticks)
		return
	if input != _previous_input or serial % 2 == 0:
		# Les changements partent sur le pas courant. Les commandes stables
		# sont répétées à 30 Hz pour tenir l’état et rafraîchir l’accusé.
		_send(SERVER, Wire.write_input(_epoch, input, _send_ticks), CHANNEL_STATE)
	_previous_input = input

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
			saved.follow_teleport = false
		else:
			var consumed := latest.duplicate()
			if saved.ticks.punch > saved.punch_taken:
				# Une prise doit distinguer le nouveau front du maintien précédent.
				consumed.punch = not saved.punch_held
				if consumed.punch:
					saved.punch_taken = saved.ticks.punch
					consumed.punch_angles = saved.punch_angles
			result[id] = consumed
		saved.punch_held = result[id].punch
		latest.jump = false
		latest.dash = false
		latest.cast = Spells.HIRAISHIN if saved.get("follow_teleport",false) else -1
		saved.follow_teleport = false
	return result

# Les IA sont transmises ensemble, sans recopier les objets ni les états privés.
func broadcast_enemies(enemies: Dictionary) -> void:
	if not hosting or not bots or phase != "game":
		return
	_bot_serial += 1
	var packet := Wire.snapshot(_epoch, _bot_serial, {"players": enemies})
	packet[0] = Wire.ENEMIES
	_send_all(packet, CHANNEL_STATE)

func broadcast(state: Dictionary, privates: Dictionary) -> void:
	if not hosting or phase != "game":
		return
	_state_serial += 1
	var public_state := state.duplicate()
	public_state.players = state.players.duplicate()
	for id in state.players:
		if id < 0:
			public_state.players.erase(id)
	var base := StateStream.compact(_stream.encode(_epoch, _state_serial, public_state))
	if not base.is_empty():
		for id: int in roster:
			if id == mine:
				continue
			var packet := base.duplicate()
			packet.append_array(Wire.personal(privates.get(id, {}), _inputs.get(id, {}).get("ticks", EMPTY_TICKS).serial))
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
	# Les effets publics sont aussi envoyés en fiable. Le premier exemplaire
	# suffit et les numéros permettent de reconstituer les rafales dans l'ordre.
	_fx_serial += 1
	var ordered := Wire.probe(Wire.ORDERED_FX, _fx_serial)
	ordered.append_array(packet)
	for path: FastPath in _paths.values():
		path.send(ordered)
	_send_all(ordered, CHANNEL_CONTROL)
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

func request_dance(id: int) -> bool:
	if phase != "game" or not roster.has(mine) or id < -1 or id >= DANCE_COUNT:
		return false
	if hosting:
		return _apply_dance(mine, id)
	_control_to(SERVER, ["dance", _epoch, id])
	return true

func stop_dance(peer_id: int) -> void:
	if hosting and phase == "game" and dances.erase(peer_id):
		_dance_revision += 1
		_control_all(_dance_state())

func request_dance_sync() -> void:
	if not hosting and phase == "game":
		_control_to(SERVER, ["dance_sync", _epoch])

func _apply_dance(peer_id: int, id: int) -> bool:
	if id == -1:
		stop_dance(peer_id)
		return true
	if not dance_allowed.is_valid() or not dance_allowed.call(peer_id):
		return false
	_dance_revision += 1
	dances[peer_id] = {"id": id, "serial": _dance_revision, "start": Time.get_ticks_msec() * 0.001}
	_control_all(_dance_state())
	return true

func _dance_state() -> Array:
	var now := Time.get_ticks_msec()
	var rows := []
	for peer_id: int in dances:
		var dance: Dictionary = dances[peer_id]
		rows.append([peer_id, dance.id, dance.serial, now - roundi(dance.start * 1000.0)])
	return ["dances", _epoch, _dance_revision, rows]

func _receive_dances(values: Array) -> void:
	if values.size() != 4 or _integer(values[1], _epoch, _epoch) == -1:
		return
	var revision := _integer(values[2], _dance_revision, ID_LIMIT)
	var rows: Variant = values[3]
	if revision == -1 or not rows is Array or rows.size() > roster.size():
		return
	var host_now := (Time.get_ticks_msec() - maxf(_ping_ms, 0.0) * 0.5) * 0.001
	var updated := {}
	for row: Variant in rows:
		if not row is Array or row.size() != 4:
			return
		var peer_id := _integer(row[0], SERVER, ID_LIMIT)
		var id := _integer(row[1], 0, DANCE_COUNT - 1)
		var launch := _integer(row[2], 1, revision)
		var age_ms := _integer(row[3], 0, ID_LIMIT)
		if not roster.has(peer_id) or updated.has(peer_id) or id == -1 or launch == -1 or age_ms == -1:
			return
		var previous: Dictionary = dances.get(peer_id, {})
		# Le même lancement conserve son horloge lors d’un rattrapage ou d’un changement chez un autre joueur.
		updated[peer_id] = previous if previous.get("serial", 0) == launch else {
			"id": id, "serial": launch, "start": host_now - age_ms * 0.001,
		}
	dances = updated
	_dance_revision = revision

func _physics_process(_delta: float) -> void:
	# Le scrutage automatique de Godot a lieu sur l’image de rendu. Lire aussi
	# avant la simulation pour que la réception ne dépende pas de sa cadence.
	if _peer != null and phase == "game":
		multiplayer.poll()
		_poll_paths()

func _process(_delta: float) -> void:
	if _standby != null:_standby.poll()
	_poll_paths()
	var now := Time.get_ticks_msec()
	if not _lost.is_empty():
		_lose_connection(_lost)
		return
	if _join_deadline and phase == "idle":
		if now >= _join_deadline:
			_lose_connection("Cloudflare inaccessible après 20 s. Vérifie que le lien est toujours actif." if cloud_room else "Délai de connexion dépassé (20 s). Vérifie le lien et le salon.")
		elif _retry_at:
			# Détacher hors du signal de Godot. Le délai initial reste inchangé.
			_detach_peer()
			if now >= _retry_at:_open_guest()
		elif cloud_room and not _hello_sent and now>=_handshake_until:
			_retry_join()
		return
	if _peer == null:
		return
	if hosting:
		if _roster_dirty:
			_roster_dirty = false
			_sync_roster()
		for id: int in _pending.keys():
			if now >= _pending[id]:
				_reject(id, "Délai d’identification dépassé.")
		for id: int in _rejected.keys():
			if now >= _rejected[id]:
				_rejected.erase(id)
				_disconnect(id)
	elif phase == "idle":return
	if now >= _heartbeat_at:
		_heartbeat_at = now + HEARTBEAT_MS
		for id: int in _heard.keys():
			if now - _heard[id] >= SILENCE_MS:
				if not hosting:
					_lose_connection("L’hôte ne répond plus depuis 10 secondes.")
					return
				_disconnect(id)
			elif id in multiplayer.get_peers():
				if hosting:
					_heartbeat.rpc_id(id)
				elif _ping_at == 0 or now - _ping_at >= 3000:
					_ping_token = (_ping_token + 1) & 0xFFFFFFFF
					_ping_at = now
					_send(id, Wire.probe(Wire.PING, _ping_token), CHANNEL_CONTROL)

@rpc("any_peer", "call_remote", "reliable")
func _heartbeat() -> void:
	var source := multiplayer.get_remote_sender_id()
	if _heard.has(source) and _allow(source, 0, Vector2(2, 3)):
		_heard[source] = Time.get_ticks_msec()

func _bind(transport: WebSocketMultiplayerPeer) -> void:
	_peer = transport
	multiplayer.multiplayer_peer = transport

func _disconnect(id: int) -> void:
	if not hosting or _peer == null:return
	_peer.disconnect_peer(id, true)
	_peer_disconnected(id)

func _peer_connected(id: int) -> void:
	if _peer != null:
		var socket := _peer.get_peer(id)
		if socket != null and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			socket.set_no_delay(true)
	if hosting:
		if _pending.size() + roster.size() + _rejected.size() >= TRANSPORT_LIMIT + 1:
			_disconnect.call_deferred(id)
			return
		_pending[id] = Time.get_ticks_msec() + HELLO_TIMEOUT_MS
	elif id == SERVER:
		_hello_sent = true
		_retry_at = 0
		_control_to(SERVER, _hello)

func _peer_disconnected(id: int) -> void:
	if _paths.has(id):
		_paths[id].close()
		_paths.erase(id)
	_heard.erase(id)
	_pending.erase(id)
	_rejected.erase(id)
	_limits.erase(id)
	if not hosting or not roster.has(id):
		return
	roster.erase(id)
	kits.erase(id)
	_inputs.erase(id)
	stop_dance(id)
	if phase == "lobby" and team_mode:
		_arrange_teams()
		_reset_ready()
	dropped.emit(id)
	_roster_dirty = true

func _reset() -> void:
	_close_paths()
	tunnel.stop()
	cloud_room = false
	_bots = false
	_lost = ""
	_detach_peer()
	mine = 0
	hosting = false
	phase = "idle"
	roster = {}
	kits = {}
	team_mode = false
	teams = {}
	team_scores = [0, 0]
	one_life = false
	_round_players.clear()
	_replace_round(1, {}, false, 0)
	_hello = []
	_pending.clear()
	_rejected.clear()
	_roster_dirty = false
	_limits.clear()
	_heard.clear()
	_heartbeat_at = 0
	_ping_token = 0
	_ping_at = 0
	_ping_ms = -1.0
	_join_deadline = 0
	_join_address = ""
	_hello_sent = false
	_retry_at = 0
	_attempt = 0
	_epoch = 0
	_clear_match()

func _clear_match() -> void:
	_stream.clear()
	_recent.clear()
	_fx_serial = 0
	_pending_fx.clear()
	_dance_revision = 0
	dances.clear()
	_send_ticks = EMPTY_TICKS.duplicate()
	_previous_input.clear()
	_punch_down = false
	_state_serial = 0
	_bot_serial = 0
	_enemies = {}
	_inputs.clear()

func _lose_connection(message: String) -> void:
	_reset()
	changed.emit()
	problem.emit(message)

func _send(id: int, bytes: PackedByteArray, channel: int) -> void:
	if _peer == null or id not in multiplayer.get_peers():
		return
	var socket := _peer.get_peer(id)
	if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if channel == CHANNEL_STATE and using_direct(id):
		var live := bytes
		if not hosting and bytes[0] == Wire.INPUT:
			# Retrouver la visée exacte du front si un des deux datagrammes
			# précédents manque. Les répétitions ne rejouent jamais un coup.
			live = PackedByteArray([Wire.RECENT_INPUT])
			for previous in _recent:
				live.append_array(previous)
			live.append_array(bytes)
			_recent.push_back(bytes)
			if _recent.size() > 2:
				_recent.pop_front()
		if _paths[id].send_state(live):
			return
	elif not hosting and channel == CHANNEL_STATE:
		_recent.clear()
	if channel != CHANNEL_CONTROL:
		var limit := VOICE_BACKLOG_LIMIT if channel == CHANNEL_VOICE else STATE_BACKLOG_LIMIT
		if socket.get_current_outbound_buffered_amount() >= limit:
			return
	if hosting:
		_from_host.rpc_id(id, bytes)
	else:
		_to_host.rpc_id(SERVER, bytes)

@rpc("any_peer", "call_remote", "reliable")
func _to_host(packet: PackedByteArray) -> void:
	if hosting and not packet.is_empty() and packet.size() <= Wire.CONTROL_LIMIT:
		_receive(multiplayer.get_remote_sender_id(), packet)

@rpc("authority", "call_remote", "reliable")
func _from_host(packet: PackedByteArray) -> void:
	if not hosting and multiplayer.get_remote_sender_id() == SERVER and not packet.is_empty() and packet.size() <= Wire.CONTROL_LIMIT:
		_receive(SERVER, packet)

func _send_all(bytes: PackedByteArray, channel: int, except: int = 0) -> void:
	for id: int in roster:
		if id != mine and id != except:
			_send(id, bytes, channel)

func _control_to(id: int, values: Array) -> void:
	_send(id, Wire.control(values), CHANNEL_CONTROL)

func _control_all(values: Array) -> void:
	_send_all(Wire.control(values), CHANNEL_CONTROL)

func _receive(source: int, packet: PackedByteArray) -> void:
	var kind := int(packet[0])
	if kind == Wire.SIGNALING:
		if direct_allowed and _heard.has(source) and _allow(source, kind, Vector2(0, 24)):
			_signal_route(source, Wire.read_control(packet))
		return
	if kind in [Wire.CHECK, Wire.ACK]:
		if _paths.has(source):
			_paths[source].probe(packet, false)
		return
	if kind in [Wire.PING, Wire.PONG]:
		_receive_probe(source, kind, packet)
		return
	if kind == Wire.CONTROL:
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
		if kind == Wire.INPUT:
			if _allow(source, kind, INPUT_BUDGET):
				var parsed := Wire.read_input(packet, _epoch)
				if not parsed.is_empty():
					# Seul l’hôte applique les commandes et résout les collisions et les touches.
					_apply_input(source, parsed.data, parsed.ticks)
		elif kind == Wire.VOICE:
			if _allow(source, kind, VOICE_BUDGET):
				var voice := Wire.read_voice(packet, _epoch)
				if not voice.is_empty():
					var relayed := Wire.voice(_epoch, source, voice.bytes)
					_send_all(relayed, CHANNEL_VOICE, source)
					speech.emit(source, voice.bytes)
	elif source == SERVER:
		_receive_host_game(kind, packet)

func _receive_probe(source: int, kind: int, packet: PackedByteArray) -> void:
	if packet.size() != Wire.PROBE_SIZE or not _heard.has(source):
		return
	var token := packet.decode_u32(1)
	var now := Time.get_ticks_msec()
	if hosting and kind == Wire.PING and _allow(source, kind, Vector2(2, 3)):
		_heard[source] = now
		_send(source, Wire.probe(Wire.PONG, token), CHANNEL_CONTROL)
	elif not hosting and source == SERVER and kind == Wire.PONG and _ping_at > 0 and token == _ping_token:
		var elapsed := float(now - _ping_at)
		_ping_ms = elapsed if _ping_ms < 0.0 else lerpf(_ping_ms, elapsed, 0.25)
		_ping_at = 0
		_heard[source] = now

func _receive_client_control(source: int, values: Array) -> void:
	if _pending.has(source):
		_register(source, values)
		return
	if values.is_empty():
		return
	if phase == "game":
		if values.size() == 2 and values[0] == "dance_sync" and _integer(values[1], _epoch, _epoch) != -1:
			_control_to(source, _dance_state())
		elif values.size() == 3 and values[0] == "dance" and _integer(values[1], _epoch, _epoch) != -1:
			var requested: Variant = values[2]
			var id := _integer(requested, 0, DANCE_COUNT - 1)
			if id >= 0 or ((requested is int or requested is float) and requested == -1):
				_apply_dance(source, id)
		return
	if phase != "lobby":
		return
	match values[0]:
		"ready":
			if values.size() != 3 or not values[1] is Array:
				return
			var kit := _parse_kit(values[1])
			var skin := _skin(values[2])
			if not kit.is_empty() and skin >= 0:
				_set_ready(source, kit, skin)
			else:
				_control_to(source, ["notice", "Composition du kit invalide."])
		"unready":
			if values.size() == 1:
				_set_unready(source)
		"switch_team":
			if values.size() == 1 and team_mode and roster.has(source):
				_switch_team(source)

func _register(source: int, values: Array) -> void:
	if values.size() != 4 or values[0] != "hello":
		_reject(source, "Identification du salon invalide.")
		return
	if _integer(values[1], Wire.VERSION, Wire.VERSION) == -1:
		_reject(source, "Les versions d’Il Cono del Sol sont incompatibles.")
		return
	if phase != "lobby":
		_reject(source, "La partie est en cours. Réessayez au retour au salon.")
		return
	if roster.size() >= PLAYER_LIMIT:
		_reject(source, "Le salon est complet (8 joueurs).")
		return
	var skin := _skin(values[3])
	if not values[2] is String or not _valid_nick(values[2]) or skin == -1:
		_reject(source, "Pseudo ou avatar invalide.")
		return
	_pending.erase(source)
	_heard[source] = Time.get_ticks_msec()
	roster[source] = {"nick": values[2].strip_edges(), "skin": skin, "ready": false}
	if team_mode:
		_arrange_teams()
		_reset_ready()
	var room := _room_state()
	_control_to(source, ["welcome", source, room])
	_send_all(Wire.control(["roster", room]), CHANNEL_CONTROL, source)
	changed.emit()

func _reject(source: int, message: String) -> void:
	_pending.erase(source)
	_rejected[source] = Time.get_ticks_msec() + 1000
	_control_to(source, ["reject", message])

func _receive_host_control(values: Array) -> void:
	if values.is_empty():
		return
	match values[0]:
		"welcome":
			if phase != "idle" or values.size() != 3:
				return
			var id := _integer(values[1], 2, ID_LIMIT)
			var room := _read_room(values[2], id)
			if id == _peer.get_unique_id() and not room.is_empty():
				mine = id
				_heard[SERVER] = Time.get_ticks_msec()
				_hello = []
				_join_deadline = 0
				_join_address = ""
				phase = "lobby"
				_replace_room(room)
				if direct_allowed:
					_negotiate(SERVER, "request")
		"reject":
			if phase == "idle" and values.size() == 2 and values[1] is String:
				_lost = values[1].left(160)
		"notice":
			if values.size() == 2 and values[1] is String:
				problem.emit(values[1])
		"roster":
			if phase != "idle" and values.size() == 2:
				var room := _read_room(values[1], mine, phase != "lobby")
				if not room.is_empty():
					_replace_room(room)
		"start":
			if phase != "lobby" or values.size() != 4 or _integer(values[1], _epoch + 1, ID_LIMIT) == -1 or _integer(values[2], 0, ID_LIMIT) == -1:
				return
			var room := _read_room(values[3], mine)
			if room.is_empty() or room.roster.size() < 2:
				return
			if room.team_mode and not _balanced_teams(room.teams):
				return
			for player: Dictionary in room.roster.values():
				if not player.ready:
					return
			match_seed = int(values[2])
			_epoch = int(values[1])
			_clear_match()
			team_scores = [0, 0]
			_capture_round_players(room.roster, room.bots)
			var round_reset := _replace_round(1, {}, false, 0)
			phase = "game"
			_replace_room(room)
			if round_reset:
				round_changed.emit()
			started.emit()
			request_dance_sync()
		"dances":
			if phase == "game":
				_receive_dances(values)
		"team_scores":
			if phase == "game" and team_mode and values.size() == 3 and _integer(values[1], _epoch, _epoch) != -1:
				var scores := _read_team_scores(values[2])
				if not scores.is_empty() and scores != team_scores:
					team_scores = scores
					changed.emit()
		"round":
			if phase == "game" and one_life and values.size() == 6 and _integer(values[1], _epoch, _epoch) != -1:
				var state := _read_round(values[2], values[3], values[4], values[5])
				if not state.is_empty() and _replace_round(state.number, state.wins, state.over, state.winner):
					round_changed.emit()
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
				var room := _read_room(values[2], mine)
				if not room.is_empty():
					phase = "lobby"
					team_scores = [0, 0]
					_round_players.clear()
					var round_reset := _replace_round(1, {}, false, 0)
					_replace_room(room)
					if round_reset:
						round_changed.emit()
					returned.emit()

func _receive_host_game(kind: int, packet: PackedByteArray) -> void:
	if kind == Wire.SNAPSHOT or kind == Wire.COMPACT:
		if kind == Wire.COMPACT:
			packet = StateStream.expand(packet)
		var parsed := _stream.decode(packet, _epoch, _state_serial)
		if parsed.is_empty():
			return
		_state_serial = parsed.serial
		var players: Dictionary = parsed.state.players
		for id: int in players.keys():
			if not roster.has(id):
				players.erase(id)
		players.merge(_enemies)
		frame.emit(parsed.state, parsed.personal)
	elif kind == Wire.ENEMIES and bots:
		packet.append_array(Wire.personal({}))
		var parsed := Wire.read_snapshot(packet, _epoch, _bot_serial)
		if parsed.is_empty():
			return
		for id in parsed.state.players:
			if id not in [-2, -3]:
				return
		_bot_serial = parsed.serial
		_enemies = parsed.state.players
	elif kind == Wire.ORDERED_FX:
		_receive_effect(packet)
	elif kind == Wire.EFFECT:
		var event := Wire.read_effect(packet, _epoch)
		if not event.is_empty() and (event.kind != "deny" or event.id == mine):
			effect.emit(event)
	elif kind == Wire.VOICE:
		var voice := Wire.read_voice(packet, _epoch)
		if not voice.is_empty() and voice.id != mine and roster.has(voice.id):
			speech.emit(voice.id, voice.bytes)

func _receive_effect(packet: PackedByteArray) -> void:
	if packet.size() < 5 + Wire.FX_HEADER or packet[5] != Wire.EFFECT:
		return
	var number := packet.decode_u32(1)
	if number <= _fx_serial or number > _fx_serial + 128 or _pending_fx.has(number):
		return
	var event := Wire.read_effect(packet.slice(5), _epoch)
	if event.is_empty() or event.kind == "deny":
		return
	_pending_fx[number] = event
	while _pending_fx.has(_fx_serial + 1):
		_fx_serial += 1
		var next: Dictionary = _pending_fx[_fx_serial]
		_pending_fx.erase(_fx_serial)
		effect.emit(next)

func _poll_paths() -> void:
	if _paths.is_empty():
		return
	for path: FastPath in _paths.values():
		path.poll()

func _close_paths() -> void:
	for path: FastPath in _paths.values():
		path.close()
	_paths.clear()

func _negotiate(id: int, step: String) -> void:
	var request := Wire.control([step])
	request[0] = Wire.SIGNALING
	_send(id, request, CHANNEL_CONTROL)

func _signal_route(id: int, payload: Array) -> void:
	if _paths.has(id):
		_paths[id].rtc.accept(payload)
		return
	if payload != (["request"] if hosting else ["begin"]):
		return
	if hosting:
		_negotiate(id, "begin")
	var path := FastPath.new()
	_paths[id] = path
	path.relay.connect(_relay_packet.bind(id))
	path.live.connect(_live_packet.bind(id))
	path.start(hosting, cloud_room)

func _relay_packet(packet: PackedByteArray, id: int) -> void:
	_send(id, packet, CHANNEL_CONTROL)

func _live_packet(packet: PackedByteArray, id: int) -> void:
	# La liaison est liée à l'identité du RPC de négociation. Aucun message
	# de salon, de voix ou de résultat n'est accepté sur ce canal.
	if phase != "game" or not _heard.has(id) or packet.is_empty():
		return
	if hosting:
		if packet[0] != Wire.RECENT_INPUT or packet.size() - 1 not in [Wire.INPUT_SIZE, 2 * Wire.INPUT_SIZE, 3 * Wire.INPUT_SIZE]:
			return
		if not _allow(id, Wire.RECENT_INPUT, INPUT_BUDGET):
			return
		for i in range(1, packet.size(), Wire.INPUT_SIZE):
			if packet[i] == Wire.INPUT and packet.decode_u32(i + 5) > int(_inputs.get(id, {}).get("ticks", EMPTY_TICKS).serial):
				_receive(id, packet.slice(i, i + Wire.INPUT_SIZE))
	elif id == SERVER and packet[0] in [Wire.SNAPSHOT, Wire.COMPACT, Wire.ENEMIES, Wire.ORDERED_FX]:
		_receive_host_game(packet[0], packet)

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
	if not cast is int or cast < -1 or cast > Spells.THROW_KUNAI:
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
	if int(ticks.serial) <= int(previous_ticks.serial) or int(ticks.serial) > int(previous_ticks.serial) + 900:
		return
	var previous: Dictionary = saved.data
	var accepted_ticks := previous_ticks.duplicate()
	accepted_ticks.serial = ticks.serial
	if ticks.punch > previous_ticks.punch:
		accepted_ticks.punch = ticks.punch
		saved.punch_angles = ticks.get("punch_angles", Vector2(data.yaw, data.pitch))
	var next := data.duplicate()
	for key: String in ["jump", "dash", "cast"]:
		var fresh := int(ticks[key]) > int(previous_ticks[key])
		if fresh:
			accepted_ticks[key] = ticks[key]
		if key == "cast":
			var kit: Array = kits.get(source, [])
			var required_spell: int = Spells.HIRAISHIN if ticks.spell == Spells.THROW_KUNAI else ticks.spell
			next.cast = ticks.spell if fresh and kit.has(required_spell) else previous.cast
		else:
			next[key] = fresh or bool(previous[key])
	# Si le lancer et la téléportation arrivent ensemble après une variation
	# de latence, conserver le lancer sur ce pas et le saut sur le suivant.
	if previous.cast == Spells.THROW_KUNAI and next.cast == Spells.HIRAISHIN:
		next.cast = Spells.THROW_KUNAI
		saved.follow_teleport = true
	# Deux messages peuvent arriver pendant le même pas physique. Le sort
	# garde l’orientation exacte du front, même si la souris a bougé depuis.
	if previous.cast >= 0 and next.cast == previous.cast:
		next.yaw = previous.yaw
		next.pitch = previous.pitch
		next.alt = previous.alt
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

func _set_ready(id: int, kit: Array, skin: int) -> void:
	if roster[id].ready and roster[id].skin == skin and kits.get(id) == kit:
		return
	kits[id] = kit.duplicate()
	roster[id].skin = skin
	roster[id].ready = true
	_sync_roster()

func _set_unready(id: int) -> void:
	if not roster[id].ready:
		return
	kits.erase(id)
	roster[id].ready = false
	_sync_roster()

func _reset_ready() -> void:
	kits.clear()
	for player: Dictionary in roster.values():
		player.ready = false

func _switch_team(id: int) -> void:
	teams[id] = 3 - teams[id]
	_reset_ready()
	_sync_roster()

func _human_team_counts(assignments: Dictionary) -> Vector2i:
	var counts := Vector2i.ZERO
	for id: int in assignments:
		if id > 0:
			counts[int(assignments[id]) - 1] += 1
	return counts

func _balanced_teams(assignments: Dictionary) -> bool:
	var counts := _human_team_counts(assignments)
	return counts.x > 0 and counts.y > 0 and absi(counts.x - counts.y) <= 1

func _arrange_teams() -> void:
	var previous := teams
	teams = {}
	if not team_mode:
		return
	for id: int in roster:
		if previous.has(id):
			teams[id] = previous[id]
	var counts := _human_team_counts(teams)
	for id: int in roster:
		if not teams.has(id):
			var side := 0 if counts.x <= counts.y else 1
			teams[id] = side + 1
			counts[side] += 1
	# Rééquilibrer d’abord les derniers arrivés si un départ vide un côté.
	var ids := roster.keys()
	ids.reverse()
	for id: int in ids:
		if absi(counts.x - counts.y) <= 1:
			break
		var larger := 0 if counts.x > counts.y else 1
		if teams[id] == larger + 1:
			teams[id] = 2 - larger
			counts[larger] -= 1
			counts[1 - larger] += 1
	_update_bot_teams()

func _update_bot_teams() -> void:
	if bots:
		teams[-2] = 1
		teams[-3] = 2
	else:
		teams.erase(-2)
		teams.erase(-3)

func _sync_roster() -> void:
	_roster_dirty = false
	_control_all(["roster", _room_state()])
	changed.emit()

func _replace_room(room: Dictionary) -> void:
	var before := roster.keys()
	roster = room.roster
	team_mode = room.team_mode
	one_life = room.one_life
	_bots = room.bots
	teams = room.teams
	for id: int in before:
		if not roster.has(id):
			dances.erase(id)
			dropped.emit(id)
	changed.emit()

func _room_state() -> Array:
	var assignments := []
	for id: int in teams:
		assignments.append([id, teams[id]])
	return [_roster_rows(), team_mode, one_life, bots, assignments]

func _read_room(value: Variant, expected_id: int, frozen := false) -> Dictionary:
	if not value is Array or value.size() != 5 or not value[1] is bool or not value[2] is bool or not value[3] is bool or not value[4] is Array:
		return {}
	var list := _read_roster(value[0])
	if not list.has(expected_id) or not list.has(SERVER):
		return {}
	var grouped: bool = value[1]
	var survival: bool = value[2]
	var with_bots: bool = value[3]
	var rows: Array = value[4]
	var assignments := {}
	if rows.size() > PLAYER_LIMIT + 2 or (not grouped and not rows.is_empty()):
		return {}
	for row: Variant in rows:
		if not row is Array or row.size() != 2:
			return {}
		var id := _integer(row[0], -3, ID_LIMIT)
		var team := _integer(row[1], 1, 2)
		if id in [-1, 0] or team == -1 or assignments.has(id):
			return {}
		if id < 0 and (not with_bots or team != -id - 1):
			return {}
		assignments[id] = team
	if frozen:
		if grouped != team_mode or survival != one_life or with_bots != bots or assignments != teams:
			return {}
		for id: int in list:
			if not roster.has(id):
				return {}
	elif grouped:
		if assignments.size() != list.size() + (2 if with_bots else 0):
			return {}
		if with_bots and (not assignments.has(-2) or not assignments.has(-3)):
			return {}
		for id: int in list:
			if not assignments.has(id):
				return {}
	return {"roster": list, "team_mode": grouped, "one_life": survival, "bots": with_bots, "teams": assignments}

func _read_team_scores(value: Variant) -> Array:
	if not value is Array or value.size() != 2:
		return []
	var first := _integer(value[0], 0, Wire.TEAM_SCORE_LIMIT)
	var second := _integer(value[1], 0, Wire.TEAM_SCORE_LIMIT)
	return [first, second] if first >= 0 and second >= 0 else []

func _capture_round_players(players: Dictionary, with_bots: bool) -> void:
	_round_players.clear()
	for id: int in players:
		_round_players[id] = true
	if with_bots:
		_round_players[-2] = true
		_round_players[-3] = true

func _valid_round_contender(id: int) -> bool:
	return id in [1, 2] if team_mode else _round_players.has(id)

func _read_round(number: Variant, rows: Variant, over: Variant, winner: Variant) -> Dictionary:
	var rounds := 3 if team_mode else 5
	var wins_needed := 2 if team_mode else 3
	var index := _integer(number, 1, rounds)
	var victor := _integer(winner, -3, ID_LIMIT)
	if index == -1 or victor == -1 or not over is bool or not rows is Array:
		return {}
	if victor != 0 and (not over or not _valid_round_contender(victor)):
		return {}
	if rows.size() > (2 if team_mode else _round_players.size()):
		return {}
	var wins := {}
	var total := 0
	for row: Variant in rows:
		if not row is Array or row.size() != 2:
			return {}
		var id := _integer(row[0], -3, ID_LIMIT)
		var count := _integer(row[1], 0, wins_needed)
		if not _valid_round_contender(id) or wins.has(id) or count == -1:
			return {}
		wins[id] = count
		total += count
	if total > index - int(not over) or (victor != 0 and wins.get(victor, 0) == 0):
		return {}
	return {"number": index, "wins": wins, "over": over, "winner": victor}

func _replace_round(number: int, wins: Dictionary, over: bool, winner: int) -> bool:
	if number == round_no and wins == round_wins and over == round_over and winner == round_winner:
		return false
	round_no = number
	round_wins = wins
	round_over = over
	round_winner = winner
	return true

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
		var skin := _skin(row[2])
		if id == -1 or result.has(id) or skin == -1 or not row[1] is String or not _valid_nick(row[1]) or not row[3] is bool:
			return {}
		result[id] = {"nick": row[1], "skin": skin, "ready": row[3]}
	return result

func _read_scores(rows: Variant) -> Dictionary:
	if not rows is Array or rows.size() > PLAYER_LIMIT + 2:
		return {}
	var result := {}
	for row: Variant in rows:
		if not row is Array or row.size() != 5:
			return {}
		var id := _integer(row[0], -3, ID_LIMIT)
		if id not in roster and not (bots and id in [-2, -3]):return {}
		var skin := _skin(row[2])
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
		kit.append(_integer(value, 0, Spells.CD.size() - 1))
	return kit if _valid_kit(kit) else []

func _valid_kit(kit: Array) -> bool:
	if kit.size() != 5:
		return false
	var seen := {}
	for index in range(5):
		var spell: Variant = kit[index]
		if not spell is int or spell < 0 or spell >= Spells.CD.size() or seen.has(spell):
			return false
		if (index == 4) != Spells.ULTIMATES.has(spell):
			return false
		seen[spell] = true
	return true

func _integer(value: Variant, lower: int, upper: int) -> int:
	if not (value is int or value is float) or not is_finite(value):
		return -1
	if value < lower or value > upper or float(value) != floor(value):
		return -1
	return int(value)

func _skin(value: Variant) -> int:
	var id := _integer(value, 0, 3)
	return id if id in SKINS else -1

func _check_profile(nick: String, skin: int) -> bool:
	if not _valid_nick(nick) or skin not in SKINS:
		return _problem("Choisissez un pseudo de 1 à 24 caractères et un avatar valide.")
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
