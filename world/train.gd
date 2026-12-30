extends Node3D

const G = preload("res://art/geometry.gd")
const GLASS = preload("res://world/train_glass.gdshader")
const TRACK_Y = 6.75
const TRACK_Z = -40.
const TRACK_HALF = 77.
const RUN_HALF = 63.
const WAIT = 2.3
const CROSSING = 9.2
const INTERVAL = 23.
const CAR_SPACING = 8.8
const IVORY = "eed2bd"
const RED = "b84046"
const GOLD = "ef9b61"
const DARK = "373345"

static var rolling_loop: AudioStreamWAV
var consist: Node3D
var rolling: AudioStreamPlayer3D
var clock := 0.
var eastbound := true

func _exit_tree():
	if rolling and rolling.playing:rolling.stop()

func _ready():
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	consist = Node3D.new()
	consist.name = "Rame"
	consist.position = Vector3(0., TRACK_Y, TRACK_Z)
	add_child(consist)
	var rail=load("res://world/mobiles.res").rail
	for index in rail.size():
		var part=MeshInstance3D.new()
		part.mesh=rail[index]
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if index==0:add_child(part)
		else:consist.add_child(part)
	rolling = AudioStreamPlayer3D.new()
	rolling.bus = &"Effets"
	rolling.stream = preload("res://art/reserve.res").voices[20]
	rolling.unit_size = 12.
	rolling.max_distance = 63.
	rolling.volume_db = -20.
	consist.add_child(rolling)
	consist.hide()

func _process(dt: float):
	clock += dt
	while clock >= INTERVAL:
		clock -= INTERVAL
		eastbound = not eastbound
	var phase := (clock - WAIT) / CROSSING
	consist.visible = phase >= 0. and phase < 1.
	if not consist.visible:
		if rolling.playing:rolling.stop()
		return
	consist.position.x = lerpf(-RUN_HALF, RUN_HALF, phase) * (1. if eastbound else -1.)
	consist.rotation.y = 0. if eastbound else PI
	if not rolling.playing:rolling.play()

