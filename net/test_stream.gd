extends SceneTree

const Stream := preload("res://net/state_stream.gd")
const Wire := preload("res://net/wire.gd")
const Spells := preload("res://sim/spells.gd")
const EPOCH := 2
const PROP_COUNT := 20
const SAMPLE_FRAMES := 1200
const PRIVATE_STATE := {"ult": 72.5, "kunai": 2, "marked": true}

var _failures := 0

func _initialize() -> void:
	_check_loss()
	_check_bounds()
	_check_spell_states()
	for player_count in [2, 8]:
		for moving_count in [0, 4, PROP_COUNT]:
			_measure(player_count, moving_count)
	if _failures == 0:
		print("Flux d’états OK")
	quit(int(_failures > 0))

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr(message)

func _packet(stream: RefCounted, serial: int, state: Dictionary, epoch := EPOCH) -> PackedByteArray:
	var packet: PackedByteArray = stream.encode(epoch, serial, state)
	packet.append_array(Wire.personal(PRIVATE_STATE, serial + 10))
	return packet

func _fixture(player_count: int, prop_count: int, moving_count := 0, serial := 1) -> Dictionary:
	var players := {}
	for id in range(1, player_count + 1):
		players[id] = {"pos": Vector3(id + (serial % 120) * 0.02, 1, -3), "vel": Vector3(1.2, 0, 0), "hp": 100.0}
	var props: Array[Dictionary] = []
	for index in prop_count:
		var travel := (serial % 120) * 0.04 if index < moving_count else 0.0
		props.append({"pos": Vector3(index + travel, 0.5, -index), "rot": Vector3(0, travel, 0)})
	return {"time": 300.0 - serial / 60.0, "players": players, "props": props,
		"walls": [0xfffffe, 1, 0x125058, 0], "clones": []}

func _check_loss() -> void:
	var sender := Stream.new()
	var receiver := Stream.new()
	var initial := _fixture(2, PROP_COUNT)
	initial.clones = [{"id": 88, "pos": Vector3(4, 5, 6), "yaw": 0.4}]
	var first := _packet(sender, 1, initial)
	var expected := Wire.snapshot(EPOCH, 1, initial)
	expected.append_array(Wire.personal(PRIVATE_STATE, 11))
	_check(first == expected, "Le premier instantané complet diffère de Wire.")
	var moving_player := initial.duplicate(true)
	moving_player.players[1].pos.x += 1.0
	var partial := _packet(sender, 2, moving_player)
	_check(partial.size() == first.size() - PROP_COUNT * Wire.PROP_SIZE + Stream.MASK_SIZE,
		"Le masque d’objets statiques occupe quatre octets.")
	var without_base := receiver.decode(partial, EPOCH, 0)
	_check(without_base.get("serial") == 2 and without_base.state.props.is_empty()
		and without_base.state.players[1].pos == moving_player.players[1].pos and without_base.state.clones.size() == 1
		and without_base.personal.ack == 12, "Impossible de lire les joueurs, les clones ou l’état privé sans base.")
	_check(receiver.decode(first, EPOCH, 0).is_empty(), "Un instantané désordonné a été accepté.")
	for serial in range(3, Stream.FULL_EVERY + 2):
		var frame := receiver.decode(_packet(sender, serial, initial), EPOCH, serial - 1)
		var expected_count := PROP_COUNT if serial == Stream.FULL_EVERY + 1 else 0
		_check(frame.state.props.size() == expected_count, "La base périodique n’a pas restauré les objets.")
	var changed := initial.duplicate(true)
	changed.props[5].pos.x += 3.0
	changed.props[9].rot.y = 1.0
	var serial := Stream.FULL_EVERY + 2
	var movement := _packet(sender, serial, changed)
	_check(movement.size() == partial.size() + 2 * Wire.PROP_SIZE, "Déplacement ou rotation absent du premier envoi.")
	_packet(sender, serial + 1, changed)
	var repeat := _packet(sender, serial + 2, changed)
	var frame := receiver.decode(repeat, EPOCH, serial - 1)
	_check(frame.state.props[5].pos == changed.props[5].pos and absf(frame.state.props[9].rot.y - 1.0) < 0.0001,
		"Deux pertes consécutives ont effacé un mouvement ou une rotation.")
	_check(_packet(sender, serial + 3, changed).size() == partial.size(), "Un mouvement arrêté est toujours retransmis.")
	var next := changed.duplicate(true)
	next.props[5].pos.x += 10.0
	frame = receiver.decode(_packet(sender, serial + 4, next), EPOCH, serial + 2)
	_check(frame.state.props[5].pos == next.props[5].pos, "Une trame perdue bloque une mise à jour absolue.")
	var fresh := receiver.decode(_packet(sender, 1, initial, EPOCH + 1), EPOCH + 1, 0)
	_check(fresh.state.props[5].pos == initial.props[5].pos, "Les objets de la partie précédente ont été conservés.")
	# Même si les trois copies sont perdues, un prochain instantané complet répare l’objet.
	for lost in range(2, 5):
		_packet(sender, lost, changed, EPOCH + 1)
	var previous := 1
	for received in range(5, Stream.FULL_EVERY + 2):
		fresh = receiver.decode(_packet(sender, received, changed, EPOCH + 1), EPOCH + 1, previous)
		previous = received
	_check(fresh.state.props[5].pos == changed.props[5].pos, "Le prochain complet ne répare pas les trois pertes.")
	sender.clear()
	receiver.clear()
	_check(receiver.decode(_packet(sender, 1, initial), EPOCH, 0).get("serial") == 1,
		"La remise à zéro n’a pas réinitialisé le flux.")

