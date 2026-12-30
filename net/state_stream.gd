extends RefCounted

const Wire := preload("res://net/wire.gd")
const FULL_EVERY := 12
const PROP_REPEATS := 2
const PLAYER_COUNT_OFFSET := 13
const PROP_COUNT_OFFSET := 14
const CLONE_COUNT_OFFSET := 15
const PARTIAL := 0x80
const MASK_SIZE := 4
const MAX_SERIAL := 0xffffffff

var _sent_epoch := -1
var _sent_serial := 0
var _sent_full := 0
var _sent_positions := PackedVector3Array()
var _sent_rotations := PackedVector3Array()
var _retry_until := PackedInt64Array()

var _received_epoch := -1
var _received_serial := 0
var _received_props: Array = []

# Compresser une seule fois la zone commune avant d'y joindre les données
# privées. Un paquet autonome ne dépend d'aucun dictionnaire de compression.
const MAX_BASE := Wire.SNAPSHOT_HEADER + Wire.MAX_PLAYERS * Wire.PLAYER_SIZE + Wire.MAX_PROPS * Wire.PROP_SIZE + Wire.MAX_CLONES * Wire.CLONE_SIZE + MASK_SIZE

static func compact(base: PackedByteArray) -> PackedByteArray:
	if base.size() < 64 or base.size() > MAX_BASE:
		return base
	var data := base.compress(FileAccess.COMPRESSION_FASTLZ)
	if data.is_empty() or data.size() + 3 >= base.size():
		return base
	var packet := PackedByteArray([Wire.COMPACT, 0, 0])
	packet.encode_u16(1, base.size())
	packet.append_array(data)
	return packet

static func expand(packet: PackedByteArray) -> PackedByteArray:
	var end := packet.size() - Wire.PRIVATE_SIZE
	if end < 5 or end > MAX_BASE:
		return PackedByteArray()
	var size := packet.decode_u16(1)
	if size < 64 or size > MAX_BASE or size <= end:
		return PackedByteArray()
	var payload := packet.slice(3, end).decompress(size, FileAccess.COMPRESSION_FASTLZ)
	if payload.size() != size or payload[0] != Wire.SNAPSHOT:
		return PackedByteArray()
	payload.append_array(packet.slice(end))
	return payload

func clear() -> void:
	_sent_epoch = -1
	_sent_serial = 0
	_sent_full = 0
	_sent_positions.clear()
	_sent_rotations.clear()
	_retry_until.clear()
	_received_epoch = -1
	_received_serial = 0
	_received_props.clear()

func encode(epoch: int, serial: int, public_state: Dictionary) -> PackedByteArray:
	if epoch < 0 or epoch > MAX_SERIAL or serial < 1 or serial > MAX_SERIAL:
		return PackedByteArray()
	if _sent_epoch == epoch and serial <= _sent_serial:
		return PackedByteArray()
	var props: Array = public_state.get("props", [])
	if props.size() > Wire.MAX_PROPS:
		return PackedByteArray()
	var reset := epoch != _sent_epoch or props.size() != _sent_positions.size()
	var full := reset or serial - _sent_full >= FULL_EVERY
	var selected: Array[Dictionary] = []
	var changed := 0
	var mask := 0
	for index in props.size():
		var prop: Dictionary = props[index]
		var pos: Vector3 = prop.get("pos", Vector3.ZERO)
		var rot: Vector3 = prop.get("rot", Vector3.ZERO)
		if not pos.is_finite() or not rot.is_finite():
			return PackedByteArray()
		var bit := 1 << index
		if reset or pos != _sent_positions[index] or rot != _sent_rotations[index]:
			changed |= bit
		if not full and (changed & bit != 0 or serial <= _retry_until[index]):
			mask |= bit
			selected.append(prop)
	full = full or selected.size() == props.size()
	var state := public_state
	if not full:
		state = public_state.duplicate()
		state.props = selected
	var packet := Wire.snapshot(epoch, serial, state)
	var players: Dictionary = public_state.get("players", {})
	var clones: Array = public_state.get("clones", [])
	var expected := Wire.SNAPSHOT_HEADER + players.size() * Wire.PLAYER_SIZE
	expected += (props.size() if full else selected.size()) * Wire.PROP_SIZE
	expected += clones.size() * Wire.CLONE_SIZE
	if packet.size() != expected:
		return PackedByteArray()
	if reset:
		_sent_positions.resize(props.size())
		_sent_rotations.resize(props.size())
		_retry_until.resize(props.size())
		_retry_until.fill(0)
	for index in props.size():
		if changed & (1 << index) != 0:
			_sent_positions[index] = props[index].get("pos", Vector3.ZERO)
			_sent_rotations[index] = props[index].get("rot", Vector3.ZERO)
			if not reset:
				_retry_until[index] = serial + PROP_REPEATS
	_sent_epoch = epoch
	_sent_serial = serial
	if full:
		_sent_full = serial
	else:
		# Les records d’objets suivent les bits du masque dans l’ordre des indices.
		# Le masque est à la fin de la partie commune, avant l’état privé du destinataire.
		packet[PROP_COUNT_OFFSET] = PARTIAL | props.size()
		var offset := packet.size()
		packet.resize(offset + MASK_SIZE)
		packet.encode_u32(offset, mask)
	return packet

