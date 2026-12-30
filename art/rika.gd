extends Node3D

const Model := preload("res://art/rika_model.gd")
const LIFE := 6.0
const FADE := .56
const HIT_AT := .075
const RECOVER := .18
const RADIUS := 2.34
const FLOOR_RADIUS := 2.08
const CONTACT_HEIGHT := .45
const PEARL := Color("f6f1ff")
const LAVENDER := Color("ad91ff")
const VIOLET := Color("6340c3")

var age := 0.
var fade_age := -1.
var ended := false
var contact_point := Vector3.ZERO
var contact_count := 0
var focus_id := 0
var _facing := Vector3.ZERO
var _model: Node3D
var _aura := ImmediateMesh.new()
var _aura_mesh: MeshInstance3D
var _light := OmniLight3D.new()
var _orbit_angle := 0.
var _orbit_direction := 1.
var _life := LIFE
var _strike_age := RECOVER
var _start_angle := 0.
var _lunge := 0.
var _turn := 1.
var _combo := 0
var _strike_direction := Vector3.FORWARD
var _reach := 2.
var _side := 1
var _victim := 0
var _hit_confirmed := false
var _hit_done := false
const TRAIL_LIFE := .115
const TIP := Vector3(0,-.132,-.103)
var _claws := [[],[]]
var _digits := [[],[]]
var trail_segments := 0

static func prewarm(parent: Node3D) -> void:
	if Model._mesh_cache != null:
		return
	var model := Model.new()
	model.hide()
	parent.add_child(model)
	model.queue_free()

func appear(world, origin: Vector3, caster: Vector3, caster_id: int, duration: float) -> void:
	position = origin
	_orbit_angle = atan2(origin.x-caster.x, origin.z-caster.z)
	_orbit_direction = 1. if abs(caster_id)%2 else -1.
	_life = clampf(duration, .1, LIFE)
	_build_visual()
	world.fx.cue(origin,"rika_eveil",-6.,1.)
	world.fx.burst(origin+Vector3.UP*.43,LAVENDER,22,1.9,true)

func _build_visual() -> void:
	_model = Model.new()
	add_child(_model)
	for i in 2:
		for digit in ["index","middle","ring","little"]:
			_digits[i].append(_model.skeleton.find_bone(digit+"2"+("_L" if i==0 else "_R")))
	_model.pose(0.,0.,1,_reach,0.)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_mesh = MeshInstance3D.new()
	_aura_mesh.mesh = _aura
	_aura_mesh.material_override = material
	_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura_mesh)
	_light.light_color = LAVENDER
	_light.omni_range = 4.65
	_light.light_energy = 0.
	add_child(_light)

func contact(e, world) -> void:
	_strike_age = 0.
	_start_angle = _orbit_angle
	_combo = (int(e.value) - 1) % 3
	_lunge = 0.
	contact_point = e.b
	_victim = e.target
	_side = 1 if int(e.value)%2 else -1
	_hit_confirmed = false
	_hit_done = false
	world.fx.cue(position,"rika_griffe",-9.+_combo,1.08-.08*_combo)

# Le centre de l'invocation reste sur un cercle centré sur son maître.
# Une corde entre deux côtés opposés traverserait le corps du joueur.
static func flank(angle: float, delta: Vector3) -> float:
	var range_xz := Vector2(delta.x,delta.z).length()
	if range_xz < .01:
		return angle
	var bearing := atan2(delta.x,delta.z)
	var separation := clampf(1.43-range_xz*.18,.58,1.28)
	var arc := wrapf(angle-bearing,-PI,PI)
	return bearing+clampf(arc,-separation,separation) if absf(arc)>.35 else bearing+(.45 if arc>=0. else -.45)

func _safe_side(center: Vector3, desired: float) -> float:
	# Près d'un obstacle, glisser le long du mur plutôt que rabattre
	# le monstre sur son maître. Aucune collision ajoutée au mouvement.
	var query := PhysicsRayQueryParameters3D.create(center,center,1)
	var space := get_world_3d().direct_space_state
	for k in 13:
		var theta := desired+float((k+1)/2)*PI/6.*(1. if k%2 else -1.)*_turn
		query.to = center+Vector3(sin(theta),0.,cos(theta))*(RADIUS+.38)
		if space.intersect_ray(query).is_empty():
			if k>0:_turn=signf(wrapf(theta-desired,-PI,PI))
			return theta
	return desired