func _check_bounds() -> void:
	var oversized := PackedByteArray([Wire.COMPACT, 0xff, 0xff])
	oversized.resize(Wire.PRIVATE_SIZE + 10)
	_check(Stream.expand(oversized).is_empty(), "Taille de décompression non bornée.")
	var sender := Stream.new()
	var receiver := Stream.new()
	var state := _fixture(8, Wire.MAX_PROPS)
	var full := _packet(sender, 1, state)
	var bad_header := full.duplicate()
	bad_header[0] = Wire.ENEMIES
	_check(receiver.decode(bad_header, EPOCH, 0).is_empty(), "Le type de paquet est ignoré.")
	_check(receiver.decode(full, EPOCH + 1, 0).is_empty(), "Une mauvaise époque a été acceptée.")
	var not_finite := full.duplicate()
	not_finite.encode_float(Wire.SNAPSHOT_HEADER + Wire.MAX_PLAYERS * Wire.PLAYER_SIZE, INF)
	_check(receiver.decode(not_finite, EPOCH, 0).is_empty(), "Une position d’objet infinie a été acceptée.")
	_check(receiver.decode(full, EPOCH, 0).state.props.size() == Wire.MAX_PROPS, "Le flux refuse 32 objets.")
	state.props[31].pos.x += 1.0
	var frame := _packet(sender, 2, state)
	_check_mask(frame, 0x80000000)
	var extra_record := frame.duplicate()
	extra_record.encode_u32(extra_record.size() - Wire.PRIVATE_SIZE - Stream.MASK_SIZE, 0x80000001)
	_check(receiver.decode(extra_record, EPOCH, 1).is_empty(), "Un nombre de records incohérent a été accepté.")
	var out_of_range := frame.duplicate()
	out_of_range[Stream.PROP_COUNT_OFFSET] = Stream.PARTIAL | 31
	_check(receiver.decode(out_of_range, EPOCH, 1).is_empty(), "Un indice hors masque a été accepté.")
	_check(receiver.decode(frame.slice(0, frame.size() - 1), EPOCH, 1).is_empty(), "Un paquet tronqué a été accepté.")
	var parsed := receiver.decode(frame, EPOCH, 1)
	_check(parsed.state.props[31].pos == state.props[31].pos, "Le bit d’indice 31 n’a pas été appliqué.")
	_check(sender.encode(EPOCH, 2, state).is_empty() and sender.encode(EPOCH, 0, state).is_empty(),
		"Les numéros de trame répétés ou nuls sont acceptés.")

func _check_mask(packet: PackedByteArray, mask: int) -> void:
	var offset := packet.size() - Wire.PRIVATE_SIZE - Stream.MASK_SIZE
	_check(packet[Stream.PROP_COUNT_OFFSET] & Stream.PARTIAL != 0 and packet.decode_u32(offset) == mask,
		"Le masque d’objets se distingue mal du format complet.")

