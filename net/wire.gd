extends RefCounted

const Spells := preload("res://sim/spells.gd")
const VERSION := 14
const PIN_SECTORS := 60
const CONTROL := 1
const INPUT := 2
const SNAPSHOT := 3
const EFFECT := 4
const VOICE := 5

const ENEMIES := 6
const PING := 7
const PONG := 8
const SIGNALING := 9
const CHECK := 10
const ACK := 11
const RECENT_INPUT := 12
const ORDERED_FX := 13
const COMPACT := 14
const INPUT_SIZE := 25
const PROBE_SIZE := 5
const VOICE_LIMIT := 1100
const CONTROL_LIMIT := 3072
const TEAM_SCORE_LIMIT := 65535
const PLAYER_SIZE := 59
const PROP_SIZE := 18
const CLONE_SIZE := 18
const COOLDOWN_COUNT := Spells.THROW_KUNAI
const PRIVATE_SIZE := 7 + 2 * COOLDOWN_COUNT
const SNAPSHOT_HEADER := 28
const FX_HEADER := 43
const FX_MESSAGE_LIMIT := 240
const MAX_PLAYERS := 8
const MAX_PROPS := 32
const MAX_CLONES := 32
const RETRY_TICKS := 10
const STATUS_TIMERS := ["respawn", "stun", "anchor", "silence", "reflect", "inv", "shield", "pin", "rewind"]
const FX_KINDS := ["cast", "hit", "kill", "punch", "warn", "deny", "shot", "impact", "miss", "focus"]

static func control(values: Array) -> PackedByteArray:
	var packet := PackedByteArray([CONTROL])
	packet.append_array(JSON.stringify(values).to_utf8_buffer())
	return packet

static func read_control(packet: PackedByteArray) -> Array:
	if packet.size() <= 2 or packet.size() > CONTROL_LIMIT:
		return []
	var parser := JSON.new()
	if parser.parse(packet.slice(1).get_string_from_utf8()) != OK or not parser.data is Array:
		return []
	return parser.data

static func probe(kind: int, token: int) -> PackedByteArray:
	var packet := PackedByteArray([kind, 0, 0, 0, 0])
	packet.encode_u32(1, token)
	return packet

static func write_input(epoch: int, inputs: Dictionary, ticks: Dictionary) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(INPUT)
	buffer.put_u32(epoch)
	buffer.put_u32(ticks.serial)
	buffer.put_8(int(round(inputs.move.x * 127.0)))
	buffer.put_8(int(round(inputs.move.y * 127.0)))
	_put_angle(buffer, inputs.yaw)
	_put_angle(buffer, inputs.pitch)
	var flags := int(inputs.run) | (int(inputs.crouch) << 1)
	flags |= (int(inputs.punch) << 2) | (int(inputs.alt) << 3)
	flags |= int(inputs.get("climb", false)) << 4
	buffer.put_u8(flags)
	# Les quatre fronts ne vivent que RETRY_TICKS pas. Âge + 1 tient
	# dans un octet, zéro signale une action absente.
	for key in ["jump","dash","cast","punch"]:
		var tick:int=ticks[key]
		if not _valid_tick(tick,ticks.serial):return PackedByteArray()
		buffer.put_u8(ticks.serial-tick+1 if tick else 0)
	buffer.put_8(ticks.spell)
	var aim:Vector2=ticks.get("punch_angles",Vector2(inputs.yaw,inputs.pitch))
	_put_angle(buffer,aim.x if ticks.punch else 0.)
	_put_angle(buffer,aim.y if ticks.punch else 0.)
	return buffer.data_array