func decode(packet: PackedByteArray, epoch: int, last_serial: int) -> Dictionary:
	if packet.size() < Wire.SNAPSHOT_HEADER + Wire.PRIVATE_SIZE or packet[0] != Wire.SNAPSHOT:
		return {}
	if packet.decode_u32(1) != epoch:
		return {}
	var serial := packet.decode_u32(5)
	if serial == 0 or serial <= last_serial or (epoch == _received_epoch and serial <= _received_serial):
		return {}
	var prop_count := int(packet[PROP_COUNT_OFFSET])
	var partial := (prop_count & PARTIAL) != 0
	prop_count &= ~PARTIAL
	var player_count := int(packet[PLAYER_COUNT_OFFSET])
	var clone_count := int(packet[CLONE_COUNT_OFFSET])
	if prop_count > Wire.MAX_PROPS or player_count > Wire.MAX_PLAYERS or clone_count > Wire.MAX_CLONES:
		return {}
	var mask := 0
	var wire_packet := packet
	if partial:
		var offset := packet.size() - Wire.PRIVATE_SIZE - MASK_SIZE
		if offset < Wire.SNAPSHOT_HEADER:
			return {}
		mask = packet.decode_u32(offset)
		if mask >> prop_count != 0 or prop_count == 0:
			return {}
		var count := 0
		var remaining := mask
		while remaining != 0:
			remaining &= remaining - 1
			count += 1
		var expected := Wire.SNAPSHOT_HEADER + player_count * Wire.PLAYER_SIZE
		expected += count * Wire.PROP_SIZE + clone_count * Wire.CLONE_SIZE
		if expected != offset:
			return {}
		wire_packet = packet.slice(0, offset)
		wire_packet[PROP_COUNT_OFFSET] = count
		wire_packet.append_array(packet.slice(offset + MASK_SIZE))
	var parsed := Wire.read_snapshot(wire_packet, epoch, last_serial)
	if parsed.is_empty():
		return {}
	var updates: Array = parsed.state.props
	for prop: Dictionary in updates:
		if not prop.pos.is_finite():
			return {}
	for clone: Dictionary in parsed.state.clones:
		if not clone.pos.is_finite():
			return {}
	if not partial:
		_received_props = updates.duplicate()
	else:
		if _received_epoch != epoch or _received_props.size() != prop_count:
			_received_props = []
			_received_props.resize(prop_count)
		var next := 0
		for index in prop_count:
			if mask & (1 << index) != 0:
				_received_props[index] = updates[next]
				next += 1
		# Un instantané incomplet transporte toujours les joueurs et les murs.
		# Les objets ne sont publiés qu'une fois tous les emplacements connus.
		parsed.state.props = [] if _received_props.has(null) else _received_props.duplicate()
	_received_epoch = epoch
	_received_serial = serial
	return parsed
