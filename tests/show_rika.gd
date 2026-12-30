extends SceneTree

const Spells := preload("res://sim/spells.gd")
const START := Vector3(0,.035,6.1)

var _game
var _cam := Camera3D.new()
var _folder := OS.get_environment("ICS_CAPTURES")
var _graphics := DisplayServer.get_name()!="headless"
var _events: Array[String] = []
var _errors := 0
var _contacts := 0
var _trails:=0
var _minimum:=INF

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if _graphics:
		RenderingServer.render_loop_enabled = false
		if not _folder.is_empty():
			DirAccess.make_dir_recursive_absolute(_folder)
	_game=load("res://main.tscn").instantiate()
	root.add_child(_game)
	await process_frame
	_game.ui.music.stop()
	_game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":int(OS.get_environment("ICS_SKIN")),"pact":0,"shake":.4},true)
	_game.kit=[0,3,2,5,Spells.RIKA]
	_game.begin(true)
	root.scaling_3d_scale=1.
	root.msaa_3d=Viewport.MSAA_2X if _graphics else Viewport.MSAA_DISABLED
	_game.ui.hide()
	var caster=_game.sim.players[1]
	var target=_game.sim.players[-2]
	caster.reset_to(START)
	caster.ult=100.
	target.reset_to(START+Vector3(-1.65,0,-1.7))
	target.spawn_guard=0.
	_game.sim.players[-1].position=Vector3(0,.1,18.)
	_game.sim.fx.connect(_receive)
	for frame in 12:await process_frame
	_game.arena.add_child(_cam)
	_cam.make_current()
	_shot(START+Vector3(.10,1.49,-1.03),START+Vector3(-.054,1.415,-.09),47.)
	var key := InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_F
	key.keycode=KEY_F
	_game._input(key)
	for frame in 460:
		if frame==26:
			_game.cfg.third=false
			_game.arena.camera.make_current()
		if frame==33:
			_game.cfg.third=true
			_cam.make_current()
			_shot(START+Vector3(3.9,2.14,-3.2),START+Vector3(.12,1.52,.88),54.)
		await process_frame
		match frame:
			23:
				_check(_game.arena.rika_gestures.has(1),"geste de bague troisième personne")
				if _game.arena.rika_gestures.has(1):
					var ring: MeshInstance3D = _game.arena.rika_gestures[1].ring
					var actor = _game.arena.actors[1]
					_check(ring.position.y<actor.limbs[1].position.y-.15,"la bague reste sous le menton")
				_snap("01-bague-troisieme-personne")
			30:
				var hand=_game.arena.rika_hands
				_check(is_instance_valid(hand) and hand.visible,"geste de bague première personne")
				if is_instance_valid(hand) and hand.visible:
					var pinch: Vector3 = hand._right.transform*hand._right.pinch()
					_check(pinch.distance_to(hand._ring.position)<.035,"la pince droite rejoint la bague")
				_snap("02-bague-premiere-personne")
			51:_snap("03-materialisation")
			64:
				_shot(START+Vector3(4.,2.05,-1.55),START+Vector3(-.46,1.48,-.55),50.)
			94:
				var companion=_game.arena.rikas.get(1)
				var focus := START+Vector3.UP*1.43
				if is_instance_valid(companion):focus=focus.lerp(companion.position,.51)
				_shot(focus+Vector3(5.3,1.21,-4.7),focus,50.)
				_snap("05-orbite")
			404:
				_shot(START+Vector3(4.5,2.05,-1.65),START+Vector3(-.24,1.47,.05),54.)
			409:_snap("06-dissipation")
		var rika=_game.arena.rikas.get(1)
		if is_instance_valid(rika) and rika.age>0.:
			_minimum=minf(_minimum,(rika.position-caster.position).slide(Vector3.UP).length())
			_trails=maxi(_trails,rika.trail_segments)
		_track_contact()
	_check(_events.count("cast")==1 and _events.count("shot")==1 and _events.count("miss")==1,"cycle de vie complet")
	_check(_events.count("impact")==Spells.RIKA_STRIKES and _contacts==_events.count("impact"),"un contact visuel par impact serveur")
	_check(_game.arena.rikas.is_empty() and _game.arena.rika_gestures.is_empty(),"nettoyage du compagnon et de la bague")
	_check(_minimum>2.05,"orbite hors du corps du maître")
	_check(_trails>=4,"les quatre griffes laissent une traînée")
	print("Rayon minimal ",_minimum," m, ",_trails," segments de traînée")
	print("Rika — %d impacts, %d contacts visuels, %d échecs" % [_events.count("impact"),_contacts,_errors])
	for player in _game.arena.fx.get_children():
		if player is AudioStreamPlayer3D:player.stop()
	# Le scénario accéléré laisse au mixeur audio le temps de relâcher les flux.
	for frame in 12:
		OS.delay_msec(14)
		await process_frame
	_game.leave()
	await process_frame
	quit(int(_errors>0))

func _receive(event) -> void:
	if event.spell==Spells.RIKA and event.id==1:
		_events.append(event.kind)
		if event.kind=="cast":_check(_game.sim.players[1].ult<.01,"F consomme la jauge pleine")

func _track_contact() -> void:
	var companion=_game.arena.rikas.get(1)
	if not is_instance_valid(companion) or companion.contact_count<=_contacts:
		return
	_contacts=companion.contact_count
	_check(is_instance_valid(companion._model),"maillage du compagnon chargé")
	if not is_instance_valid(companion._model):return
	var rig: Skeleton3D = companion._model.skeleton
	var hand := rig.find_bone("hand_L" if companion._side<0 else "hand_R")
	var point := rig.to_global(rig.get_bone_global_pose(hand).origin)
	_check(point.distance_to(companion.contact_point)<.16,"la paume atteint le point de contact")
	if _contacts==1:_snap("04-contact")

func _shot(eye:Vector3, center:Vector3, fov:float) -> void:
	_cam.fov=fov
	_cam.position=eye
	_cam.look_at(center)

func _snap(name:String) -> void:
	if not _graphics or _folder.is_empty():return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	_check(image!=null and image.save_png(_folder.path_join(name+".png"))==OK,"capture "+name)

func _check(condition:bool, label:String) -> void:
	if not condition:
		_errors+=1
		push_error(label)
