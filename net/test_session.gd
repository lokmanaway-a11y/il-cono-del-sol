extends SceneTree

const Session := preload("res://net/session.gd")
const Wire := preload("res://net/wire.gd")
const Spells := preload("res://sim/spells.gd")
const KIT_HOST := [0, 1, 2, Spells.HIRAISHIN, 12]
const KIT_A := [4, Spells.CELESTIAL, Spells.HIRAISHIN, Spells.BARRAGE, Spells.ASTRE]
const KIT_B := [8, 9, 10, 11, 14]

var session := Session.new()
var role := ""
var failures := 0
var starts := 0
var replays := 0
var private_frames := 0
var notices: Array[String] = []
var events: Array[Dictionary] = []
var heard := {}
var exits: Array[int] = []
var scores := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	root.add_child(session)
	session.started.connect(func() -> void: starts += 1)
	session.returned.connect(func() -> void: replays += 1)
	session.ended.connect(func(value: Dictionary) -> void: scores = value)
	session.problem.connect(func(message: String) -> void: notices.append(message))
	session.effect.connect(func(event: Dictionary) -> void: events.append(event))
	session.speech.connect(func(id: int, data: PackedByteArray) -> void: heard[id] = data)
	session.dropped.connect(func(id: int) -> void: exits.append(id))
	if role in ["host", "a", "b"]:
		session.frame.connect(_check_frame)
	if role == "host":
		await _host()
	elif role in ["malformed", "outdated", "late", "overflow"]:
		await _rejected()
	elif role == "capacity":
		await _capacity()
	elif role.begins_with("seat"):
		await _seat()
	else:
		await _client()
	session.leave()
	print("%s %s" % [role, "OK" if failures == 0 else "ÉCHEC"])
	quit(int(failures > 0))

