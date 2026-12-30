extends Node

const Dns = preload("res://net/tunnel_dns.gd")
const NAMESERVER := "kevin.ns.cloudflare.com"
const POLL_INTERVAL := 500
const DNS_INTERVAL := 1000
const DNS_FALLBACK := 1500
const Route = preload("res://net/cloud_route.gd")
const STARTUP_TIMEOUT := 60000
# Cloudflare peut publier un nom longtemps après la connexion du tunnel.
const PUBLISH_TIMEOUT := 25 * 60 * 1000
const WATCH_TIMEOUT := 12000
const WSS_TIMEOUT := 30000
const PENDING := "Lien bientôt prêt…"
static var _link_pattern := RegEx.create_from_string(
	"https://([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?[.]trycloudflare[.]com)/?(?=[\\s|\"']|$)"
)

var link := ""
var status := ""
var failed := false

var _pid := -1
var _watch_pid := -1
var _executable := ""
var _directory := ""
var _config := ""
var _log := ""
var _watch_ready := ""
var _port := 0
var _deadline := 0
var _next_poll := 0
var _host := ""
var _resolve_id := IP.RESOLVER_INVALID_ID
var _dns := PacketPeerUDP.new()
var _question := PackedByteArray()
var _next_dns := 0

var dns_method := ""
var _standby := false
var _https: HTTPRequest
var _registered := 0
var _dns_reply := 0
var _next_watch := 0
var _route: Route
var _use_route := false
var _address := ""
var _next_https := 0
var _probe: WebSocketMultiplayerPeer
var _probe_end := 0
var _next_probe := 0

func activate() -> void:
	_standby = false
	_next_poll = 0
	_deadline = maxi(_deadline, Time.get_ticks_msec() + (WSS_TIMEOUT if not dns_method.is_empty() else 25000))

func start(port: int, standby := false) -> void:
	stop()
	_standby = standby
	if OS.get_name() not in ["Windows", "Linux"]:
		_fail("Le tunnel Cloudflare est indisponible sur ce système.")
		return
	var install_dir := OS.get_executable_path().get_base_dir()
	var windows := OS.get_name() == "Windows"
	var executable_name := "cloudflared.exe" if windows else "cloudflared"
	_executable = install_dir.path_join(executable_name)
	if not windows and OS.has_feature("editor") and OS.has_environment("ICS_CLOUDFLARED"):
		_executable = OS.get_environment("ICS_CLOUDFLARED")
	if not _executable.is_absolute_path() or not FileAccess.file_exists(_executable):
		_fail("%s introuvable. Vérifie le dossier du jeu." % executable_name)
		return

	var watcher := install_dir.path_join("tunnel-watch.exe")
	if windows and not FileAccess.file_exists(watcher):
		_fail("tunnel-watch.exe introuvable. Vérifie le dossier du jeu.")
		return
	_port = port
	_directory = ProjectSettings.globalize_path("user://quick-tunnel-%d" % OS.get_process_id())
	_config = _directory.path_join("VIDE.yml")
	_log = _directory.path_join("tunnel.log")
	_watch_ready = _directory.path_join("watch.ready")
	if DirAccess.make_dir_recursive_absolute(_directory) != OK:
		_fail("Impossible de préparer le dossier du tunnel.")
		return
	for path in [_log, _watch_ready]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			_fail("Impossible d’effacer les anciens fichiers du tunnel.")
			return
	var config := FileAccess.open(_config, FileAccess.WRITE)
	if config == null:
		_fail("Impossible de créer la configuration du tunnel.")
		return
	config.store_string("{}\n")
	var write_error := config.get_error()
	config.close()
	if write_error != OK:
		_fail("Impossible d’écrire la configuration du tunnel.")
		return
	status = PENDING
	_resolve_id = IP.resolve_hostname_queue_item(NAMESERVER, IP.TYPE_IPV4)
	set_process(true)
	if windows:
		_watch_pid = OS.create_process(watcher, [str(OS.get_process_id()), _directory], false)
		_deadline = Time.get_ticks_msec() + WATCH_TIMEOUT
		if _watch_pid <= 0:
			_fail("Impossible de lancer le surveillant du tunnel.")
	else:
		_launch()

func _launch() -> void:
	var args := [
		"tunnel", "--config", _config, "--logfile", _log, "--no-autoupdate",
		"--protocol", "http2",
		"--url", "http://127.0.0.1:%d/" % _port,
	]
	_pid = OS.create_process(_executable, args, false)
	_deadline = Time.get_ticks_msec() + STARTUP_TIMEOUT
	if _pid <= 0:
		_fail("Impossible de lancer cloudflared. Vérifie le dossier du jeu.")