func make_viaduct():
	var g = G.new()
	var half := TRACK_HALF
	var deck := Vector3(0., TRACK_Y, TRACK_Z)
	g.box(deck + Vector3.DOWN * .25, Vector3(half * 2., .48, 3.48), "a58b98")
	g.box(deck + Vector3.DOWN * .49, Vector3(half * 2., .21, 2.48), "66576e")
	g.box(deck + Vector3.DOWN * .018, Vector3(half * 2., .037, 2.16), "685c6c")
	for side in [-1, 1]:
		g.box(deck + Vector3(0., -.10, 1.694 * side), Vector3(half * 2., .14, .11), "d2acaa")
		g.box(deck + Vector3(0., .045, 1.62 * side), Vector3(half * 2., .10, .17), "887487")
		g.box(deck + Vector3(0., .076, .572 * side), Vector3(half * 2., .069, .061), "827681")
		g.box(deck + Vector3(0., .113, .572 * side), Vector3(half * 2., .014, .072), IVORY)
	for x in range(-75, 76):
		g.box(deck + Vector3(x, .024, 0.), Vector3(.20, .046, 1.69), "65576b")
	for x in range(-72, 73, 16):
		var pillar := deck + Vector3(x, 0., 0.)
		g.taper(pillar + Vector3.DOWN * 16., pillar + Vector3.DOWN * 1.2, .70, .62, "988290", .87, 8)
		g.cushion(pillar + Vector3.DOWN * .81, Vector3(2.28, .65, 2.44), Vector3(.23, .10, .26), "998590")
		for i in [-1, 1]:
			g.box(pillar + Vector3(i * .83, -.46, 0.), Vector3(.24, .24, 1.75), "685369")
	for x in range(-70, 71, 14):
		var base := deck + Vector3(x, 0., -1.42)
		g.box(base + Vector3.UP * .12, Vector3(.28, .25, .26), "927a85")
		g.bar(base, base + Vector3.UP * 3.05, .089, "786377")
		g.bar(base + Vector3.UP * 2.98, base + Vector3(0., 2.83, 2.18), .046, "a98991")
		g.bar(base + Vector3.UP * 2.25, base + Vector3(0., 2.87, 1.15), .043, "79667d")
		g.bar(base + Vector3(0., 2.87, 1.42), base + Vector3(0., 2.48, 1.42), .031, DARK)
		if x < 70:
			var cable := deck + Vector3(x, 2.51, 0.)
			g.bar(cable, cable + Vector3(14., 0., 0.), .018, "8f738a")
			g.bar(cable + Vector3.UP * .31, cable + Vector3(7., .16, 0.), .022, "9c7d8e")
			g.bar(cable + Vector3(7., .16, 0.), cable + Vector3(14., .31, 0.), .022, "9c7d8e")
			for drop in [3.5, 7., 10.5]:
				g.bar(cable + Vector3(drop, .237, 0.), cable + Vector3(drop, 0., 0.), .015, "9c7d8e")
	var bridge: MeshInstance3D = g.finish(self)
	bridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func make_train():
	var shell = G.new()
	var windows = G.new()
	for car in [-1, 0, 1]:
		carriage(shell, windows, Vector3(CAR_SPACING * car, 0., 0.), car)
	for side in [-1, 1]:
		var joint := Vector3(CAR_SPACING * .5 * side, 0., 0.)
		shell.cushion(joint + Vector3.UP * 1.14, Vector3(.50, 1.28, 1.16), Vector3(.094, .087, .13), "544257")
		shell.box(joint + Vector3.UP * .52, Vector3(.65, .16, .40), DARK)
	shell.bar(Vector3(-.78, 1.99, 0.), Vector3(-.32, 2.26, 0.), .068, DARK)
	shell.bar(Vector3(-.32, 2.26, 0.), Vector3(-.72, 2.46, 0.), .056, "936f82")
	shell.bar(Vector3(-.72, 2.46, -.40), Vector3(-.72, 2.46, .40), .056, DARK)
	var train_shell: MeshInstance3D = shell.finish(consist)
	train_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var train_glass: MeshInstance3D = windows.finish(consist, false)
	train_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var treatment := ShaderMaterial.new()
	treatment.shader = GLASS
	train_glass.material_override = treatment