func _host() -> void:
	if not _check(session.host("Hôte", 0, false), "ouverture WebSocket en boucle locale"):
		return
	print("LISTENING")
	_check(session.ping_ms == 0, "trajet local de l’hôte")
	_check(not session.launch(), "le minimum de deux joueurs")
	_check(session.ready_up(KIT_HOST, 0), "kit hôte")
	if not await _until(func() -> bool: return session.kits.size() == 3, "les deux clients prêts"):
		return
	var id_a := _id_named("Ariane")
	var id_b := _id_named("Basile")
	_check(session.kits[id_a] == KIT_A and session.kits[id_b] == KIT_B, "les seuls kits reçus sont valides")
	_check(session.launch(), "lancement côté hôte")
	var local: Dictionary = Session.IDLE_INPUT.duplicate()
	local.climb = true
	local.jump = true
	session.send_input(local)
	var local_once: Dictionary = session.take_inputs()[1]
	var local_held: Dictionary = session.take_inputs()[1]
	_check(local_once.jump and local_once.climb and not local_held.jump and local_held.climb,
		"saut ponctuel et escalade maintenue chez l’hôte")
	local.jump = false
	local.cast = Spells.THROW_KUNAI
	session.send_input(local)
	local.cast = Spells.HIRAISHIN
	session.send_input(local)
	_check(session.take_inputs()[1].cast == Spells.THROW_KUNAI and session.take_inputs()[1].cast == Spells.HIRAISHIN \
		and session.take_inputs()[1].cast == -1, "kunai et téléportation rapprochés")
	print("MATCH")
	var cast_count := 0
	var new_casts: Array[int] = []
	var jump_count := 0
	var dash_count := 0
	var a_presses := 0
	var a_held := false
	var b_punch_frames := 0
	var climb_frames := 0
	var climb_released := false
	var climb_resumed := false
	var moved := false
	var emitted := false
	# Même cadence que main.gd. Un état bref entre deux instantanés doit
	# être observé par la simulation, même sans image réseau intermédiaire.
	var tick := 0
	var end_at := Time.get_ticks_msec() + 1800
	while Time.get_ticks_msec() < end_at:
		var inputs: Dictionary = session.take_inputs()
		var first: Dictionary = inputs[id_a]
		var second: Dictionary = inputs[id_b]
		cast_count += int(first.cast == 4)
		if first.cast >= Spells.HIRAISHIN:
			new_casts.append(first.cast)
		jump_count += int(first.jump)
		dash_count += int(first.dash)
		moved = moved or (first.move.y < -0.49 and first.punch)
		if first.climb:
			climb_frames += 1
			climb_resumed = climb_resumed or climb_released
		elif climb_frames > 0 and first.move.y < -0.49:
			climb_released = true
		a_presses += int(first.punch and not a_held)
		a_held = first.punch
		b_punch_frames += int(second.punch)
		_check(second.cast == -1 and not second.dash and second.move == Vector2.ZERO, "entrée invalide rejetée")
		_check(not second.climb, "escalade désactivée par défaut")
		if tick % 3 == 0:
			_publish(id_a, id_b)
		tick += 1
		if not emitted and private_frames >= 3:
			emitted = true
			session.send_fx(_event("deny", id_a, "Accès individuel A"))
			session.send_fx(_event("deny", 1, "Accès individuel hôte"))
			session.send_voice(PackedByteArray([31]))
		await physics_frame
	_check(moved, "mouvement et coup continus reçus")
	_check(a_presses == 2, "le maintien et le clic bref donnent deux appuis reçus (reçu %d)" % a_presses)
	_check(b_punch_frames == 1, "un appui bref perdu est rejoué une fois au relâchement")
	_check(cast_count == 1 and jump_count == 1 and dash_count == 1, "impulsions répétées dédupliquées")
	_check(new_casts == [Spells.BARRAGE, Spells.THROW_KUNAI, Spells.HIRAISHIN, Spells.ASTRE],
		"barrage, lancer de kunai, téléportation et astre distingués et dédupliqués")
	_check(climb_frames > 1 and climb_released and climb_resumed, "maintien, relâchement et reprise de l’escalade (%d pas, relâchement %s, reprise %s)" % [climb_frames,climb_released,climb_resumed])
	var idle: Dictionary = session.take_inputs()[id_a]
	_check(idle.move == Vector2.ZERO and not idle.climb, "arrêt après perte prolongée d’entrées")
	_check(heard.get(id_a) == PackedByteArray([41]), "voix de A reçue par l’hôte")
	_check(heard.get(id_b) == PackedByteArray([51]), "voix de B attribuée par l’hôte")
	_check(events.size() == 1 and events[0].msg == "Accès individuel hôte", "événement A opaque à l’hôte local")
	# Les derniers effets et le classement doivent arriver dans le même ordre.
	for event: Dictionary in _public_effects(id_a):
		session.send_fx(event)
	session.finish({id_a: {"kills": 2, "deaths": 1, "cd": [9.0]}, id_b: {"kills": 1, "deaths": 2}})
	_check(scores[id_a].kills == 2 and not scores[id_a].has("cd"), "score public final")
	_check(session.rematch() and session.kits.is_empty(), "rejouer réinitialise les kits")
	_check(session.ready_up(KIT_HOST, 0), "kit hôte au deuxième tour")
	if not await _until(func() -> bool: return session.kits.size() == 3, "tous prêts au deuxième tour"):
		return
	_check(session.launch() and starts == 2, "lancement du deuxième tour")
	await create_timer(0.18).timeout
	var newest: Dictionary = session.take_inputs()
	_check(newest[id_b].move == Vector2.ZERO and not newest[id_b].punch and not newest[id_b].climb,
		"ancien numéro de partie rejeté")
	await _until(func() -> bool: return exits.has(id_a), "déconnexion de A signalée")
	_check(not session.roster.has(id_a) and not session.kits.has(id_a), "déconnexion nettoyée")
	await create_timer(0.35).timeout

