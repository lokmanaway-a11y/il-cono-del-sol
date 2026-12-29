extends SceneTree

const Voice = preload("res://voice/voice.gd")

func _initialize():
	call_deferred("go")

func ready_service(service):
	var deadline = Time.get_ticks_msec() + 10000
	while service._worker_port == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	return service._worker_port > 0

func go():
	var service = Voice.new()
	root.add_child(service)
	service.configure([0,1,2,3,12], "Default", .65, true, false, false, .5, true)
	if service._worker_pid <= 0:
		quit(2)
		return
	# Interruption avant le tout premier message ready.
	OS.execute("/bin/kill", ["-TERM", str(service._worker_pid)])
	if not await ready_service(service) or not service._worker_restarted:
		quit(3)
		return
	OS.execute("/bin/kill", ["-TERM", str(service._worker_pid)])
	var limit=Time.get_ticks_msec()+6000
	while service._worker_problem.is_empty() and Time.get_ticks_msec()<limit:
		await process_frame
	if service._worker_problem.is_empty():
		quit(4)
		return
	service.retry_worker()
	if not await ready_service(service):
		quit(5)
		return
	print("Reprise automatique puis relance manuelle OK")
	quit()
