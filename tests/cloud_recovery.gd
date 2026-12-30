extends SceneTree
# Faire échouer la première connexion TCP puis ouvrir le même port local.
# La branche de reprise Internet est exercée sans dépendre de la publication DNS.
const Session=preload("res://net/session.gd")
const Tunnel=preload("res://net/tunnel.gd")
const URL="ws://127.0.0.1:17891"
var failures=0
var session=Session.new()

func check(ok,label):
	if not ok:
		printerr("ÉCHEC ",label)
		failures+=1

func _initialize():
	run.call_deferred()

func start_guest():
	session.cloud_room=true
	session._join_deadline=Time.get_ticks_msec()+20000
	session._join_address=URL
	session._hello=["hello",Session.Wire.VERSION,"Test",0]
	session._open_guest()

func run():
	root.add_child(session)
	var server=WebSocketMultiplayerPeer.new()
	var errors=[]
	session.problem.connect(func(e):errors.append(e))
	check("limite" in Tunnel._error_message("failed with status 429"),"limite de création")
	check("DNS" in Tunnel._error_message("no such host"),"adresse inconnue")
	check("7844" in Tunnel._error_message("dial tcp :7844"),"sortie filtrée")
	start_guest()
	var deadline=session._join_deadline
	var end=Time.get_ticks_msec()+3000
	while !session._retry_at and Time.get_ticks_msec()<end:await process_frame
	check(session._retry_at>0 and session._attempt==1 and errors.is_empty(),"incident avant admission")
	check(server.create_server(17891,"127.0.0.1")==OK,"ouverture de la destination")
	end=Time.get_ticks_msec()+3000
	while !session._hello_sent and Time.get_ticks_msec()<end:
		server.poll()
		await process_frame
	check(session._hello_sent and session._attempt==2 and session._retry_at==0,"seconde connexion")
	check(session._join_deadline==deadline,"délai initial conservé")
	session._receive_host_control(["reject","Salon plein"])
	await process_frame
	await process_frame
	check(errors==["Salon plein"] and not session._join_deadline,"refus définitif conservé")
	server.close()
	start_guest()
	end=Time.get_ticks_msec()+3000
	while !session._retry_at and Time.get_ticks_msec()<end:await process_frame
	check(session._retry_at>0,"nouvelle reprise")
	session.leave()
	await create_timer(.65).timeout
	check(session._peer==null and not session._attempt and not session._retry_at,"annulation")
	start_guest()
	session._join_deadline=Time.get_ticks_msec()
	await process_frame
	await process_frame
	check(errors.size()==2 and "20 s" in errors.back() and session._peer==null,"fin du délai")
	print("Reprise avant admission, refus, annulation et délai global · ",failures," échec(s)")
	quit(int(failures!=0))