func _client() -> void:
	var is_a := role == "a"
	var nick := "Ariane" if is_a else "Basile"
	var kit := KIT_A if is_a else KIT_B
	var skin := 3 if is_a else 2
	_check(not session.join_room("127.0.0.1", nick, 5), "ancien avatar hors sélection refusé localement")
	_check(session.join_room("127.0.0.1", nick, skin), "connexion WebSocket")
	if not await _until(func() -> bool: return session.phase == "lobby", "admission au salon"):
		return
	_check(session.kits.is_empty(), "kits privés au salon")
	if not is_a:
		_check(not session.ready_up(kit, 5), "ancien avatar hors sélection refusé au moment de se préparer")
		_check(not session.ready_up([8, 8, 10, 11, 14], skin), "kit dupliqué refusé localement")
		_check(not session.ready_up([Spells.ASTRE, 9, 10, 11, 14], skin), "astre refusé comme sort classique")
		_check(not session.ready_up([8, 9, 10, 11, Spells.THROW_KUNAI], skin), "commande de kunai refusée dans le kit")
		session._control_to(1, ["ready", kit, skin, 0])
		session._control_to(1, ["ready", [8, 9, 10, 11, 12.5], skin])
		await _until(func() -> bool: return notices.has("Composition du kit invalide."), "décimale dans le kit refusée par l’hôte")
		_check(not session.roster[session.mine].ready, "le kit invalide ne modifie pas le salon")
	_check(session.ready_up(kit, skin), "kit sélectionné")
	if not await _until(func() -> bool: return starts == 1, "lancement reçu"):
		return
	if not await _until(func() -> bool: return private_frames > 0, "premier instantané reçu"):
		return
	if is_a:
		# Le premier envoi est omis pour simuler sa perte. Les suivants portent les mêmes fronts.
		session._send_ticks = {"serial": 1, "jump": 1, "dash": 1, "cast": 1, "punch": 0, "spell": 4}
		session.send_voice(PackedByteArray([41]))
		var input: Dictionary = Session.IDLE_INPUT.duplicate()
		input.move = Vector2(0, -0.5)
		input.punch = true
		input.climb = true
		for _index in range(12):
			session.send_input(input)
			await create_timer(0.024).timeout
		input.climb = false
		for _index in range(5):
			session.send_input(input)
			await create_timer(0.024).timeout
		input = Session.IDLE_INPUT.duplicate()
		session.send_input(input)
		await create_timer(0.13).timeout
		input.punch = true
		session.send_input(input)
		input.punch = false
		session.send_input(input)
		for _index in range(8):
			await create_timer(0.024).timeout
			session.send_input(input)
		input.climb = true
		for _index in range(4):
			session.send_input(input)
			await create_timer(0.024).timeout
		input.cast = Spells.BARRAGE
		session.send_input(input)
		await create_timer(0.075).timeout
		input.cast = Spells.THROW_KUNAI
		session.send_input(input)
		input.cast = Spells.HIRAISHIN
		session.send_input(input)
		await create_timer(0.075).timeout
		input.cast = Spells.ASTRE
		session.send_input(input)
		for _index in range(3):
			await create_timer(0.024).timeout
			session.send_input(Session.IDLE_INPUT)
	else:
		var spoof := Wire.voice(session._epoch, _id_named("Ariane"), PackedByteArray([51]))
		session._send(1, spoof, Session.CHANNEL_VOICE)
		var input: Dictionary = Session.IDLE_INPUT.duplicate()
		input.erase("climb")
		input.cast = 4
		# Le vrai paquet d’appui est omis. Seuls le relâchement et ses répétitions parviennent à l’hôte.
		session._send_ticks.serial = 1
		session._send_ticks.punch = 1
		session._punch_down = true
		session.send_input(input)
		input.move = Vector2.ONE
		var ticks := {"serial": 3, "jump": 0, "dash": 3, "cast": 0, "punch": 0, "spell": -1}
		session._send(1, Wire.write_input(1, input, ticks), Session.CHANNEL_STATE)
		for _index in range(6):
			await create_timer(0.024).timeout
			session.send_input(Session.IDLE_INPUT)
		for spell in [Spells.BARRAGE, Spells.ASTRE, Spells.THROW_KUNAI]:
			var unauthorized: Dictionary = Session.IDLE_INPUT.duplicate()
			unauthorized.cast = spell
			session.send_input(unauthorized)
			await create_timer(0.055).timeout
	if not await _until(func() -> bool: return replays == 1, "résultats puis retour reçus"):
		return
	_check(session.ping_ms >= 0 and session.ping_ms < 200, "mesure aller-retour en boucle locale")
	_check(not scores.is_empty() and scores[_id_named("Ariane")].kills == 2, "scores reçus")
	_check(session.kits.is_empty(), "aucun kit divulgué en partie")
	_check(not session.roster[session.mine].ready, "rejouer réinitialise le statut prêt")
	_check(heard.get(1) == PackedByteArray([31]), "voix de l’hôte reçue")
	var other := _id_named("Basile" if is_a else "Ariane")
	_check(heard.get(other) == PackedByteArray([51 if is_a else 41]), "voix relayée avec l’ID authentifié")
	_check(not heard.has(session.mine), "la voix propre ne revient pas")
	var public_events := _public_effects(_id_named("Ariane"))
	_check(events.slice(int(is_a)) == public_events, "effets publics complets et ordonnés avant le classement")
	if is_a:
		_check(events[0].kind == "deny" and events[0].msg == "Accès individuel A", "message privé complet")
	_check(session.ready_up(kit, skin), "prêt pour rejouer")
	if not await _until(func() -> bool: return starts == 2, "deuxième lancement reçu"):
		return
	if is_a:
		await create_timer(0.3).timeout
	else:
		var input: Dictionary = Session.IDLE_INPUT.duplicate()
		input.move = Vector2(1, 0)
		input.climb = true
		var ticks := {"serial": 500, "jump": 0, "dash": 0, "cast": 0, "punch": 500, "spell": -1}
		session._send(1, Wire.write_input(1, input, ticks), Session.CHANNEL_STATE)
		await _until(func() -> bool: return exits.has(other), "départ du joueur vu par le second client")
		await _until(func() -> bool: return session.phase == "idle", "fermeture de l’hôte signalée")
		_check(not notices.is_empty() and notices.back() == "Connexion avec l’hôte interrompue.", "erreur de déconnexion")

