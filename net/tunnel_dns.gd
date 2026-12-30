extends RefCounted

const _HEADER_SIZE := 12
const _A := 1
const _CNAME := 5
const _IN := 1

static func query(host: String, id: int) -> PackedByteArray:
	var packet := PackedByteArray([id >> 8, id & 0xff, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0])
	for label in host.split("."):
		packet.append(label.length())
		packet.append_array(label.to_ascii_buffer())
	packet.append_array(PackedByteArray([0, 0, _A, 0, _IN]))
	return packet

static func is_authoritative(packet: PackedByteArray, question: PackedByteArray) -> bool:
	if question.size() <= _HEADER_SIZE or packet.size() < question.size() or _u16(packet, 0) != _u16(question, 0):
		return false
	# Réponse autoritaire à une requête standard, sans troncature, y compris NXDOMAIN.
	if (_u16(packet, 2) & 0xfe0f) not in [0x8400, 0x8403] or _u16(packet, 4) != 1:
		return false
	return packet.slice(_HEADER_SIZE, question.size()) == question.slice(_HEADER_SIZE)

static func has_answer(packet: PackedByteArray, question: PackedByteArray, host: String) -> bool:
	if not is_authoritative(packet, question) or (_u16(packet, 2) & 15) != 0:
		return false
	var offset := question.size()
	for _record in range(_u16(packet, 6)):
		var name := _read_name(packet, offset)
		if name.is_empty():
			return false
		offset = name.end
		if offset + 10 > packet.size():
			return false
		var type := _u16(packet, offset)
		var is_internet := _u16(packet, offset + 2) == _IN
		var size := _u16(packet, offset + 8)
		offset += 10
		if offset + size > packet.size():
			return false
		if name.host == host and is_internet:
			if type == _A and size == 4:
				return true
			if type == _CNAME:
				var target := _read_name(packet, offset)
				if not target.is_empty() and not target.host.is_empty() and target.end == offset + size:
					return true
		offset += size
	return false

static func _read_name(packet: PackedByteArray, offset: int) -> Dictionary:
	var labels := PackedStringArray()
	var end := -1
	var length := 0
	while offset < packet.size():
		var marker := packet[offset]
		if marker == 0:
			return {"host": ".".join(labels).to_lower(), "end": offset + 1 if end == -1 else end}
		if (marker & 0xc0) == 0xc0:
			if offset + 1 >= packet.size():
				return {}
			var pointer := _u16(packet, offset) & 0x3fff
			if pointer < _HEADER_SIZE or pointer >= offset:
				return {}
			if end == -1:
				end = offset + 2
			offset = pointer
			continue
		length += marker + 1
		if marker > 63 or length > 254 or offset + marker >= packet.size():
			return {}
		labels.append(packet.slice(offset + 1, offset + marker + 1).get_string_from_ascii())
		offset += marker + 1
	return {}

static func _u16(packet: PackedByteArray, offset: int) -> int:
	return (packet[offset] << 8) | packet[offset + 1]

# Secours lorsque le réseau filtre les demandes UDP vers un DNS externe.
static func has_https_answer(body: PackedByteArray, host: String) -> bool:
	return not https_ipv4(body,host).is_empty()

static func https_ipv4(body:PackedByteArray,host:String) -> String:
	var doc = JSON.parse_string(body.get_string_from_utf8())
	if not doc is Dictionary or doc.get("Status") != 0 or not doc.get("Answer") is Array:
		return ""
	for rr in doc.Answer:
		if not rr is Dictionary or rr.get("type") != _A:
			continue
		var address = rr.get("data")
		if rr.get("name") is String and rr.name.to_lower().trim_suffix(".") == host \
			and address is String and public_ipv4(address):
			return address
	return ""

static func public_ipv4(address: String) -> bool:
	if address.contains(":") or not address.is_valid_ip_address():return false
	var o := address.split(".")
	if o.size()!=4:return false
	var a := int(o[0])
	var b := int(o[1])
	return not (a in [0,10,127] or a>=224 or (a==169 and b==254) or (a==192 and (b==168 or (b==0 and int(o[2])==0))) or (a==172 and b>=16 and b<32) or (a==100 and b>=64 and b<128) or (a==198 and b in [18,19]))
