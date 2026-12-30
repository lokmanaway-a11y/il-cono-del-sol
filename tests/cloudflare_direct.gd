extends SceneTree
# Deux processus natifs, avec le vrai journal et le vrai DNS du tunnel.
func _initialize():run.call_deferred()

func run():
	var start=Time.get_ticks_msec()
	var session=preload("res://net/session.gd").new()
	root.add_child(session)
	var server=OS.get_cmdline_user_args()[0]=="host"
	var file=OS.get_environment("ICS_TEST_INVITATION")
	var problem=[]
	session.problem.connect(func(message):problem.append(message))
	if server:
		session.prepare_cloud()
		if not session.host("Hôte",0,true):
			printerr(problem)
			quit(1)
			return
	var end=Time.get_ticks_msec()+1610000
	var opened=false
	var total=clampi(OS.get_environment("ICS_TEST_REPEAT").to_int(),1,3)
	var round_id=0
	var joined=false
	while Time.get_ticks_msec()<end:
		await process_frame
		if not problem.is_empty():
			printerr(problem)
			break
		if server and session.tunnel.failed:
			printerr(session.tunnel.status)
			break
		if not opened:
			if server and session.tunnel.link:
				var handle=FileAccess.open(file,FileAccess.WRITE)
				handle.store_string(session.tunnel.link)
				handle.close()
				print("DNS et tunnel prêts ",session.tunnel.dns_method, " + WSS, joueurs avant invitation ",session.roster.size(), " / ",Time.get_ticks_msec()-start," ms")
				opened=true
			elif not server and FileAccess.file_exists(file):
				opened=session.join_room(FileAccess.get_file_as_string(file),"Invité",1)
		if session.roster.size()<2:
			joined=false
		elif not joined:
			joined=true
			round_id+=1
			print("INVITATION WSS OK ",round_id," / ",total, " / ",Time.get_ticks_msec()-start," ms")
			if round_id>=total:
				await create_timer(1. if server else .35).timeout
				session.leave()
				quit(0)
				return
			if not server:
				await create_timer(.65).timeout
				session.leave()
				joined=false
				await create_timer(.8).timeout
				opened=false
	session.leave()
	quit(2)
