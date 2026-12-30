extends SceneTree
# Nom certifié et serveur locaux. La voie de secours doit relayer le protocole
# Godot dans les deux sens sans dépendre d'un tunnel ou d'un DNS sur Internet.
const Route=preload("res://net/cloud_route.gd")
class LocalRoute extends Route:
	var trust:X509Certificate
	func _tls_options() -> TLSOptions:
		return TLSOptions.client(trust)
var failures=0
func check(ok,label):
	if not ok:
		printerr("ÉCHEC ",label)
		failures+=1

func _initialize():
	run.call_deferred()

func run():
	var crypto=Crypto.new()
	var key=crypto.generate_rsa(2048)
	var cert=crypto.generate_self_signed_certificate(key,"CN=localhost,O=Test,C=FR")
	var r=LocalRoute.new()
	root.add_child(r)
	r.trust=cert
	check(r.open("localhost")=="" and r.open("api.trycloudflare.com")=="" and r.open("autre.example")=="","destination limitée")
	var host=WebSocketMultiplayerPeer.new()
	if host.create_server(17892,"127.0.0.1",TLSOptions.server(key,cert))!=OK:
		quit(3)
		return
	r._host="localhost"
	var url=r._listen()
	check(r._connect_remote("127.0.0.1",17892),"socket distante")
	var client=WebSocketMultiplayerPeer.new()
	check(client.create_client(url)==OK,"client")
	var end=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<end and client.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTING:
		await process_frame
		host.poll()
		client.poll()
	check(client.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED and not r._server.is_listening(),"poignée de main WSS")
	if not failures:
		var message=crypto.generate_random_bytes(21000)
		host.set_target_peer(client.get_unique_id())
		client.set_target_peer(1)
		client.put_packet(message)
		host.put_packet(message)
		end=Time.get_ticks_msec()+3000
		while Time.get_ticks_msec()<end and (not host.get_available_packet_count() or not client.get_available_packet_count()):
			await process_frame
			host.poll()
			client.poll()
		check(host.get_available_packet_count()==1 and host.get_packet()==message,"invité vers hôte")
		check(client.get_available_packet_count()==1 and client.get_packet()==message,"hôte vers invité")
	client.close()
	r.stop()
	host.close()
	r.queue_free()
	await process_frame
	print("WSS de secours et deux paquets de 21 000 octets · ",failures," échec(s)")
	quit(int(failures!=0))