func carriage(shell, glass, center: Vector3, car: int):
	shell.cushion(center + Vector3.UP * 1.12, Vector3(8.42, 1.67, 1.90), Vector3(.33, .22, .21), IVORY)
	shell.cushion(center + Vector3.UP * 1.94, Vector3(7.97, .20, 1.73), Vector3(.38, .085, .16), "997781")
	shell.cushion(center + Vector3.UP * .45, Vector3(8.49, .24, 1.69), Vector3(.30, .081, .11), DARK)
	for side in [-1, 1]:
		shell.box(center + Vector3(0., .90, .953 * side), Vector3(7.90, .23, .034), RED)
		shell.box(center + Vector3(0., .742, .946 * side), Vector3(7.90, .046, .032), GOLD)
		for section in [-1, 1]:
			var door := center + Vector3(1.65 * section, 0., .974 * side)
			shell.box(door + Vector3.UP * 1.133, Vector3(.83, 1.32, .029), "a78380")
			shell.box(door + Vector3(0., 1.13, .020 * side), Vector3(.765, 1.24, .019), "d7b6a4")
			shell.box(door + Vector3(0., .90, .032 * side), Vector3(.773, .19, .017), RED)
			shell.box(door + Vector3(0., 1.12, .047 * side), Vector3(.026, 1.194, .012), "8e7179")
			for pane in [-1, 1]:
				glass_plate(shell, glass, door + Vector3(.20 * pane, 1.42, .036 * side), Vector3(.252, .40, .023), side, "c38e78")
		for x in [-3.05, -2.52, -.65, .0, .65, 2.52, 3.05]:
			glass_plate(shell, glass, center + Vector3(x, 1.419, .948 * side), Vector3(.48, .467, .058), side, "d7a480")
			glass.box(center + Vector3(x, 1.586, .990 * side), Vector3(.398, .038, .016), "ecc29e")
			glass.box(center + Vector3(x + .105, 1.323, .992 * side), Vector3(.045, .184, .017), "9e6d69")
		for bogie in [-1, 1]:
			for axle in [-1, 1]:
				var hub := center + Vector3(2.87 * bogie + .34 * axle, .296, .54 * side)
				shell.taper(hub, hub + Vector3(0., 0., .23 * side), .184, .184, DARK, 1., 9)
				shell.taper(hub + Vector3(0., 0., .231 * side), hub + Vector3(0., 0., .251 * side), .078, .078, "877482", 1., 8)
		var ac := center + Vector3(1.69 * side, 1.995, 0.)
		shell.cushion(ac, Vector3(1.41, .188, .90), Vector3(.12, .047, .094), "b28f93")
	if car == 0:
		return
	var nose := center + Vector3(4.188 * car, 0., 0.)
	shell.cushion(nose + Vector3.UP * 1.36, Vector3(.17, .89, 1.63), Vector3(.06, .12, .17), DARK)
	glass.box(nose + Vector3(.108 * car, 1.419, 0.), Vector3(.024, .457, 1.408), "a17785")
	shell.box(nose + Vector3(.126 * car, 1.428, 0.), Vector3(.022, .47, .061), DARK)
	shell.box(nose + Vector3(.104 * car, 1.734, 0.), Vector3(.025, .134, .58), "2c283e")
	for point in range(-3, 4):
		glass.box(nose + Vector3(.127 * car, 1.742, .065 * point), Vector3(.009, .036 + .024 * (point % 2), .034), GOLD)
	for side in [-1, 1]:
		shell.box(nose + Vector3(.062 * car, .84, .585 * side), Vector3(.096, .172, .29), RED)
		glass.box(nose + Vector3(.119 * car, .854, .59 * side), Vector3(.03, .107, .216), "ffe9b2" if car > 0 else "ee5650")
		glass_plate(shell, glass, center + Vector3(3.66 * car, 1.43, .914 * side), Vector3(.38, .48, .067), side, "b18384")

func glass_plate(shell, glass, point: Vector3, size: Vector3, side: int, color: String):
	shell.box(point, size, DARK)
	glass.box(point + Vector3(0., 0., side * (size.z * .5 + .003)), Vector3(size.x - .064, size.y - .068, .013), color)

static func rail_sound() -> AudioStreamWAV:
	if rolling_loop != null:
		return rolling_loop
	const RATE = 22050
	const FRAMES = RATE * 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 1817
	var data := PackedByteArray()
	data.resize(FRAMES * 2)
	var low := 0.
	var grit := 0.
	for i in FRAMES:
		var t := float(i) / RATE
		var sample := rng.randf_range(-1., 1.)
		low = lerpf(low, sample, .022)
		grit = lerpf(grit, sample, .20)
		var beat := pow(.5 + .5 * sin(TAU * t * 5.), 9.)
		var traction := .076 * sin(TAU * t * 54.) + .037 * sin(TAU * t * 108.) + .021 * sin(TAU * t * 240.)
		var friction := low * 1.14 + grit * (.27 + .34 * beat)
		var seam := smoothstep(0., .026, t) * (1. - smoothstep(2.97, 3., t))
		data.encode_s16(i * 2, roundi(clampf(traction + friction, -.95, .95) * seam * 32000.))
	rolling_loop = AudioStreamWAV.new()
	rolling_loop.format = AudioStreamWAV.FORMAT_16_BITS
	rolling_loop.mix_rate = RATE
	rolling_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rolling_loop.loop_end = FRAMES
	rolling_loop.data = data
	return rolling_loop
