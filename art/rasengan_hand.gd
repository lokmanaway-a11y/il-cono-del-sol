extends Node3D

const G = preload("res://art/geometry.gd")
const LENGTHS = [[.039,.025,.018],[.042,.029,.021],[.040,.027,.019],[.031,.020,.016],[.034,.024,.021]]
static var _palms := {}
static var _sleeves := {}
static var _mat: StandardMaterial3D
static var _view_mat: ShaderMaterial
var forearm: MeshInstance3D
var palm: MeshInstance3D
var hiding_fist := false
var fist_layers := 1
var skin := -1

static func prepare(index: int, side: int, complexion: Color, jacket: Color, trim: Color) -> void:
	var key := index*2+side
	if _palms.has(key):
		return
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = .92
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_view_mat = ShaderMaterial.new()
		_view_mat.shader = preload("res://art/fists.gdshader")
	var sign_x := float(side*2-1)
	var glove := Color("29283b")
	var seam := Color("504c61")
	var form := G.new()
	form.smooth_skin = true
	form.cushion(Vector3(0.,.042,.002),Vector3(.1,.108,.042),Vector3(.023,.026,.015),glove)
	form.cushion(Vector3(0.,.042,-.022),Vector3(.075,.054,.009),Vector3(.013,.014,.004),seam)
	form.cushion(Vector3(0.,.008,.001),Vector3(.078,.050,.042),Vector3(.019,.016,.013),glove)
	for stripe in 2:
		var y := .018+stripe*.014
		form.bar(Vector3(-.037,y,-.022),Vector3(.037,y+.003,-.022),.008,Color("eed4ad"),.005)
	for finger in 5:
		var thumb := finger==4
		var start := Vector3((1.5-finger)*.022*sign_x,.089-absf(1.35-finger)*.004,0.)
		if thumb:
			start = Vector3(.041*sign_x,.037,.006)
		for joint in 3:
			var length: float = LENGTHS[finger][joint]
			var radius := (.0113-.00135*joint)*(.85 if finger==3 else 1.)
			var spread := (.87 if thumb else (1.45-finger)*.14)*sign_x
			var arc := (.14+.27*joint) if not thumb else (.28+.19*joint)
			var axis := Vector3(spread*(1.-joint*.18),1.,arc).normalized()
			var end := start+axis*length
			var tint := glove if joint==0 else complexion
			form.taper(start-axis*.004,end,radius,radius*.84,tint,1.,8)
			if joint==2:
				form.cushion(start.lerp(end,.70)-Vector3.BACK*radius*.58,Vector3(radius*1.05,length*.43,.004),Vector3(.004,.003,.0015),complexion.lightened(.20),Basis(Quaternion(Vector3.UP,axis)))
			start = end
	_palms[key] = form.st.commit()
	var cloth := G.new()
	cloth.smooth_skin = true
	cloth.taper(Vector3(0.,-.247,0.),Vector3(0.,-.044,0.),.069,.048,jacket,.89,12)
	cloth.taper(Vector3(0.,-.071,0.),Vector3(0.,-.044,0.),.051,.049,trim,.91,12)
	cloth.taper(Vector3(0.,-.049,0.),Vector3(0.,.009,0.),.048,.038,glove,.91,12)
	_sleeves[key] = cloth.st.commit()

func build(view: bool, side: int, index: int, complexion: Color, jacket: Color, trim: Color) -> void:
	prepare(index,side,complexion,jacket,trim)
	forearm = MeshInstance3D.new()
	palm = MeshInstance3D.new()
	var mat: Material = _view_mat if view else _mat
	for piece in [forearm,palm]:
		piece.material_override = mat
		if view:
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
	configure(side,index,complexion,jacket,trim)
	# La première personne prolonge la manche vers le bas de l’écran.
	if view:
		forearm.basis = Basis(Vector3.RIGHT,-.39).scaled(Vector3(1.,1.35,1.))
	hide()

func configure(side: int, index: int, complexion: Color, jacket: Color, trim: Color) -> void:
	if index == skin and palm.mesh == _palms.get(index*2+side):
		return
	prepare(index,side,complexion,jacket,trim)
	skin = index
	var key := index*2+side
	palm.mesh = _palms[key]
	forearm.mesh = _sleeves[key]
