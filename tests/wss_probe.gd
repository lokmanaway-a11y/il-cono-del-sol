extends SceneTree
# Contrôle de transport local uniquement. Aucune invitation Internet créée.
const Session=preload("res://net/session.gd")
func _initialize():run.call_deferred()

func run():
	var crypto=Crypto.new()
	var key=crypto.generate_rsa(2048)
	var cert=crypto.generate_self_signed_certificate(key,"CN=localhost,O=Test,C=FR")
	var host=Session.new()
	root.add_child(host)
	var server=host._socket()
	if server.create_server(17777,"127.0.0.1",TLSOptions.server(key,cert))!=OK:
		printerr("Impossible d’ouvrir le serveur WSS local")
		quit(2)
		return
	host.hosting=true
	host.mine=1
	host._bind(server)
	host.phase="lobby"
	host.roster[1]={"nick":"Hôte","skin":0,"ready":false}
	var tunnel=host.tunnel
	tunnel._host="localhost"
	tunnel._probe=WebSocketMultiplayerPeer.new()
	var err=tunnel._probe.create_client("wss://127.0.0.1:17777",TLSOptions.client(cert,"localhost"))
	if err!=OK:
		printerr("Erreur de connexion locale ",err)
		quit(2)
		return
	tunnel._probe_end=Time.get_ticks_msec()+8500
	var admitted=false
	for i in 16:
		await create_timer(.5).timeout
		if tunnel._probe==null:break
		tunnel._check_wss(Time.get_ticks_msec())
		if tunnel.link:
			admitted=true
			break
	await create_timer(.5).timeout
	var clean=host._pending.is_empty() and host.roster.size()==1 and tunnel._probe==null
	print("WSS local avec certificat dédié / connexion confirmée ",admitted," / aucun invité fantôme ",clean)
	host.leave()
	quit(0 if clean and admitted else 1)