# Le surveillant Windows doit être prêt avant le démarrage du processus.
func pump_launch() -> void:
	var now := Time.get_ticks_msec()
	if _watch_pid <= 0 or _pid > 0 or now < _next_watch:
		return
	_next_watch = now + 40
	if FileAccess.file_exists(_watch_ready):
		_launch()
	elif now >= _deadline:
		_fail("Le surveillant du tunnel n’a pas démarré. Réessaie.")

func _process(_delta: float) -> void:
	pump_launch()
	var now := Time.get_ticks_msec()
	# Les contrôles disque et processus restent à 2 Hz. DNS et TLS sont
	# non bloquants et avancent dès la réception d’un paquet.
	if now >= _next_poll:
		_next_poll = now + POLL_INTERVAL
		if _watch_pid > 0 and not OS.is_process_running(_watch_pid):
			_watch_pid = -1
			_fail("Le surveillant du tunnel s’est arrêté. Réessaie.")
			return
		if _pid <= 0:return
		if not OS.is_process_running(_pid):
			_pid = -1
			var journal := FileAccess.get_file_as_string(_log) if FileAccess.file_exists(_log) else ""
			_fail(_error_message(journal))
			return
		if _registered == 0 and FileAccess.file_exists(_log):
			_read_journal(FileAccess.get_file_as_string(_log), now)
		if _registered and dns_method.is_empty():
			var seconds := floori((now-_registered)*.001)
			if seconds < 30:
				status = "Lien bientôt prêt… Publication DNS · %d s" % seconds
			else:
				status = "Cloudflare prépare le lien depuis %d min %02d s. Tu peux choisir tes sorts." % [floori(seconds/60.),seconds%60]
	if _pid <= 0 or not link.is_empty():return
	if _standby and _registered and not dns_method.is_empty():return
	if now >= _deadline:
		if not _registered:
			_fail("Tunnel non enregistré. Vérifie les sorties TCP 443 et 7844.")
		elif dns_method.is_empty():
			_fail("Le lien Cloudflare ne répond pas encore au DNS. Réessaie.")
		else:
			_fail("Connexion WSS au salon impossible. Vérifie ton réseau puis réessaie.")
		return
	if _host.is_empty():return
	if dns_method.is_empty():
		if _check_dns(now):
			_confirm_dns("UDP 53")
		elif now >= _next_https and _https == null and (not _dns_reply or now-_dns_reply > 5000):
			_start_https(now)
	if _registered and not _standby and not dns_method.is_empty():
		_check_wss(now)

func _read_journal(journal: String, now: int) -> void:
	if _host.is_empty():
		_host = _announced_host(journal)
		if _host.is_empty():return
		_next_https = now + DNS_FALLBACK
	if journal.contains("Registered tunnel connection"):
		_registered = maxi(1, now)
		_deadline = now + (PUBLISH_TIMEOUT if dns_method.is_empty() else WSS_TIMEOUT)

func _start_https(now: int) -> void:
	_next_https = now + (15000 if _registered and now-_registered>90000 else 3000)
	_https = HTTPRequest.new()
	_https.timeout = 5.0
	_https.body_size_limit = 16384
	_https.max_redirects = 0
	add_child(_https)
	_https.request_completed.connect(_on_https)
	var url := "https://cloudflare-dns.com/dns-query?name=" + _host + "&type=A"
	if _https.request(url, ["Accept: application/dns-json"]) != OK:
		_drop_https()