static func read_input(packet: PackedByteArray, epoch: int) -> Dictionary:
	if packet.size() != INPUT_SIZE:
		return {}
	var buffer := _read(packet)
	if buffer.get_u32() != epoch:
		return {}
	var serial := buffer.get_u32()
	var move_x := buffer.get_8()
	var move_y := buffer.get_8()
	var raw_yaw := buffer.get_16()
	var raw_pitch := buffer.get_16()
	var flags := buffer.get_u8()
	var jump := _input_tick(buffer.get_u8(),serial)
	var dash := _input_tick(buffer.get_u8(),serial)
	var cast := _input_tick(buffer.get_u8(),serial)
	var punch := _input_tick(buffer.get_u8(),serial)
	var spell := buffer.get_8()
	var click_yaw := buffer.get_16()
	var click_pitch := buffer.get_16()
	if click_yaw == -32768 or absi(click_pitch)>16384:return {}
	var click := Vector2(click_yaw*PI/32767.,clampf(click_pitch*PI/32767.,-PI/2.,PI/2.))
	if serial == 0 or absi(move_x) > 127 or absi(move_y) > 127:
		return {}
	var move := Vector2(move_x, move_y) / 127.0
	if move.length_squared() > 1.025 or raw_yaw == -32768 or absi(raw_pitch) > 16384 or flags > 31:
		return {}
	if not _valid_tick(jump, serial) or not _valid_tick(dash, serial) \
			or not _valid_tick(cast, serial) or not _valid_tick(punch, serial):
		return {}
	if (cast == 0 and spell != -1) or (cast > 0 and (spell < 0 or spell > Spells.THROW_KUNAI)):
		return {}
	return {
		"data": {
			"move": move.limit_length(), "yaw": raw_yaw * PI / 32767.0,
			"pitch": clampf(raw_pitch * PI / 32767.0, -PI / 2.0, PI / 2.0),
			"run": bool(flags & 1), "crouch": bool(flags & 2),
			"punch": bool(flags & 4), "alt": bool(flags & 8), "climb": bool(flags & 16),
		},
		"ticks": {"serial": serial, "jump": jump, "dash": dash, "cast": cast, "punch": punch, "spell": spell, "punch_angles": click},
	}

static func _input_tick(age: int, serial: int) -> int:
	if age == 0:return 0
	if age > RETRY_TICKS or age > serial:return -1
	return serial - age + 1

static func _valid_tick(tick: int, serial: int) -> bool:
	return tick == 0 or (tick > 0 and tick <= serial and serial - tick < RETRY_TICKS)

