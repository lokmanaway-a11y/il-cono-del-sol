extends Node3D
# Échantillons silencieux derrière le calque de chargement. Le rendu doit
# réellement voir les surfaces, y compris les variantes translucides et éclairées.
const FX=preload("res://art/fx.gd")
const Rika=preload("res://art/rika.gd")
const Hand=preload("res://art/tusk_hand.gd")
const CENTER=Vector3(0,1.55,6.)
var spirit:Rika

func build(arena):
	var orb=preload("res://art/actor.gd").prewarm_rasengan(self)
	orb.position=CENTER
	var fx=FX.new()
	add_child(fx)
	var nail=FX.tusk_projectile(self)
	nail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nail.position=CENTER+Vector3(.52,.3,1.3)
	fx.ring(nail.position,.21,Color("69dfff"),Vector3.FORWARD,.8)
	fx.burst(nail.position,Color("69dfff"),11,.57)
	var marks=preload("res://art/traces.gd").new()
	add_child(marks)
	marks._stroke(CENTER-Vector3.UP,CENTER,Color.WHITE,.2,1.)
	marks.draw_marks(arena.camera.position)
	var glow=preload("res://art/punch_charge.gd").new()
	add_child(glow)
	glow.position=CENTER
	glow.build(false)
	glow.show_charge(1.,.2,0.)
	FX.Efx.shockwave(fx,CENTER,Vector3.FORWARD,1.)
	FX.Efx.scatter(fx,CENTER,.5)
	var beams=fx.rods(2)
	for i in 2:FX.segment(beams.multimesh,i,CENTER,CENTER+Vector3(i,.4,0),.09,Color.WHITE)
	fx.ring(CENTER,.4,Color.WHITE,Vector3.BACK,.2,1)
	var tear=FX.Rift.new()
	add_child(tear)
	tear.open(CENTER+Vector3(-1.6,0.,.5),CENTER+Vector3(-1.6,0.,2.))
	tear._process(.072)
	var streak=preload("res://art/file_direct.gd").new()
	add_child(streak)
	streak.position=CENTER
	streak.show()
	var wave=FX.CelestialWave.new()
	add_child(wave)
	wave.position=CENTER
	wave.scale=Vector3.ONE*.6
	var star=FX.Astre.new()
	add_child(star)
	star.setup(CENTER-Vector3.UP*2.,CENTER+Vector3(-2,0,-1),2.4)
	star._process(1.6)
	var gold=preload("res://art/palms.gd").new()
	add_child(gold)
	gold.summon(CENTER+Vector3.FORWARD*6.,CENTER+Vector3.FORWARD*9.,1.)
	var clap=MeshInstance3D.new()
	add_child(clap)
	clap.mesh=QuadMesh.new()
	clap.material_override=ShaderMaterial.new()
	clap.material_override.shader=preload("res://art/clap.gdshader")
	clap.position=CENTER
	FX.Kunai.model(self).position=CENTER
	if not FX.Kunai.seal:FX.Kunai.seal=FX.Kunai._seal()
	var echo=preload("res://art/barrage.gd").new()
	add_child(echo)
	echo.summon(0,1)
	echo.position=CENTER-Vector3.UP
	echo.actor.show()
	echo.gloves[0].show()
	echo.actor.rig.surface.material_overlay=ShaderMaterial.new()
	echo.actor.rig.surface.material_overlay.shader=preload("res://art/rewind.gdshader")
	for view in [false,true]:
		var nails=Hand.make_orbits(self,view)
		nails.place(0,Transform3D(Basis.IDENTITY,CENTER),Vector3.FORWARD,.1,1.)
	spirit=Rika.new()
	add_child(spirit)
	spirit.position=CENTER+Vector3.RIGHT
	spirit._build_visual()
	# En OpenGL, une lumière à énergie nulle peut tout de même activer la
	# variante éclairée. Dessiner d’abord les matériaux sans cette lumière.
	spirit._light.hide()
	spirit._model.pose(.3,0.,1,2.,.55)
	spirit._draw_aura(0.,0.)
	for mat in [arena.fold.material,arena.ink.material]:
		var sample=ColorRect.new()
		sample.size=Vector2(64,36)
		sample.material=mat
		sample.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(sample)

func illuminate():
	spirit._light.show()
	spirit._light.light_energy=2.
	spirit._model.pose(.6,0.,1,2.,1.)
