extends Node3D
# Les collisions sont déjà tranchées. Les fronts parcourent le segment autoritaire,
# même si l'avatar est reçu avant ou après l'événement réseau.
const GLASS = preload("res://art/rift.gdshader")
const ECHO = .047
const CLOSE = .12
var origin: Vector3
var arrival: Vector3
var travel: float
var age := 0.
var sheets: Array[MeshInstance3D] = []

func open(start: Vector3, finish: Vector3) -> void:
	origin = start
	arrival = finish
	travel = clampf(.13 + start.distance_to(finish)*.016, .15, .36)
	var pane := QuadMesh.new()
	pane.size = Vector2(2.66, 3.34)
	for i in 3:
		var sheet := MeshInstance3D.new()
		sheet.mesh = pane
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.extra_cull_margin = 1.3
		var material := ShaderMaterial.new()
		material.shader = GLASS
		material.set_shader_parameter("ghost", 0. if i==0 else 1.)
		material.render_priority = 3-i
		sheet.material_override = material
		add_child(sheet)
		sheets.append(sheet)
	_advance()

func _process(dt: float) -> void:
	age += dt
	_advance()
	if age >= travel + CLOSE:
		queue_free()

func _advance() -> void:
	var envelope := smoothstep(0., .028, age) * (1. - smoothstep(travel,travel+CLOSE,age))
	for i in sheets.size():
		var sheet := sheets[i]
		var t := clampf((age-ECHO*i)/travel,0.,1.)
		# La vitesse augmente à mesure que l'espace se referme.
		sheet.position = origin.lerp(arrival, t*(.56+.44*t))
		sheet.visible = t>0. and (i==0 or t<1.)
		var weight := 1. if i==0 else (.39/i)*(1.-smoothstep(.78,1.,t))
		sheet.material_override.set_shader_parameter("phase",t)
		sheet.material_override.set_shader_parameter("energy",envelope*weight)