static func snapshot(epoch: int, serial: int, state: Dictionary) -> PackedByteArray:
	var players: Dictionary = state.get("players", {})
	var props: Array = state.get("props", [])
	var clones: Array = state.get("clones", [])
	if players.size() > MAX_PLAYERS or props.size() > MAX_PROPS or clones.size() > MAX_CLONES:
		return PackedByteArray()
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(SNAPSHOT)
	buffer.put_u32(epoch)
	buffer.put_u32(serial)
	buffer.put_float(state.get("time", 0.0))
	buffer.put_u8(players.size())
	buffer.put_u8(props.size())
	buffer.put_u8(clones.size())
	# Quatre grilles de 24 cellules. Un paquet perdu se corrige au suivant.
	for mask in state.get("walls",[0,0,0,0]):
		for shift in [0,8,16]:
			buffer.put_u8((int(mask)>>shift)&255)
	for id: int in players:
		var player: Dictionary = players[id]
		buffer.put_32(id)
		_put_vector(buffer, player.get("pos", Vector3.ZERO))
		_put_velocity(buffer, player.get("vel", Vector3.ZERO))
		_put_angle(buffer, player.get("yaw", 0.0))
		_put_angle(buffer, player.get("pitch", 0.0))
		buffer.put_u16(clampi(int(round(player.get("hp", 0.0) * 100.0)), 0, 65535))
		buffer.put_u16(clampi(player.get("kills", 0), 0, 65535))
		buffer.put_u16(clampi(player.get("deaths", 0), 0, 65535))
		for timer: String in STATUS_TIMERS:
			_put_timer(buffer, player.get(timer, 0.0))
		var posture := int(player.get("crouch", false)) | (int(player.get("grounded", true)) << 1)
		posture |= (int(player.get("sliding", false)) << 2) | (int(player.get("dashing", false)) << 3)
		posture |= clampi(player.get("wall_mode",0),0,2) << 4
		posture |= int(player.get("air_jump",false)) << 6
		posture |= int(player.get("vault",false)) << 7
		buffer.put_u8(posture)
		var normal: Vector3 = player.get("wall_normal",Vector3.ZERO)
		if player.get("wall_mode",0)==0:
			var ground_data := int(player.get("high_ledge",false)) | (int(player.get("barrage_locked",false)) << 1)
			# Six bits libres en dehors du parkour. Zéro reste réservé au sol.
			var pin_normal: Vector3 = player.get("pin_normal", Vector3.ZERO)
			if player.get("pin", 0.0) > 0.0 and pin_normal != Vector3.ZERO:
				var sector := posmod(roundi(atan2(pin_normal.z, pin_normal.x) * PIN_SECTORS / TAU), PIN_SECTORS)
				ground_data |= (sector + 1) << 2
			buffer.put_u8(ground_data)
		else:
			buffer.put_u8(roundi(atan2(normal.z,normal.x)*256./TAU) & 255)
		buffer.put_u8(clampi(int(round(player.get("charge", 0.0) * 255.0)), 0, 255))
		buffer.put_u8(ceili(clampf(player.get("mantle", 0.0), 0.0, 1.0) * 255.0))
		var tusk := clampi(player.get("tusk", 0), 0, Spells.TUSK_MAX)
		var tusk_time := clampf(player.get("tusk_time", 0.0), 0.0, Spells.TUSK_TIME)
		if tusk_time <= 0.0:
			tusk = 0
		buffer.put_u8(int(player.get("astre_locked", false)) | (tusk << 1))
		buffer.put_u16(maxi(1, roundi(tusk_time * 1000.0)) if tusk > 0 else 0)
		var rasengan := clampf(player.get("rasengan", 0.0), 0.0, Spells.RASENGAN_TIME)
		buffer.put_u16(ceili(rasengan * 1000.0))
	for prop: Dictionary in props:
		_put_vector(buffer, prop.get("pos", Vector3.ZERO))
		var rotation: Vector3 = prop.get("rot", Vector3.ZERO)
		_put_angle(buffer, rotation.x)
		_put_angle(buffer, rotation.y)
		_put_angle(buffer, rotation.z)
	for clone: Dictionary in clones:
		buffer.put_u32(clone.get("id", 0))
		_put_vector(buffer, clone.get("pos", Vector3.ZERO))
		_put_angle(buffer, clone.get("yaw", 0.0))
	return buffer.data_array

static func personal(state: Dictionary, ack := 0) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u32(ack)
	var cooldowns: Array = state.get("cd", [])
	for index in COOLDOWN_COUNT:
		_put_timer(buffer, cooldowns[index] if index < cooldowns.size() else 0.0)
	buffer.put_u8(clampi(state.get("kunai",0),0,3) | (int(state.get("marked",false)) << 2))
	buffer.put_u16(clampi(int(round(state.get("ult", 0.0) * 100.0)), 0, 10000))
	return buffer.data_array

