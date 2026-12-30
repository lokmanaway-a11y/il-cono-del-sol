extends MeshInstance3D
# Réutilisé à chaque direct. La réfraction est limitée au volume de l'avant-bras,
# avec test de profondeur et extinction avant le repli du poing.
static var sheet:QuadMesh
var ink=ShaderMaterial.new()

func _init():
	if not sheet:sheet=QuadMesh.new()
	mesh=sheet
	ink.shader=preload("res://art/file_direct.gdshader")
	ink.render_priority=3
	material_override=ink
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func follow(actor,camera:Camera3D,hand:Node3D=null):
	var t:float=1.-actor.punch_time/actor.PUNCH_DURATION
	var k:=smoothstep(.025,.19,t)*(1.-smoothstep(.30,.545,t))
	visible=k>.001 and (hand.visible if hand else actor.visible)
	if not visible:return
	var i:int=actor.punch_fist
	var source:Vector3=actor.limbs[2+i].global_position
	var tip:Vector3=actor.elbows[i].to_global(Vector3(0.,-.284,-.029))
	if hand:
		source=camera.to_global(Vector3((i*2-1)*.38,-.274,-.47))
		tip=hand.to_global(Vector3(0,.028,-.047))
	var axis=source.direction_to(tip)
	var to_eye=((source+tip)*.5).direction_to(camera.global_position)
	var up=to_eye.cross(axis).normalized()
	if up.is_zero_approx() or tip.distance_squared_to(source)<.0025:
		hide()
		return
	var boost:float=actor.punch_strength
	var end=tip+axis*.075
	var start=source-axis*(.03 if hand else .22+.18*boost)
	var half=(end+start)*.5+to_eye*(.067 if hand else .105)
	var width=(.164 if hand else .312)*(1.+boost*.22)
	global_transform=Transform3D(Basis(end-start,up*width,axis.cross(up)),half)
	ink.set_shader_parameter("surge",k)
	ink.set_shader_parameter("power",boost)
	ink.set_shader_parameter("accent",Color(actor.ACCENTS[actor.skin]))
