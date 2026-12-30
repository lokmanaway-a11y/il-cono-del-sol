extends RefCounted

const PORT := 7777
const SUFFIX := ".trycloudflare.com"
static var _hostname := RegEx.create_from_string("^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?[.]trycloudflare[.]com$")
static var _slug := RegEx.create_from_string("^[a-z0-9]+(?:-[a-z0-9]+)+$")

static func parse(value: String) -> Dictionary:
	# Un littéral constitué seulement du BOM devient vide dans le bytecode
	# exporté de Godot. Filtrer les caractères du presse-papiers par code.
	if value.length()>1024:return {}
	var input := ""
	for i in value.length():
		match value.unicode_at(i):
			0xfeff, 0x200b, 0x2060:continue
			0xa0, 0x202f:input+=" "
			_:input+=value[i]
	input=input.strip_edges().to_lower()
	if input.begins_with("<") and input.ends_with(">"):
		input=input.substr(1,input.length()-2).strip_edges()
	input=input.trim_suffix("/")
	var host := input.trim_prefix("https://") if input.begins_with("https://") else input.trim_prefix("wss://")
	if host == input and not host.ends_with(SUFFIX) and _slug.search(host):
		host += SUFFIX
	if host != "api" + SUFFIX and _hostname.search(host):
		return {"address": "wss://" + host}
	return _local_address(input.trim_prefix("ws://"))

static func _local_address(host: String) -> Dictionary:
	var port := ":%d" % PORT
	if host.begins_with("["):
		var close := host.find("]")
		if close == -1 or host.substr(close + 1) not in ["", port]:
			return {}
		host = host.substr(1, close - 1)
		if not host.contains(":"):
			return {}
	if host.count(":") > 1:
		if _is_local_ipv6(host):
			return {"address": "ws://[%s]%s" % [host, port]}
		return {}
	host = host.trim_suffix(port)
	if host == "localhost":
		host = "127.0.0.1"
	if _is_local_ipv4(host):
		return {"address": "ws://" + host + port}
	return {}

static func _is_local_ipv4(host: String) -> bool:
	var octets := host.split(".")
	if octets.size() != 4 or not host.is_valid_ip_address():
		return false
	for octet in octets:
		if str(int(octet)) != octet:
			return false
	var first := int(octets[0])
	var second := int(octets[1])
	return first in [10, 127] or (first == 192 and second == 168) \
		or (first == 172 and second >= 16 and second <= 31) or (first == 169 and second == 254)

static func _is_local_ipv6(host: String) -> bool:
	if not host.is_valid_ip_address():
		return false
	var loopback := host.ends_with("1") and host.replace(":", "").replace("0", "") == "1"
	return loopback or host.left(2) in ["fc", "fd"] or host.left(3) in ["fe8", "fe9", "fea", "feb"]