func _rejected() -> void:
	if not _check(session.join_room("127.0.0.1", "Candidat", 3), "tentative de connexion"):
		return
	var message := "La partie est en cours. Réessayez au retour au salon."
	match role:
		"malformed":
			session._hello.append("argument inattendu")
			message = "Identification du salon invalide."
		"outdated":
			session._hello[1] = Wire.VERSION - 1
			message = "Les versions d’Il Cono del Sol sont incompatibles."
		"overflow":
			message = "Le salon est complet (8 joueurs)."
	await _until(func() -> bool: return notices.has(message), "motif de refus reçu")
	_check(session.mine == 0 and session.roster.is_empty(), "aucun accès aux états")

func _capacity() -> void:
	if not _check(session.host("Capacité", 0, false), "ouverture WebSocket en boucle locale"):
		return
	print("LISTENING")
	session.ready_up(KIT_HOST, 0)
	if not await _until(func() -> bool: return session.kits.size() == 8, "connexion de sept invités"):
		return
	print("FULL")
	await _until(func() -> bool: return not session._rejected.is_empty(), "refus du neuvième avant le départ")
	_check(session.roster.size() == 8 and session.launch(), "partie de huit joueurs")
	var players := {}
	var personals := {}
	var props := []
	var clones := []
	for id: int in session.roster:
		players[id] = {"hp": 100.0}
		personals[id] = _private(9.0)
		clones.append({"id": id, "pos": Vector3(clones.size(), 0, 0)})
	players[1].mantle = 0.0001
	for index in range(16):
		props.append({"pos": Vector3(index, 0.4, 0)})
	var state := {"time": 91.25, "walls":[0xFFFFFE, 1, 0x125058, 0], "players": players, "props": props, "clones": clones}
	var packet: PackedByteArray = Wire.snapshot(1, 1, state)
	packet.append_array(Wire.personal({}))
	_check(packet.size() == 985, "instantané binaire à pleine capacité (%d octets)" % packet.size())
	for _index in range(6):
		session.broadcast(state, personals)
		await create_timer(0.05).timeout
	session.finish(players)
	await create_timer(0.2).timeout