func _on_https(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_drop_https()
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		_address = Dns.https_ipv4(body, _host)
		if not _address.is_empty():_confirm_dns("HTTPS")

func _drop_https() -> void:
	if _https != null:
		_https.request_completed.disconnect(_on_https)
		_https.cancel_request()
		_https.queue_free()
		_https = null

func _confirm_dns(method: String) -> void:
	dns_method = method
	status = "Lien bientôt prêt… Vérification de la connexion."
	if _registered:_deadline = Time.get_ticks_msec()+WSS_TIMEOUT
	_close_dns()
	_drop_https()

# La sonde traverse le même tunnel qu’un invité. Elle n’envoie jamais de
# présentation, donc elle ne réserve aucune place dans le salon.
func _check_wss(now: int) -> void:
	if _probe == null:
		if now < _next_probe:
			return
		_probe = WebSocketMultiplayerPeer.new()
		IP.clear_cache(_host)
		_probe_end = now + (5500 if _use_route else 3000)
		_next_probe = now + 1200
		var url := "wss://" + _host
		if _use_route:
			_route = Route.new()
			add_child(_route)
			url = _route.open(_host, _address)
		_use_route = not _use_route
		if url.is_empty() or _probe.create_client(url) != OK:
			_close_probe()
		return
	_probe.poll()
	var state := _probe.get_connection_status()
	if state == MultiplayerPeer.CONNECTION_CONNECTED and _probe.get_unique_id() > 1:
		_close_probe()
		link = "https://" + _host
		status = "Lien prêt"
	elif now >= _probe_end or state == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_close_probe()

func _close_probe() -> void:
	if _probe != null:
		_probe.close()
		_probe = null
	if _route != null:
		_route.stop()
		_route.queue_free()
		_route = null

static func _find_host(journal: String) -> String:
	if not journal.contains("Registered tunnel connection"):
		return ""
	return _announced_host(journal)

static func _announced_host(journal: String) -> String:
	for entry in _link_pattern.search_all(journal):
		var host := entry.get_string(1)
		if host != "api.trycloudflare.com":
			return host
	return ""

static func _error_message(journal: String) -> String:
	var reason := journal.to_lower()
	if "429" in reason or "rate limit" in reason:
		return "Cloudflare limite les créations de liens. Attends quelques minutes avant de réessayer."
	if "no such host" in reason or "getaddrinfow" in reason:
		return "Adresse de Cloudflare introuvable. Vérifie le DNS de ta connexion."
	if "7844" in reason:
		return "Connexion au tunnel interrompue. Vérifie la sortie TCP 7844."
	return "Cloudflared s’est arrêté. Vérifie ta connexion puis réessaie."

func _check_dns(now: int) -> bool:
	if _dns.is_socket_connected():
		while _dns.get_available_packet_count() > 0:
			var packet := _dns.get_packet()
			# Un NXDOMAIN autoritaire est une réponse valide. Ne pas mettre
			# ce nom en cache négatif chez le résolveur de secours.
			if Dns.is_authoritative(packet, _question):_dns_reply = now
			if Dns.has_answer(packet, _question, _host):
				return true
		if now >= _next_dns:
			_question = Dns.query(_host, randi() & 0xffff)
			_dns.put_packet(_question)
			_next_dns = now + (4000 if _registered and now-_registered>90000 else DNS_INTERVAL)
	elif _resolve_id == IP.RESOLVER_INVALID_ID:
		if now >= _next_dns:
			# La résolution locale ne sert qu’à trouver le serveur autoritaire.
			_resolve_id = IP.resolve_hostname_queue_item(NAMESERVER, IP.TYPE_IPV4)
			_next_dns = now + (4000 if _registered and now-_registered>90000 else DNS_INTERVAL)
	else:
		var result := IP.get_resolve_item_status(_resolve_id)
		if result == IP.RESOLVER_STATUS_DONE:
			var nameserver := IP.get_resolve_item_address(_resolve_id)
			_close_dns()
			if _dns.connect_to_host(nameserver, 53) == OK:
				_next_dns = now
				return _check_dns(now)
		elif result != IP.RESOLVER_STATUS_WAITING:
			_close_dns()
	return false

func _close_dns() -> void:
	if _resolve_id != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_resolve_id)
		_resolve_id = IP.RESOLVER_INVALID_ID
	_dns.close()
	_question.clear()

func _fail(reason: String) -> void:
	stop()
	status = reason
	failed = true

func stop() -> void:
	set_process(false)
	_close_probe()
	_drop_https()
	_close_dns()
	dns_method = ""
	_standby = false
	_registered = 0
	_next_watch = 0
	_dns_reply = 0
	_address = ""
	_use_route = false
	_next_https = 0
	_next_probe = 0
	for pid in [_pid, _watch_pid]:
		if pid > 0 and OS.is_process_running(pid):
			OS.kill(pid)
	_pid = -1
	_watch_pid = -1
	for path in [_config, _log, _watch_ready, _directory]:
		if not path.is_empty():
			DirAccess.remove_absolute(path)
	_config = ""
	_log = ""
	_watch_ready = ""
	_directory = ""
	_host = ""
	_next_poll = 0
	_next_dns = 0
	link = ""
	status = ""
	failed = false

func _exit_tree() -> void:
	stop()
