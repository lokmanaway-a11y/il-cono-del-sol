extends SceneTree
# Un processus par essai, pas fixe pour reproduire exactement la trajectoire.
# Mesures murales en µs, indépendantes du dt simulé. Aucun screenshot dans la mesure.
var graphics=DisplayServer.get_name()!="headless"
func _initialize():run.call_deferred()
func frame():
	if graphics:await RenderingServer.frame_post_draw
	else:await process_frame
func run():
	seed(924)
	var t=Time.get_ticks_usec()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.cfg.merge({"voice":0,"shadow":true,"third":true,"skin":0,"shake":.68,"pact":0},true)
	game.kit=[0,1,2,5,15]
	game.ui.title_click(0)
	for i in 12:await frame()
	var menu=Time.get_ticks_usec()
	game.ui.validate()
	var built=Time.get_ticks_usec()
	while !game.playing or game.state.is_empty():await frame()
	await frame()
	var last=Time.get_ticks_usec()
	var loaded=last
	var us=[]
	var calls=[]
	var triangles=[]
	var events=[]
	game.sim.fx.connect(func(e):
		if e.kind in ["cast","shot","miss","deny"]:events.append([us.size(),e.kind,e.spell]))
	for i in 110:
		match i:
			6:game.cast=1
			14:game.cast=2
			23:game.cast=5
			31:game.jump=true
			45:game.cast=15
			84:game.cast=0
		game.aim.x=.14*sin(i*.16)
		await frame()
		var now=Time.get_ticks_usec()
		us.append(now-last)
		last=now
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		triangles.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	print("MESURE ",JSON.stringify({"gpu":RenderingServer.get_video_adapter_name() if graphics else "headless","res":str(root.size),"menu_us":menu-t,"sync_us":built-menu,"load_us":loaded-menu,"us":us,"draws":calls,"primitives":triangles,"events":events}))
	game.leave()
	game.queue_free()
	for j in 5:await process_frame
	await process_frame
	quit()
