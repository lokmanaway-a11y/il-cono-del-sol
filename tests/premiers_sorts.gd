extends SceneTree
# Étudie la livraison du premier événement graphique, sans la recharge ni
# les variations de l’IA. Une ligne par sort et par passage, temps en µs.
var game
const NAMES=preload("res://art/powers.gd").NAMES
var gl=DisplayServer.get_name()!="headless"

func _initialize():run.call_deferred()

func frame():
	if gl:await RenderingServer.frame_post_draw
	else:await process_frame

func run():
	seed(1988)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.merge({"voice":0,"third":true,"shadow":false,"skin":0,"shake":.68},true)
	game.ui.music.stop()
	game.ui.title_click(0)
	for i in 16:await frame()
	game.begin(true)
	game.sim.bots_active=false
	for i in 12:await frame()
	var pos:Vector3=game.sim.players[1].eye()
	var to:=pos+Vector3.FORWARD*7.
	for pass_id in 2:
		for id in NAMES.size():
			var e={"kind":"cast","id":1,"target":-2,"spell":id,"a":pos,"b":to,"value":.47,"msg":""}
			match id:
				0:e.msg="Attraction"
				5,6,8,16,21:
					e.kind="shot"
					e.value=38.
					e.msg="1|" if id==21 else ""
				22:
					e.b=pos
					e.target=1
					e.value=5.
				20:
					e.a=to
					e.b=to+Vector3.UP*8.
					e.value=2.4
				18:
					e.kind="shot"
					e.value=6.
			var before:=Time.get_ticks_usec()
			game.arena.effect(e)
			var cost:=Time.get_ticks_usec()-before
			await frame()
			var render:=Time.get_ticks_usec()-before
			await frame()
			print("FX\t",pass_id,"\t",id,"\t",cost,"\t",render,"\t",Time.get_ticks_usec()-before-render,"\t",NAMES[id])
		await game.create_tween().tween_interval(.3).finished
	game.leave()
	game.set_process(false)
	game.ui.sound.stop()
	for i in 10:
		await process_frame
		OS.delay_msec(15)
	quit()
