extends SceneTree

const Invite = preload("res://net/invite.gd")
const Tunnel = preload("res://net/tunnel.gd")
const Dns = preload("res://net/tunnel_dns.gd")

func _initialize() -> void:
	if not _test_invites() or not _test_journal() or not _test_dns():
		quit(1)
		return
	print("Invitations, journal du tunnel et réponses DNS hors connexion OK")
	quit()

func _test_invites() -> bool:
	var cloud := "wss://test-local-salon.trycloudflare.com"
	var examples := {
		"<https://test-local-salon.trycloudflare.com/>":cloud,
		String.chr(0xfeff)+"test-local-salon"+String.chr(0x2060):cloud,
		"\ufeffhttps://test-local-\u200bsalon.trycloudflare.com\u00a0":cloud,
		" \nHTTPS://Test-Local-Salon.TryCloudflare.Com/\t": cloud,
		"test-local-salon.trycloudflare.com": cloud,
		" Test-Local-Salon ": cloud,
		cloud: cloud,
		"127.0.0.1": "ws://127.0.0.1:7777",
		"localhost": "ws://127.0.0.1:7777",
		"10.0.0.8:7777": "ws://10.0.0.8:7777",
		"ws://192.168.56.42:7777/": "ws://192.168.56.42:7777",
		"172.16.0.1": "ws://172.16.0.1:7777",
		"172.31.255.42": "ws://172.31.255.42:7777",
		"169.254.2.3": "ws://169.254.2.3:7777",
		"::1": "ws://[::1]:7777",
		"WS://[FD12::4]:7777": "ws://[fd12::4]:7777",
	}
	for example in examples:
		if Invite.parse(example) != {"address": examples[example]}:
			printerr("Invitation rejetée ou mal normalisée : ", example)
			return false
	for invalid in [
		"", "salon", "salon test", "-test-local", "test-local-", "test_local",
		"test-local.example.org", "test-local.trycloudflare.com.example.org", "api.trycloudflare.com",
		"https://wss://test-local.trycloudflare.com", "http://test-local.trycloudflare.com",
		cloud + "?a=5", cloud + "/partie", cloud + "/#salon=KASUMI",
		"12.5.0.1", "172.15.0.1", "172.32.0.1", "8.8.8.8", "192.168.0.256",
		"192.168.0.1:7778", "192.168.0.001", "[192.168.0.1]:7777",
		"0.0.0.0", "::", "::ffff:8.8.8.8", "2001:4860::1", "[::1]:7778",
	]:
		if not Invite.parse(invalid).is_empty():
			printerr("Invitation invalide acceptée : ", invalid)
			return false
	return true

func _test_journal() -> bool:
	var startup := "Requesting on https://api.trycloudflare.com/\n"
	var registered := "Registered tunnel connection\n"
	var invalid_candidate := "| https://fake.trycloudflare.com.example.org |\n"
	var announced := "| https://test-local.trycloudflare.com |\n"
	var tunnel=Tunnel.new()
	tunnel._read_journal(startup+announced, 1000)
	var ok=tunnel._host=="test-local.trycloudflare.com" and not tunnel._registered and tunnel._next_https==2500
	tunnel._confirm_dns("fixture")
	ok=ok and tunnel.link.is_empty() and not tunnel._registered and tunnel._probe==null
	tunnel._read_journal(startup+announced+registered, 3500)
	ok=ok and tunnel._registered==3500 and tunnel.link.is_empty()
	tunnel.stop()
	ok=ok and tunnel._host.is_empty() and tunnel._registered==0 and tunnel.dns_method.is_empty()
	tunnel.free()
	if not ok:
		printerr("Enregistrement et publication ne doivent pas dévoiler le lien avant la sonde.")
		return false
	if not Tunnel._find_host(startup + announced).is_empty() \
		or not Tunnel._find_host(startup + registered + invalid_candidate).is_empty() \
		or Tunnel._find_host(startup + invalid_candidate + announced + registered) != "test-local.trycloudflare.com":
		printerr("Extraction du lien du salon incorrecte.")
		return false
	return true

func _test_dns() -> bool:
	var host := "test-local.trycloudflare.com"
	var record := {"Status":0,"Answer":[{"name":host+".","type":1,"data":"192.0.2.1"}]}
	var payload := JSON.stringify(record).to_utf8_buffer()
	if not Dns.has_https_answer(payload,host) or Dns.has_https_answer(payload,"autre.trycloudflare.com"):
		printerr("Contrôle du nom DNS HTTPS incorrect.")
		return false
	for invalid_https in [
		{"Status":0,"Answer":[{"name":host,"type":1,"data":"127.0.0.1"}]},
		{"Status":0,"Answer":[{"name":host,"type":1,"data":"192.168.10.90"}]},
		{"Status":0,"Answer":[{"name":host,"type":1,"data":"169.254.169.254"}]},
		{"Status":3, "Answer":record.Answer}, {"Status":0, "Answer":{}},
		{"Status":0,"Answer":[{"name":host,"type":28,"data":"::1"}]},
		{"Status":0,"Answer":[{"name":host,"type":1,"data":"erreur"}]}, [],null,
	]:
		if Dns.has_https_answer(JSON.stringify(invalid_https).to_utf8_buffer(),host):
			printerr("Réponse DNS HTTPS invalide acceptée.")
			return false
	var question := Dns.query(host, 0x1342)
	if question.hex_encode() != "1342000000010000000000000a746573742d6c6f63616c0d747279636c6f7564666c61726503636f6d0000010001":
		printerr("Requête DNS inattendue.")
		return false
	var response := question.duplicate()
	response[2] = 0x84
	response[7] = 1
	# Le nom de la réponse pointe vers le nom de la question (offset 12).
	response.append_array(PackedByteArray([0xc0, 0x0c, 0, 1, 0, 1, 0, 0, 0, 60, 0, 4, 192, 0, 2, 1]))
	var missing := _with_byte(response,3,3)
	if not Dns.is_authoritative(missing,question) or Dns.has_answer(missing,question,host) or Dns.is_authoritative(_with_byte(missing,0,1),question):
		printerr("Distinction entre DNS bloqué et nom encore absent incorrecte.")
		return false
	if not Dns.has_answer(response, question, host):
		printerr("Réponse DNS autoritaire A rejetée.")
		return false
	var cname := response.slice(0, question.size())
	cname.append_array(PackedByteArray([0xc0, 0x0c, 0, 5, 0, 1, 0, 0, 0, 60, 0, 2, 0xc0, 0x17]))
	if not Dns.has_answer(cname, question, host):
		printerr("Réponse DNS autoritaire CNAME rejetée.")
		return false
	for invalid in [
		response.slice(0, -1), response.slice(0, question.size()), PackedByteArray(),
		_with_byte(response, 0, 0x99), _with_byte(response, 2, 0x80),
		_with_byte(response, 2, 0x86), _with_byte(response, 3, 0x03),
		_with_byte(response, 13, 0x78), _with_byte(response, 7, 0),
		_with_byte(response, question.size() + 1, 0xff),
	]:
		if Dns.has_answer(invalid, question, host):
			printerr("Réponse DNS invalide acceptée.")
			return false
	return true

func _with_byte(packet: PackedByteArray, offset: int, value: int) -> PackedByteArray:
	var copy := packet.duplicate()
	copy[offset] = value
	return copy