static func read_snapshot(packet: PackedByteArray, epoch: int, last_serial: int) -> Dictionary:
	if packet.size() < SNAPSHOT_HEADER + PRIVATE_SIZE:
		return {}
	var buffer := _read(packet)
	if buffer.get_u32() != epoch:
		return {}
	var serial := buffer.get_u32()
	var match_time := buffer.get_float()
	var player_count := buffer.get_u8()
	var prop_count := buffer.get_u8()
	var clone_count := buffer.get_u8()
	if serial <= last_serial or not is_finite(match_time):
		return {}
	if player_count > MAX_PLAYERS or prop_count > MAX_PROPS or clone_count > MAX_CLONES:
		return {}
	var expected := SNAPSHOT_HEADER + PRIVATE_SIZE + player_count * PLAYER_SIZE
	expected += prop_count * PROP_SIZE + clone_count * CLONE_SIZE
	if expected != packet.size():
		return {}
	var walls: Array[int] = []
	for wall in 4:
		var mask := buffer.get_u8()
		mask |= buffer.get_u8()<<8
		mask |= buffer.get_u8()<<16
		walls.append(mask)
	var players := {}
	var props := []
	var clones := []
	for _index in range(player_count):
		var id := buffer.get_32()
		var player := {
			"pos": _get_vector(buffer), "vel": _get_velocity(buffer),
			"yaw": _get_angle(buffer), "pitch": _get_angle(buffer),
			"hp": buffer.get_u16() / 100.0, "kills": buffer.get_u16(), "deaths": buffer.get_u16(),
		}
		for timer: String in STATUS_TIMERS:
			player[timer] = _get_timer(buffer)
		var posture := buffer.get_u8()
		player.vault = bool(posture & 128)
		player.air_jump = bool(posture & 64)
		player.crouch = bool(posture & 1)
		player.grounded = bool(posture & 2)
		player.sliding = bool(posture & 4)
		player.dashing = bool(posture & 8)
		player.wall_mode = (posture >> 4) & 3
		var wall_data := buffer.get_u8()
		player.high_ledge = not player.wall_mode and bool(wall_data & 1)
		player.barrage_locked = not player.wall_mode and bool(wall_data & 2)
		player.pin_normal = Vector3.ZERO
		if player.wall_mode == 0 and player.pin > 0.0 and wall_data >= 4:
			var sector := (wall_data >> 2) - 1
			if sector >= PIN_SECTORS:
				return {}
			var angle := sector * TAU / PIN_SECTORS
			player.pin_normal = Vector3(cos(angle), 0.0, sin(angle))
		var wall_yaw := wall_data * TAU / 256.
		player.wall_normal = Vector3(cos(wall_yaw),0,sin(wall_yaw)) if player.wall_mode else Vector3.ZERO
		player.charge = buffer.get_u8() / 255.0
		player.mantle = buffer.get_u8() / 255.0
		var spell_state := buffer.get_u8()
		var tusk := spell_state >> 1
		var tusk_time := _get_timer(buffer)
		var rasengan := _get_timer(buffer)
		if tusk > Spells.TUSK_MAX or tusk_time > Spells.TUSK_TIME or ((tusk == 0) != (tusk_time == 0.0)):
			return {}
		if rasengan > Spells.RASENGAN_TIME or not player.pos.is_finite() or player.pos.length_squared() > 40000.0 or players.has(id):
			return {}
		player.astre_locked = bool(spell_state & 1)
		player.tusk = tusk
		player.tusk_time = tusk_time
		player.rasengan = rasengan
		players[id] = player
	for _index in range(prop_count):
		props.append({
			"pos": _get_vector(buffer),
			"rot": Vector3(_get_angle(buffer), _get_angle(buffer), _get_angle(buffer)),
		})
	for _index in range(clone_count):
		clones.append({"id": buffer.get_u32(), "pos": _get_vector(buffer), "yaw": _get_angle(buffer)})
	var ack := buffer.get_u32()
	var cooldowns := []
	for _index in COOLDOWN_COUNT:
		cooldowns.append(_get_timer(buffer))
	var marks := buffer.get_u8()
	if marks > 7:
		return {}
	return {
		"serial": serial,
		"state": {"walls":walls, "players": players, "props": props, "clones": clones, "time": match_time},
		"personal": {"ack": ack, "cd": cooldowns, "kunai": marks & 3, "marked": bool(marks & 4), "ult": buffer.get_u16() / 100.0},
	}

