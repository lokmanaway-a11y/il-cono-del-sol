extends SceneTree

const Actor = preload("res://art/actor.gd")
const STATE = {"vel":Vector3.ZERO,"grounded":true,"crouch":false,"pitch":0.,"stun":0.,
	"charge":0.,"anchor":0.,"reflect":0.,"shield":0.,"silence":0.,"rasengan":5.,"hp":100.}
const STEP = 1./120.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ÉCHEC ",label)

func fixture(index: int, camera: Camera3D) -> Array:
	var actor := Actor.new()
	root.add_child(actor)
	actor.build(index)
	return [actor,Actor.hand(camera,-1,index),Actor.hand(camera,1,index)]

func tick(fighters: Array, state: Dictionary, frames: int, fps: bool = true) -> void:
	var actor = fighters[0]
	for frame in frames:
		actor.pose(state,STEP)
		for i in 2:
			var hand: MeshInstance3D = fighters[i+1]
			hand.position = Vector3((i*2-1)*.375,-.316,-.511)
			hand.rotation = Vector3(.24,(i*2-1)*.24,-(i*2-1)*.28)
			actor.rasengan_hands(hand,i,fps)

func verify(skin: int, side: int, camera: Camera3D) -> void:
	var fighters := fixture(skin,camera)
	var actor = fighters[0]
	var hand: MeshInstance3D = fighters[side+1]
	var state := STATE.duplicate()
	var prepared: int = actor.get_child_count()
	var view_nodes := hand.get_child_count()
	var original_layers := hand.layers
	var tps: Node3D = actor.rasengan_pose._orb
	actor.next_fist = side
	tick(fighters,state,24)
	var hold: Vector3 = actor.rasengan_contact()
	var subject: Vector3 = actor.rasengan_contact(hand)
	check(hold.is_finite() and subject.is_finite() and hand.layers==0,"Sphère et paume visible dans les deux vues")
	check(actor.get_child_count()==prepared and hand.get_child_count()==view_nodes,"Aucune création de nœud à l’activation")
	var spiral: Vector3 = tps.swirls[0].rotation
	var second: Vector3 = tps.swirls[1].rotation
	tick(fighters,state,10)
	check(spiral.distance_to(tps.swirls[0].rotation)>.25 and second.distance_to(tps.swirls[1].rotation)>.25,
		"Plusieurs filaments tournent indépendamment")
	check(actor.rasengan_contact().distance_to(hold)>.001,"Oscillation du centre au repos")
	actor.release_punch(side,1.,true)
	state.rasengan = 0.
	tick(fighters,state,9)
	var impact: Vector3 = actor.rasengan_contact()
	var view_impact: Vector3 = actor.rasengan_contact(hand)
	check(impact.is_finite() and impact.z < hold.z-.25,"La paume pousse la sphère jusqu’au contact")
	check(view_impact.is_finite() and view_impact.z<subject.z-.11,"Extension visible en vue subjective")
	tick(fighters,state,10)
	check(actor.rasengan_contact()==Vector3.INF and actor.rasengan_contact(hand)==Vector3.INF,"La sphère se dissipe après le direct")
	tick(fighters,state,16)
	check(hand.layers==original_layers and not actor.rasengan_active(),"Retour au gant ordinaire")
	if not actor.rig:
		check(actor.elbows[side].layers==original_layers,"La manche du mannequin est rétablie")
	state.rasengan = 5.
	tick(fighters,state,26)
	state.pin = 1.
	tick(fighters,state,1)
	check(not actor.rasengan_active() and hand.layers==original_layers,"Une immobilisation rétablit la pose")
	for model in fighters:
		model.free()

func preview(camera: Camera3D) -> void:
	var path := OS.get_environment("ICS_CAPTURES")
	if path.is_empty():
		return
	root.size = Vector2i(1050,660)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("263140")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cbdbea")
	environment.ambient_light_energy = .83
	root.world_3d.environment = environment
	var lamp := DirectionalLight3D.new()
	root.add_child(lamp)
	lamp.rotation_degrees = Vector3(-38.,-46.,0.)
	lamp.light_energy = 1.33
	var fighters := fixture(0,camera)
	var state := STATE.duplicate()
	var actor = fighters[0]
	camera.fov = 55.
	camera.position = Vector3(2.4,1.86,-2.46)
	camera.look_at(Vector3(0.,1.14,-.27))
	for i in 2:
		fighters[i+1].hide()
	tick(fighters,state,50,false)
	await capture(path,"rasengan-paume.jpg")
	actor.release_punch(1,1.,true)
	state.rasengan = 0.
	tick(fighters,state,9,false)
	await capture(path,"rasengan-contact.jpg")
	tick(fighters,state,20,false)
	actor.hide()
	state.rasengan = 5.
	camera.position = Vector3(0.,1.62,0.)
	camera.rotation = Vector3.ZERO
	camera.fov = 78.
	for i in 2:
		fighters[i+1].show()
	tick(fighters,state,32)
	await capture(path,"rasengan-vue-subjective.jpg")

func capture(path: String, filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(path.path_join(filename),.95)==OK,"Capture "+filename)

func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	for skin in Actor.SKIN.size():
		for side in 2:
			verify(skin,side,camera)
	if DisplayServer.get_name()!="headless":
		await preview(camera)
	print("Rasengan, paume, sphère et impact : ",failures," échec(s)")
	quit(failures)