func _seat() -> void:
	session.frame.connect(func(state: Dictionary, personal: Dictionary) -> void:
		if private_frames == 0:
			_check(state.players.size() == 8 and state.props.size() == 16 and state.clones.size() == 8, "capacité de l’instantané")
			_check(state.players[1].mantle > 0.0 and state.players[session.mine].mantle == 0.0,
				"début d’escalade visible et valeurs absentes remises à zéro")
			var clone_ids := {}
			for clone: Dictionary in state.clones:
				clone_ids[clone.id] = true
			_check(clone_ids.size() == 8 and clone_ids.has(session.mine), "un double par joueur")
			_check(personal == _private(9.0).merged({"ack": 0}), "données individuelles à pleine capacité")
		private_frames += 1)
	_check(session.join_room("127.0.0.1", role, 0), "connexion WebSocket")
	if not await _until(func() -> bool: return session.phase == "lobby", "admission au salon complet"):
		return
	_check(session.ready_up(KIT_A, 0), "état prêt")
	await _until(func() -> bool: return not scores.is_empty(), "scores de huit joueurs")
	_check(scores.size() == 8 and private_frames > 0, "instantanés et scores reçus")

func _publish(id_a: int, id_b: int) -> void:
	var player := {
		"pos": Vector3(1.25, 0, -4.75), "vel": Vector3(3.21, 0, 2.98),
		"yaw": 1.25, "pitch": -0.33, "hp": 82.4, "kills": 2, "deaths": 1,
		"respawn": 0.0, "crouch": true, "stun": 0.17, "anchor": 0.4, "silence": 0.78,
		"reflect": 0.9, "inv": 0.2, "shield": 0.34, "charge": 0.65,
		"wall_mode": 2, "wall_normal": Vector3.RIGHT, "mantle": 0.42, "pin": 1.25, "rewind": 2.75,
		"grounded": false, "sliding": true, "dashing": true,
	}
	var locked := player.duplicate()
	locked.wall_mode = 0
	locked.wall_normal = Vector3.ZERO
	locked.high_ledge = true
	locked.barrage_locked = true
	locked.pin_normal = Vector3.FORWARD
	var suspended := player.duplicate()
	suspended.astre_locked = true
	var state := {
		"time": 91.25, "walls":[0xFFFFFE, 1, 0x125058, 0], "players": {1: player, id_a: locked, id_b: suspended},
		"props": [{"pos": Vector3(1, 2, 3), "rot": Vector3(0, 1, 0)}],
		"clones": [{"id": id_a, "pos": Vector3(-2, 0, 5), "yaw": 0.6}],
	}
	session.broadcast(state, {1: _private(9.0), id_a: _private(17.0), id_b: _private(25.0)})

func _check_frame(state: Dictionary, personal: Dictionary) -> void:
	if private_frames == 0:
		var expected := 9.0 if role == "host" else (17.0 if role == "a" else 25.0)
		var expected_private := _private(expected)
		if role != "host":
			expected_private.ack = 0
		_check(personal == expected_private, "instantané privé isolé")
		_check(state.walls == [0xFFFFFE, 1, 0x125058, 0], "brèches de Kasumi")
		_check(state.players.size() == 3 and state.props.size() == 1 and state.clones.size() == 1, "contenu complet de l’instantané")
		var player: Dictionary = state.players[session.mine]
		_check(player.pos == Vector3(1.25, 0, -4.75) and player.crouch, "position et posture")
		if role != "a":
			_check(player.wall_mode == 2 and player.wall_normal.is_equal_approx(Vector3.RIGHT), "course sur un mur")
		var held: Dictionary = state.players[_id_named("Ariane")]
		_check(held.pin_normal.is_equal_approx(Vector3.FORWARD), "plaquage mural et normale sur les trois machines")
		_check(held.barrage_locked and held.high_ledge and held.wall_mode == 0,
			"immobilisation du barrage transmise sans écraser le drapeau de rebord")
		var suspended: Dictionary = state.players[_id_named("Basile")]
		_check(suspended.astre_locked and not held.get("astre_locked", false), "suspension de l’astre isolée à sa cible")
		_check(not player.grounded and player.sliding and player.dashing, "états du parkour")
		_check(is_equal_approx(player.stun, 0.17) and absf(player.yaw - 1.25) < 0.001, "quantification de l’instantané")
		_check(absf(player.mantle - 0.42) <= 1.0 / 255.0 and player.pin == 1.25 and player.rewind == 2.75,
			"progression de l’escalade et durées de Gravité et Retour")
		if role != "host":
			_check(session.kits.is_empty(), "kits privés pendant la partie")
		for public: Dictionary in state.players.values():
			_check(not public.has("kit") and not public.has("cd") and not public.has("ult"),
				"état public sans kit, délais ni jauge d’ultime")
	private_frames += 1

