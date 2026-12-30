extends Node
# Voie de secours si le résolveur du PC n'a pas encore le lien.
# Godot construit l'en-tête Host à partir de l'URL de connexion. Il faut donc
# garder le nom de l'invitation dans Host ET dans TLS, même en joignant une IPv4.
const Invite := preload("res://net/invite.gd")
const Dns := preload("res://net/tunnel_dns.gd")
const LOCAL := "127.0.0.1"
const LIMIT := 16384
var _host := ""
var _server := TCPServer.new()
var _local:StreamPeerTCP
var _remote:StreamPeerTCP
var _secure:StreamPeerTLS
var _request:HTTPRequest
var _prefix := ""
var _headers := PackedByteArray()
var _sent := false
var _up := PackedByteArray()
var _down := PackedByteArray()
var _limit := 0

func open(host:String, address: String = "") -> String:
	if host.is_empty() or Invite.parse(host).get("address","") != "wss://"+host:
		return ""
	_host=host
	if not address.is_empty():
		if not Dns.public_ipv4(address):return ""
		var local := _listen()
		if local.is_empty() or not _connect_remote(address,443):
			stop()
			return ""
		return local
	_request=HTTPRequest.new()
	add_child(_request)
	_request.timeout=3.
	_request.max_redirects=0
	_request.body_size_limit=LIMIT
	_request.request_completed.connect(_resolved)
	var url:="https://cloudflare-dns.com/dns-query?type=A&name="+host
	if _request.request(url,["Accept: application/dns-json"])!=OK:return ""
	return _listen()

# Un seul client local. Validation du chemin aléatoire avant tout envoi externe.
func _listen() -> String:
	if _server.listen(0,LOCAL)!=OK:return ""
	var token:=Crypto.new().generate_random_bytes(20).hex_encode()
	if token.length()!=40:return ""
	var destination:=LOCAL+":"+str(_server.get_local_port())
	_prefix="GET /"+token+" HTTP/1.1\r\nHost: "+destination+"\r\n"
	_limit=Time.get_ticks_msec()+6000
	return "ws://"+destination+"/"+token

func _resolved(result:int, code:int, _h:PackedStringArray, body:PackedByteArray):
	if not _limit:return
	var address:=Dns.https_ipv4(body,_host) if result==HTTPRequest.RESULT_SUCCESS and code==200 else ""
	if address.is_empty() or not _connect_remote(address,443):
		stop()

func _connect_remote(address:String, port:int) -> bool:
	_remote=StreamPeerTCP.new()
	return _remote.connect_to_host(address,port)==OK

func _tls_options() -> TLSOptions:
	return TLSOptions.client()

func _process(_dt:float):
	if not _limit:return
	if not _sent and Time.get_ticks_msec()>=_limit:
		stop()
		return
	if _local==null and _server.is_connection_available():
		_local=_server.take_connection()
		_server.stop()
		if _local==null:
			stop()
			return
		_local.set_no_delay(true)
	if _local!=null:
		_local.poll()
		if _local.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
			stop()
			return
	if _remote==null:return
	_remote.poll()
	var state:=_remote.get_status()
	if state==StreamPeerTCP.STATUS_CONNECTING:return
	if state!=StreamPeerTCP.STATUS_CONNECTED:
		stop()
		return
	if _secure==null:
		_remote.set_no_delay(true)
		_secure=StreamPeerTLS.new()
		if _secure.connect_to_stream(_remote,_host,_tls_options())!=OK:
			stop()
			return
	_secure.poll()
	if _secure.get_status()==StreamPeerTLS.STATUS_HANDSHAKING:return
	if _secure.get_status()!=StreamPeerTLS.STATUS_CONNECTED:
		stop()
		return
	if _local==null:return
	if not _sent:
		var available:=_local.get_available_bytes()
		if available<=0:return
		if _headers.size()+available>4096:
			stop()
			return
		var head:=_local.get_partial_data(available)
		if head[0]!=OK:
			stop()
			return
		_headers.append_array(head[1])
		var text:=_headers.get_string_from_ascii()
		if not text.ends_with("\r\n\r\n"):return
		if not text.begins_with(_prefix):
			stop()
			return
		_up=("GET / HTTP/1.1\r\nHost: "+_host+"\r\n"+text.trim_prefix(_prefix)).to_ascii_buffer()
		_sent=true
		_headers.clear()
	if not _pump(_local,_secure,_up) or not _pump(_secure,_local,_down):stop()

# Garde au plus un bloc dans chaque sens, y compris si un envoi est partiel.
func _pump(source:StreamPeer,dest:StreamPeer,buffer:PackedByteArray) -> bool:
	if buffer.is_empty():
		var count:=mini(LIMIT,source.get_available_bytes())
		if count<=0:return true
		var chunk:=source.get_partial_data(count)
		if chunk[0]!=OK:return false
		buffer.append_array(chunk[1])
	if buffer.is_empty():return true
	var result:=dest.put_partial_data(buffer)
	if result[0]!=OK:return false
	if result[1]>0:
		var rest:=buffer.slice(result[1])
		buffer.clear()
		buffer.append_array(rest)
	return true

func stop():
	_limit=0
	if _request!=null:_request.cancel_request()
	if _server.is_listening():_server.stop()
	if _local!=null:_local.disconnect_from_host()
	if _secure!=null:_secure.disconnect_from_stream()
	if _remote!=null:_remote.disconnect_from_host()
	set_process(false)

func _exit_tree():
	stop()
