extends Node3D
# Tous les effets sont calés sur le décompte de l’hôte. Même un invité
# recevant le premier état en retard termine son entrée à temps.
const SEAL=preload("res://art/seuil.gdshader")
const Actor=preload("res://art/actor.gd")
var ink=ShaderMaterial.new()
var color:Color
var last=0.
var seal=MeshInstance3D.new()

func open(p:Vector3,actor):
	position=p
	color=Actor.accent(actor.skin,maxi(actor.dye,0)).lerp(Color("ffd476"),.3)
	add_child(seal)
	seal.mesh=PlaneMesh.new()
	seal.mesh.size=Vector2(3.66,3.66)
	seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seal.position.y=.026
	ink.shader=SEAL
	ink.set_shader_parameter("ink",color)
	seal.material_override=ink

func appear(world,actor,point:Vector3,age:float,mine:bool,dt:float):
	var t=clampf(age,0.,3.)
	var size=smoothstep(.04,.67,t)*(1.-smoothstep(2.16,2.88,t))
	ink.set_shader_parameter("age",t)
	seal.scale=Vector3.ONE*maxf(.001,size*(1.+.037*sin(7.*t)))
	if last<.64 and t>=.64 and mine:world.fx.cue(point,"apparition",-6.,.74)
	if t>last and size>.1 and t<2.66:
		var ray=Vector3.RIGHT.rotated(Vector3.UP,t*31.)
		world.traces.spray(point+ray*size*.94,Vector3.UP,-ray*.42,2,.61,color)
	if last<1.6 and t>=1.6:
		world.fx.ring(point+Vector3.UP*.13,1.58,color,Vector3.UP,.27)
		world.traces.spray(point,Vector3.UP,Vector3.UP*.72,19,1.,color)
		if mine:world.fx.cue(point,"space_trash_1",-10.,1.16)
	last=t
	var lift=smoothstep(.72,1.64,t)
	actor.position=point-Vector3.UP*(1.-lift)*1.57
	actor.visible=t>.72
	if t<1.65:actor.preview("Crouch_Idle_Loop",lift)
	elif t<2.19:
		actor.motion.sample(actor.pieces,"Jump_Land",.32+.68*smoothstep(1.65,2.19,t),dt,.13)
		actor.rig.follow(actor.pieces)
	else:
		actor.motion.sample(actor.pieces,"Idle_Loop",fposmod((t-2.19)*.36,1.),dt,.15)
		actor.rig.follow(actor.pieces)