static func effect(epoch: int, event: Dictionary) -> PackedByteArray:
	var kind := FX_KINDS.find(event.get("kind", ""))
	var spell: int = event.get("spell", -1)
	if kind == -1 or spell < -1 or spell >= COOLDOWN_COUNT:
		return PackedByteArray()
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(EFFECT)
	buffer.put_u32(epoch)
	buffer.put_u8(kind)
	buffer.put_32(event.get("id", 0))
	buffer.put_32(event.get("target", 0))
	buffer.put_8(spell)
	_put_vector(buffer, event.get("a", Vector3.ZERO))
	_put_vector(buffer, event.get("b", Vector3.ZERO))
	buffer.put_float(event.get("value", 0.0))
	var packet := buffer.data_array
	var message: String = event.get("msg", "")
	var encoded := message.left(FX_MESSAGE_LIMIT).to_utf8_buffer()
	if encoded.size() > FX_MESSAGE_LIMIT:
		encoded = message.left(FX_MESSAGE_LIMIT >> 2).to_utf8_buffer()
	packet.append_array(encoded)
	return packet

static func read_effect(packet: PackedByteArray, epoch: int) -> Dictionary:
	if packet.size() < FX_HEADER or packet.size() > FX_HEADER + FX_MESSAGE_LIMIT:
		return {}
	var buffer := _read(packet)
	if buffer.get_u32() != epoch:
		return {}
	var kind := buffer.get_u8()
	if kind >= FX_KINDS.size():
		return {}
	var event := {
		"kind": FX_KINDS[kind], "id": buffer.get_32(), "target": buffer.get_32(),
		"spell": buffer.get_8(), "a": _get_vector(buffer), "b": _get_vector(buffer),
		"value": buffer.get_float(), "msg": packet.slice(FX_HEADER).get_string_from_utf8(),
	}

	if event.spell < -1 or event.spell >= COOLDOWN_COUNT or not event.a.is_finite() or not event.b.is_finite() or not is_finite(event.value):
		return {}
	return event

static func voice(epoch: int, source: int, bytes: PackedByteArray) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(VOICE)
	buffer.put_u32(epoch)
	buffer.put_u32(source)
	var packet := buffer.data_array
	packet.append_array(bytes)
	return packet

static func read_voice(packet: PackedByteArray, epoch: int) -> Dictionary:
	if packet.size() <= 9 or packet.size() > 9 + VOICE_LIMIT:
		return {}
	var buffer := _read(packet)
	if buffer.get_u32() != epoch:
		return {}
	return {"id": buffer.get_u32(), "bytes": packet.slice(9)}

static func _read(packet: PackedByteArray) -> StreamPeerBuffer:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = packet
	buffer.seek(1)
	return buffer

static func _put_vector(buffer: StreamPeerBuffer, vector: Vector3) -> void:
	buffer.put_float(vector.x)
	buffer.put_float(vector.y)
	buffer.put_float(vector.z)

static func _get_vector(buffer: StreamPeerBuffer) -> Vector3:
	return Vector3(buffer.get_float(), buffer.get_float(), buffer.get_float())

static func _put_velocity(buffer: StreamPeerBuffer, vector: Vector3) -> void:
	buffer.put_16(clampi(roundi(vector.x * 100.0), -32767, 32767))
	buffer.put_16(clampi(roundi(vector.y * 100.0), -32767, 32767))
	buffer.put_16(clampi(roundi(vector.z * 100.0), -32767, 32767))

static func _get_velocity(buffer: StreamPeerBuffer) -> Vector3:
	return Vector3(buffer.get_16(), buffer.get_16(), buffer.get_16()) / 100.0

static func _put_angle(buffer: StreamPeerBuffer, angle: float) -> void:
	buffer.put_16(roundi(wrapf(angle, -PI, PI) * 32767.0 / PI))

static func _get_angle(buffer: StreamPeerBuffer) -> float:
	return buffer.get_16() * PI / 32767.0

static func _put_timer(buffer: StreamPeerBuffer, seconds: float) -> void:
	buffer.put_u16(clampi(roundi(seconds * 1000.0), 0, 65535))

static func _get_timer(buffer: StreamPeerBuffer) -> float:
	return buffer.get_u16() / 1000.0