func _travel(fighter: Dictionary,dt:float,focus:Dictionary) -> float:
	var caster: Vector3=fighter.pos
	var level := caster+Vector3.UP*(1.60+sin(age*3.1)*.14)
	var strike := 0.
	var contact := false
	var yaw := float(fighter.yaw)+sin(age*2.7)*.23
	var heading := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	if _strike_age < RECOVER:
		_strike_age += dt
		contact = _strike_age >= HIT_AT and not _hit_done
		var frame := HIT_AT if contact else _strike_age
		var attack := smoothstep(.0,HIT_AT,frame)
		strike=attack*(1.-smoothstep(.096,RECOVER,frame))
		# Arrivée par le flanc qui évite de passer au-dessus de l'invocateur.
		var destination := flank(_start_angle,contact_point-caster)
		_orbit_angle=lerp_angle(_start_angle,destination,attack)
		_lunge = strike * (.16 if _combo<2 else .26)
	else:
		_orbit_angle+=dt*.98*_orbit_direction
		if not focus.is_empty():
			# Amorcer le virage pendant le réarmement, toujours sur le cercle.
			var side := flank(_orbit_angle,focus.pos-caster)
			_orbit_angle=rotate_toward(_orbit_angle,side,dt*6.5)
		_lunge=move_toward(_lunge,0.,dt*3.)
	var chosen := _safe_side(level,_orbit_angle)
	# Le secteur d'attaque a priorité lorsque l'ennemi est adossé au mur.
	if strike>.62 and absf(wrapf(chosen-_orbit_angle,-PI,PI))>1.1:
		chosen=_orbit_angle
	var radial := Vector3(sin(chosen),0.,cos(chosen))
	var radius := maxf(FLOOR_RADIUS,RADIUS-_lunge)
	position=level+radial*radius
	if not focus.is_empty():
		var aim := (Vector3(focus.pos)-position).slide(Vector3.UP)
		if aim.length_squared()>.01:heading=aim.normalized()
	if _facing.is_zero_approx():_facing=heading
	_facing=_facing.rotated(Vector3.UP,clampf(_facing.signed_angle_to(heading,Vector3.UP),-15.*dt,15.*dt))
	heading=_facing
	if strike>0.:
		var delta := contact_point-position
		_strike_direction=delta.normalized()
		if not _strike_direction.is_zero_approx():
			_reach = clampf(sqrt(maxf(.01,delta.length_squared()-CONTACT_HEIGHT*CONTACT_HEIGHT)),.1,4.94)
			var pitch := atan2(delta.y,delta.slide(Vector3.UP).length())-atan2(CONTACT_HEIGHT,_reach)
			var horizontal := delta.slide(Vector3.UP).normalized()
			if horizontal.is_zero_approx():horizontal=heading
			var target_basis := Basis.looking_at(horizontal)*Basis(Vector3.RIGHT,pitch)
			basis=Basis.looking_at(heading).slerp(target_basis,strike)
	else:
		basis=Basis.looking_at(heading)
	if contact:
		_hit_done=true
	return strike

func confirm(e) -> void:
	if _strike_age < RECOVER and e.target == _victim and e.value > 0.:
		_hit_confirmed = true

func disappear(world) -> void:
	if fade_age >= 0.:
		return
	fade_age = 0.
	world.fx.cue(position,"phaser_down_3",-8.,.78)
	world.fx.cue(position,"low_down",-11.,1.24)

func advance(world, fighter: Dictionary, dt: float, focus: Dictionary = {}) -> void:
	age += dt
	if fighter.is_empty() or fighter.get("respawn",0.) > 0. or age >= _life+.14:
		disappear(world)
	if fade_age >= 0.:
		fade_age += dt
		if fade_age >= FADE:
			ended = true
			return
	var previous_hit:=_hit_done
	var strike := 0.
	if not fighter.is_empty() and fighter.get("respawn",0.)<=0.:
		strike=_travel(fighter,dt,focus)
	if not previous_hit and _hit_done:
		_make_contact(world)
	var arrival := smoothstep(.04,.44,age)
	var departure := smoothstep(.01,.50,fade_age)
	if _model:
		_model.position.y = .65*departure-.42*(1.-arrival)
		_model.scale = Vector3(1.-departure*.22,1.+departure*.10,1.-departure*.22)
		_model.pose(age,strike,_side,_reach,arrival*(1.-departure))
	var pulse := (1.-smoothstep(.10,.52,age)) + sin(PI*departure)*.76
	_light.light_energy = pulse*2.8+strike*.76
	_update_trails(strike)
	_draw_aura(departure,strike)