func _check_spell_states() -> void:
	var state := _fixture(1, 0)
	state.players[1].astre_locked = true
	state.players[1].tusk = Spells.TUSK_MAX
	state.players[1].tusk_time = Spells.TUSK_TIME
	var packet := _packet(Stream.new(), 1, state)
	var decoded := Wire.read_snapshot(packet, EPOCH, 0)
	var player: Dictionary = decoded.state.players[1]
	_check(player.astre_locked and player.tusk == Spells.TUSK_MAX and player.tusk_time == Spells.TUSK_TIME,
		"Le stock et la durée de Tusk coexistent avec la suspension de l’astre.")
	var offset := Wire.SNAPSHOT_HEADER + Wire.PLAYER_SIZE - 5
	var invalid := packet.duplicate()
	invalid[offset] = (Spells.TUSK_MAX + 1) << 1
	_check(Wire.read_snapshot(invalid, EPOCH, 0).is_empty(), "Le stock de Tusk hors limites a été accepté.")
	invalid = packet.duplicate()
	invalid.encode_u16(offset + 1, roundi(Spells.TUSK_TIME * 1000.0) + 1)
	_check(Wire.read_snapshot(invalid, EPOCH, 0).is_empty(), "La durée de Tusk hors limites a été acceptée.")
	invalid.encode_u16(offset + 1, 0)
	_check(Wire.read_snapshot(invalid, EPOCH, 0).is_empty(), "Un stock de Tusk sans durée a été accepté.")
	state.players[1].tusk = 0
	state.players[1].tusk_time = 0.0
	state.players[1].rasengan = Spells.RASENGAN_TIME
	packet = _packet(Stream.new(), 1, state)
	decoded = Wire.read_snapshot(packet, EPOCH, 0)
	player = decoded.state.players[1]
	_check(player.astre_locked and player.tusk == 0 and player.rasengan == Spells.RASENGAN_TIME,
		"La durée de Rasengan coexiste avec la suspension de l’astre.")
	packet.encode_u16(offset + 3, roundi(Spells.RASENGAN_TIME * 1000.0) + 1)
	_check(Wire.read_snapshot(packet, EPOCH, 0).is_empty(), "La durée de Rasengan hors limites a été acceptée.")

func _measure(player_count: int, moving_count: int) -> void:
	var fixtures: Array[Dictionary] = []
	var bytes_full := 0
	var bytes_stream := 0
	var micros_full := 0
	var micros_stream := 0
	for serial in range(1, SAMPLE_FRAMES + 1):
		fixtures.append(_fixture(player_count, PROP_COUNT, moving_count, serial))
	var sender := Stream.new()
	var receiver := Stream.new()
	var personal := Wire.personal(PRIVATE_STATE)
	for index in SAMPLE_FRAMES:
		var serial := index + 1
		var state := fixtures[index]
		var start := Time.get_ticks_usec()
		var full := Wire.snapshot(EPOCH, serial, state)
		full.append_array(personal)
		var baseline := Wire.read_snapshot(full, EPOCH, index)
		micros_full += Time.get_ticks_usec() - start
		if serial % 2 == 0:
			bytes_full += full.size()
		start = Time.get_ticks_usec()
		var packet := Stream.compact(sender.encode(EPOCH, serial, state))
		packet.append_array(personal)
		var decoded := receiver.decode(Stream.expand(packet) if packet[0] == Wire.COMPACT else packet, EPOCH, index)
		micros_stream += Time.get_ticks_usec() - start
		bytes_stream += packet.size()
		_check(decoded == baseline, "Divergence avec Wire à la trame %d (%d joueurs, %d objets mobiles)." % [serial, player_count, moving_count])
	var seconds := SAMPLE_FRAMES / 60.0
	print("%d joueurs, %d/20 objets mobiles : instantanés complets à 30 Hz %.0f o/s (%.1f µs/trame), flux à 60 Hz %.0f o/s (%.1f µs/trame)" % [
		player_count, moving_count, bytes_full / seconds, micros_full / float(SAMPLE_FRAMES),
		bytes_stream / seconds, micros_stream / float(SAMPLE_FRAMES),
	])
