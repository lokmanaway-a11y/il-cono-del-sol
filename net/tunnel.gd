extends Node
# Quick Tunnel temporaire. Aucun compte ou jeton stocké dans le jeu.
const VERSION := "2026.12.2"
const URL := "https://github.com/cloudflare/cloudflared/releases/download/" + VERSION + "/cloudflared-windows-amd64.exe"
const SHA := "6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264"
const EXE := "user://cloudflared-" + VERSION + ".exe"
var link := ""
var status := ""
var failed := false
var _pid := -1
var _request: HTTPRequest
var _log := ""
var _deadline := 0
var _next := 0
var _port := 0
var local_url := ""
var _portal := -1
var _http_port := 0

func connect_guest(origin: String) -> void:
	stop()
	failed = false
	local_url = origin.trim_suffix("/").replace("https://","wss://").replace("http://","ws://") + "/partie"
	status = "Connexion au salon…"

func start(port: int) -> void:
	stop()
	_port = port
	failed = false
	if OS.get_name() != "Windows":
		status = "WebSocket local"
		return
	var dir := OS.get_executable_path().get_base_dir()
	if not FileAccess.file_exists(dir.path_join("web/index.wasm.gz")):
		_fail("Dossier web absent. Extrais le ZIP entier.")
		return
	var probe := TCPServer.new()
	if probe.listen(0, "127.0.0.1") != OK:
		_fail("Impossible de réserver le port Web.")
		return
	_http_port = probe.get_local_port()
	probe.stop()
	_portal = OS.create_process(dir.path_join("serveur-web.exe"),
		[str(port), str(_http_port), str(OS.get_process_id())],false)
	if _portal <= 0:
		_fail("Serveur Web indisponible.")
		return
	if FileAccess.file_exists(EXE) and FileAccess.get_sha256(EXE) == SHA:
		_launch()
		return
	status = "Téléchargement de cloudflared…"
	_request = HTTPRequest.new()
	add_child(_request)
	_request.use_threads = true
	_request.download_file = EXE + ".part"
	_request.body_size_limit = 60000000
	_request.timeout = 150
	_request.request_completed.connect(_downloaded)
	if _request.request(URL) != OK:
		_fail("GitHub inaccessible.")

func _downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_request.queue_free()
	_request = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("Téléchargement impossible. Vérifie GitHub.")
	elif FileAccess.get_sha256(EXE + ".part") != SHA:
		_fail("Fichier cloudflared invalide.")
	elif DirAccess.rename_absolute(EXE + ".part", EXE) != OK:
		_fail("Installation de cloudflared impossible.")
	else:
		_launch()

func _launch() -> void:
	status = "Ouverture du tunnel…"
	_log = "user://tunnel-%d-%d.log" % [OS.get_process_id(), Time.get_ticks_usec()]
	var args := ["tunnel", "--no-autoupdate", "--protocol", "http2", "--logfile",
		ProjectSettings.globalize_path(_log), "--url", "http://127.0.0.1:%d" % _http_port]
	_pid = OS.create_process(ProjectSettings.globalize_path(EXE), args, false)
	_deadline = Time.get_ticks_msec() + 45000
	if _pid <= 0:
		_fail("Impossible de lancer cloudflared.")

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _next: return
	_next = now + 500
	if _portal > 0 and not OS.is_process_running(_portal):
		_portal = -1
		_fail("Serveur Web interrompu.")
		return
	if _request != null:
		status = "Cloudflared · %d / 56 Mo" % (_request.get_downloaded_bytes() / 1000000)
	if _pid <= 0: return
	if not OS.is_process_running(_pid):
		_pid = -1
		_fail("Tunnel arrêté. Vérifie le réseau.")
	elif link.is_empty() and local_url.is_empty():
		if now > _deadline:
			_fail("Cloudflare ne répond pas.")
		elif FileAccess.file_exists(_log):
			var log_text := FileAccess.get_file_as_string(_log)
			if not log_text.contains("Registered tunnel connection"): return
			var pattern := RegEx.create_from_string("https://[a-z0-9-]+[.]trycloudflare[.]com")
			var found := pattern.search(log_text)
			if found:
				link = found.get_string()
				status = "Lien prêt"

func _fail(reason: String) -> void:
	stop()
	status = reason
	failed = true

func diagnosis() -> String:
	return "Salon inaccessible. Vérifie que l’hôte est en ligne puis réessaie."

func stop() -> void:
	if _portal > 0 and OS.is_process_running(_portal):
		OS.kill(_portal)
	_portal = -1
	if _request != null:
		_request.cancel_request()
		_request.queue_free()
		_request = null
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	if not _log.is_empty() and FileAccess.file_exists(_log):
		DirAccess.remove_absolute(_log)
	_log = ""
	link = ""
	local_url = ""
	status = ""

func _exit_tree() -> void:
	stop()
