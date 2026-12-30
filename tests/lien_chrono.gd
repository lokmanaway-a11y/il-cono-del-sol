extends SceneTree
# Chronomètre du chemin de validation WSS, hors propagation Cloudflare.
# Le serveur local n'accepte qu'un certificat de test explicitement approuvé.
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
		quit(2)
		return
	host.hosting=true
	host.mine=1
	host._bind(server)
	host.phase="lobby"
	host.roster[1]={"nick":"Hôte","skin":0,"ready":false}
	var t=host.tunnel
	var errors=0
	for i in 3:
		t._host="localhost"
		t.dns_method="fixture"
		t._registered=Time.get_ticks_msec()
		t._deadline=Time.get_ticks_msec()+9000
		t._probe_end=t._deadline
		t._probe=WebSocketMultiplayerPeer.new()
		var launch=Time.get_ticks_msec()
		if t._probe.create_client("wss://127.0.0.1:17777",TLSOptions.client(cert,"localhost"))!=OK:
			quit(2)
			return
		# Un processus inerte remplace uniquement le binaire cloudflared.
		t._pid=OS.create_process("/bin/sleep",["12"])
		if t._pid<=0:
			quit(2)
			return
		while t.link.is_empty() and t._probe!=null and Time.get_ticks_msec()-launch<7500:
			t._process(0.)
			await process_frame
		var elapsed=Time.get_ticks_msec()-launch
		await create_timer(.15).timeout
		var clean=not t.link.is_empty() and t._probe==null and host._pending.is_empty() and host.roster.size()==1
		if not clean:errors+=1
		print("WSS ",i+1," ",elapsed," ms · prêt et sans invité fantôme ",clean)
		t.stop()
	host.leave()
	quit(int(errors>0))