func _private(value: float) -> Dictionary:
	var cooldowns := []
	cooldowns.resize(Spells.CD.size())
	cooldowns.fill(value)
	cooldowns[Spells.BARRAGE] = value - 1.0
	cooldowns[Spells.CELESTIAL] = value + 1.0
	cooldowns[Spells.ASTRE] = value + 2.0
	return {"cd": cooldowns, "ult": value, "marked": value == 17.0, "kunai": int(value / 8.0)}

func _event(kind: String, id: int, message: String) -> Dictionary:
	return {"kind": kind, "id": id, "msg": message}

func _public_effects(source: int) -> Array[Dictionary]:
	var origin := Vector3(1, 2, 3)
	var point := Vector3(1, 2, -15)
	var overhead := point + Vector3.UP * Spells.ASTRE_LIFT
	var astre_time := PackedFloat32Array([Spells.ASTRE_TIME])[0]
	return [
		{"kind": "shot", "id": source, "target": 0, "spell": 6, "a": origin, "b": Vector3(1, 2, -17), "value": 24.0, "msg": ""},
		{"kind": "impact", "id": source, "target": 1, "spell": 6, "a": origin, "b": point, "value": 0.0, "msg": ""},
		{"kind": "hit", "id": source, "target": 1, "spell": 6, "a": origin, "b": point, "value": 14.25, "msg": "Inversion"},
		{"kind": "miss", "id": source, "target": 0, "spell": 6, "a": origin, "b": point, "value": 0.0, "msg": "Tir arrêté par un mur"},
		{"kind": "cast", "id": source, "target": source, "spell": 4, "a": origin, "b": point, "value": 3.0, "msg": ""},
		{"kind": "shot", "id": source, "target": 0, "spell": 5, "a": origin, "b": point, "value": 34.0, "msg": ""},
		{"kind": "impact", "id": source, "target": 1, "spell": 5, "a": origin, "b": point, "value": 0.0, "msg": ""},
		{"kind": "impact", "id": source, "target": 1, "spell": 5, "a": point, "b": Vector3(1, 0, -15), "value": 1.5, "msg": ""},
		{"kind": "cast", "id": source, "target": 0, "spell": Spells.CELESTIAL, "a": origin, "b": origin, "value": Spells.CELESTIAL_TIME, "msg": ""},
		{"kind": "cast", "id": source, "target": 0, "spell": Spells.BARRAGE, "a": origin, "b": Vector3(1, 2, -0.8), "value": 0.0, "msg": ""},
		{"kind": "impact", "id": source, "target": 1, "spell": Spells.BARRAGE, "a": origin, "b": Vector3(1, 2, 0), "value": 13.0, "msg": ""},
		{"kind": "miss", "id": source, "target": 0, "spell": Spells.BARRAGE, "a": origin, "b": origin, "value": 0.0, "msg": "Barrage interrompu"},
		{"kind": "cast", "id": source, "target": 1, "spell": Spells.ASTRE, "a": point, "b": overhead, "value": astre_time, "msg": ""},
		{"kind": "impact", "id": source, "target": 1, "spell": Spells.ASTRE, "a": overhead, "b": overhead, "value": Spells.ASTRE_RADIUS, "msg": ""},
		{"kind": "cast", "id": source, "target": 0, "spell": Spells.ASTRE, "a": point, "b": overhead, "value": astre_time, "msg": ""},
		{"kind": "miss", "id": source, "target": 0, "spell": Spells.ASTRE, "a": point, "b": point, "value": 0.0, "msg": "Astre interrompu"},
		{"kind": "punch", "id": source, "target": 1, "spell": -1, "a": origin, "b": point, "value": 0.5, "msg": ""},
		{"kind": "kill", "id": source, "target": 1, "spell": -1, "a": origin, "b": point, "value": 0.0, "msg": "Point public"},
	]

func _id_named(nick: String) -> int:
	for id: int in session.roster:
		if session.roster[id].nick == nick:
			return id
	return 0

func _until(condition: Callable, message: String, timeout_ms: int = 5500) -> bool:
	var stop := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < stop and not condition.call():
		await process_frame
	return _check(condition.call(), message)

func _check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		printerr("%s — %s" % [role, message])
	return condition
