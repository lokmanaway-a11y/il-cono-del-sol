extends ColorRect

# Le flash ne bloque ni la caméra ni le simulateur. Seul le monde est traité,
# l’interface reste lisible et le son 3D continue même hors champ.
const S=preload("res://sim/spells.gd")
const SOUNDS={
	12:preload("res://art/audio/choc_rupture.ogg"),
	13:preload("res://art/audio/choc_sphere.ogg"),
	14:preload("res://art/audio/choc_boucle.ogg"),
	15:preload("res://art/audio/paume_gong.ogg"),
	18:preload("res://art/audio/choc_rika.ogg"),
	20:preload("res://art/audio/choc_astre.ogg")
}
# Dernière contraction, expulsion, troisième rappel. Les autres frappes
# arrivent directement par événement de combat ou contact des mains.
const DELAYS={12:.72,13:1.22,14:3.36}
const DURATION:=.108
var arena
var elapsed:=5.
var rika_contacts:Dictionary={}
signal struck(spell:int, point:Vector3)

func setup(owner_arena):
	arena=owner_arena
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	material=ShaderMaterial.new()
	material.shader=preload("res://art/impact_ultime.gdshader")
	reset()

func reset():
	elapsed=5.
	rika_contacts.clear()
	hide()

func receive(e):
	if e.spell in DELAYS and e.kind=="cast":
		# L'ancien FX et ses rappels disparaissent ensemble à la nouvelle manche.
		arena.fx.create_tween().tween_interval(DELAYS[e.spell]).finished.connect(strike.bind(e.spell,e.b,e.id))
	elif e.spell==S.ASTRE and e.kind=="impact":
		strike(e.spell,e.b,e.id)
	elif e.spell==S.RIKA:
		if e.kind=="cast":rika_contacts[e.id]=0
		if e.kind=="miss":rika_contacts.erase(e.id)
		if e.kind=="impact" and rika_contacts.get(e.id,0)<3:
			# Un seul accent sur la première rafale qui touche.
			rika_contacts[e.id]=rika_contacts.get(e.id,0)+1
			if rika_contacts[e.id]==3:strike(e.spell,e.b,e.id)

func strike(spell:int,point:Vector3,caster:int=0):
	arena.fx.emit_at(point,SOUNDS[spell],-1.6 if spell==S.PALM else -3.2,1.,0.,16.,3)
	struck.emit(spell,point)
	var camera:Camera3D=arena.camera
	if not arena.game.cfg.get("ink",true) or elapsed<.55 or not camera.is_current():return
	var distance:=camera.global_position.distance_to(point)
	var mine:bool=caster==arena.game.mine
	if distance>31. or (not mine and distance>16.) or camera.is_position_behind(point):return
	var uv:=camera.unproject_position(point)/get_viewport_rect().size
	if not Rect2(-.04,-.04,1.08,1.08).has_point(uv):return
	elapsed=0.
	material.set_shader_parameter("strength",.96 if mine or distance<9. else .66)
	material.set_shader_parameter("focus",uv)
	material.set_shader_parameter("spell",spell)
	material.set_shader_parameter("age",0.)
	show()

func _process(dt):
	elapsed+=dt
	if not visible:return
	if elapsed>=DURATION:
		hide()
		return
	material.set_shader_parameter("age",elapsed/DURATION)