func _make_contact(world) -> void:
	contact_count += 1
	if _combo==2:
		world.fx.cue(contact_point,"rika_impact",-4.,.98)
	else:
		world.fx.cue(contact_point,["direct_1","direct_2"][_combo],-12.,1.14-.13*_combo)
	# Laisser trois entailles courbes dans le plan de la frappe, en miroir
	# d'une griffe à l'autre, sans tracer de rayon depuis le maître.
	var axis := _strike_direction.cross(Vector3.UP).normalized()
	if axis.is_zero_approx():axis=Vector3.RIGHT
	var down := axis.cross(_strike_direction).normalized()
	var slash := (axis*_side*.81-down*.62).normalized()
	var transverse := slash.cross(_strike_direction).normalized()
	var length := .48+.10*_combo
	var geo=preload("res://art/geometry.gd").new()
	for j in range(-1,2):
		var last:=Vector3.ZERO
		for i in 10:
			var u:=float(i)/9.
			var point := slash*((2.*u-1.)*length)+transverse*(.135*j+.18*sin(PI*u))
			if i>0:
				var width:float=.045*sin(PI*(u-.055))
				geo.bar(last,point,width,LAVENDER if j!=0 else PEARL)
			last=point
	var cut=geo.finish(world.fx,false)
	cut.position=contact_point-_strike_direction*.17
	var tween=cut.create_tween()
	tween.tween_property(cut,"position",cut.position+slash*.27,.11)
	tween.parallel().tween_property(cut,"scale",Vector3.ONE*.15,.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(cut.queue_free)
	world.fx.burst(contact_point,LAVENDER,20 if _combo==2 else 8,.97)
	world.traces.impact(contact_point,_strike_direction,LAVENDER,true)
	world.city.wind.disturb(contact_point,1.05)
	if _hit_confirmed and world.actors.has(_victim):
		world.actors[_victim].recoil=.82
	if _victim==world.game.mine:
		world.kick=maxf(world.kick,.58)

func _draw_aura(departure: float, strike: float) -> void:
	_aura.clear_surfaces()
	var transition := (1.-smoothstep(.24,.62,age)) + sin(PI*departure)
	var intensity := .17+transition*.80+strike*.38
	_aura.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (38 if transition > .02 else 9):
		var phase := fposmod(age*(.44+float(i%3)*.10)+float(i)*.618,1.)
		var angle := age*(1.9+departure*1.6)+float(i)*2.399
		var radius := .89+.94*pow(phase,1.7)+departure*.55
		var center := Vector3(sin(angle)*radius,lerpf(-1.1,1.83,phase),cos(angle)*radius)
		var tip := center+Vector3(cos(angle)*.14,.11+phase*.14+departure*.32,-sin(angle)*.14)*(.4+transition)
		var thick := Vector3.RIGHT.rotated(Vector3.UP,angle)*(.012+.026*transition)
		_strip(center,tip,thick,Color(PEARL,sin(phase*PI)*intensity*(1.-departure)))
	_draw_trails()
	_aura.surface_end()

# Les échantillons sont en coordonnées monde et ne suivent plus la main.
# Deux historiques indépendants laissent mourir le sillage de l'autre bras.
func _update_trails(strike:float) -> void:
	for i in 2:
		var records:Array=_claws[i]
		while not records.is_empty() and (age-records.front()[0]>TRAIL_LIFE or records.size()>=18):
			records.pop_front()
		if strike<=.015 or fade_age>=0. or _side!=i*2-1:
			continue
		var tips:=PackedVector3Array()
		for bone:int in _digits[i]:
			tips.append(_model.global_transform*(_model._pose[bone]*TIP))
		if not records.is_empty() and tips[0].distance_squared_to(records.back()[1][0])>16.:
			records.clear()
		records.append([age,tips])

func _draw_trails() -> void:
	trail_segments=0
	var inverse:=global_transform.affine_inverse()
	for records:Array in _claws:
		for j in range(1,records.size()):
			var previous:PackedVector3Array=records[j-1][1]
			var sample:PackedVector3Array=records[j][1]
			var power:=1.-smoothstep(0.,TRAIL_LIFE,age-float(records[j][0]))
			var edge:Vector3=inverse.basis*(sample[0]-sample[3]).normalized()
			for i in 4:
				var a:=inverse*previous[i]
				var b:=inverse*sample[i]
				if a.distance_squared_to(b)<.00001:continue
				var width:=edge*(.031*power)
				_strip(a,b,width*1.6,Color(VIOLET,power*.40))
				_strip(a,b,width,Color(LAVENDER,power*.76))
				_strip(a,b,width*.34,Color(PEARL,power))
				trail_segments+=1

func _strip(a: Vector3, b: Vector3, width: Vector3, color: Color) -> void:
	for point in [a-width,a+width,b,b,a+width,b+width*.11]:
		_aura.surface_set_color(color)
		_aura.surface_add_vertex(point)
