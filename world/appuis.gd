extends MultiMeshInstance3D
# Une passe commune, y compris sans ombre dynamique. Les taches s'éteignent
# quand une caisse quitte la rue ou quand un joueur prend son envol.
const City=preload("res://world/kasumi.gd")
const SIZES=[Vector2(1.38,1.38),Vector2(.58,.58),Vector2(1.1,1.1),Vector2(3.2,5.6)]
const HEIGHT=[.375,.21,.465,.68]
var used:=0

func _init():
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bed=PlaneMesh.new()
	bed.size=Vector2.ONE
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://world/appuis.gdshader")
	mat.render_priority=-10
	bed.material=mat
	multimesh=MultiMesh.new()
	multimesh.mesh=bed
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.instance_count=City.PROPS.size()+16
	multimesh.visible_instance_count=0

func mark(at:Vector3,size:Vector2,angle:float,strength:float):
	if used>=multimesh.instance_count:return
	var basis=Basis(Vector3.UP,angle).scaled_local(Vector3(size.x,1.,size.y))
	at.y+=.023
	if absf(at.y)<.085:at.y=.065
	multimesh.set_instance_transform(used,Transform3D(basis,at))
	multimesh.set_instance_color(used,Color(1.,1.,1.,strength))
	used+=1

func update(players:Dictionary,actors:Dictionary,props:Array):
	used=0
	for id in players:
		var p=players[id]
		if p.get("grounded",false) and p.get("respawn",0.)<=0. and p.get("inv",0.)<=0.:
			var actor=actors[id]
			mark(actor.position,Vector2(.97,1.12),actor.rotation.y,.44)
	for i in props.size():
		var b=props[i]
		var kind=City.prop_kind(i)
		var altitude:float=b.position.y-HEIGHT[kind]
		if altitude>.27 or altitude<-.1:continue
		mark(Vector3(b.position.x,0.,b.position.z),SIZES[kind],b.rotation.y,.60*(1.-smoothstep(.055,.27,altitude)))
	multimesh.visible_instance_count=used
