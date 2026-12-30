extends MeshInstance3D
# Une seule surface pour tous les joueurs. Les appuis et les traînées restent
# dans le monde, sans lignes dans le viseur ni interpolation lors d'un saut spatial.
const IVORY := Color("fff3cf")
const DUST := Color("f5bd8a")
const AIR := Color("adf9ff")
const MAX_SHARDS := 160
const MAX_STROKES := 224

class Shard:
	var pos: Vector3
	var velocity: Vector3
	var width: float
	var life: float
	var age := 0.
	var color: Color

class Stroke:
	var head: Vector3
	var tail: Vector3
	var width: float
	var life: float
	var age := 0.
	var color: Color

var chips: Array[Shard] = []
var strokes: Array[Stroke] = []
var pulse := 0.
var tilt := 0.
var _random := RandomNumberGenerator.new()
var _batch := ImmediateMesh.new()

func _init() -> void:
	mesh = _batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo = true
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override = ink
	_random.seed = 31287

func advance(dt: float) -> void:
	pulse *= exp(-dt * 9.5)
	tilt *= exp(-dt * 10.)
	for i in range(strokes.size()-1, -1, -1):
		var s := strokes[i]
		s.age += dt
		if s.age >= s.life:
			strokes.remove_at(i)
	for i in range(chips.size()-1, -1, -1):
		var c := chips[i]
		c.age += dt
		if c.age >= c.life:
			chips.remove_at(i)
			continue
		c.pos += c.velocity * dt
		c.velocity.y -= 9.8 * dt

func spray(origin: Vector3, normal: Vector3, drift: Vector3, n: int, strength: float, color: Color) -> void:
	if normal.length_squared()<.8:return
	var axis := normal.cross(Vector3.BACK)
	if axis.length_squared() < .01:
		axis = normal.cross(Vector3.RIGHT)
	axis = axis.normalized()
	for i in mini(n, MAX_SHARDS - chips.size()):
		var c := Shard.new()
		var outward := axis.rotated(normal, _random.randf_range(-PI, PI))
		c.pos = origin + outward * .07 + normal * .045
		c.velocity = drift + strength * (normal * _random.randf_range(1.1, 3.2) + outward * _random.randf_range(1.3, 5.2))
		c.width = strength * _random.randf_range(.017, .045)
		c.life = _random.randf_range(.14, .32)
		c.color = IVORY if i%3==0 else color
		chips.append(c)

func _stroke(tail: Vector3, head: Vector3, color: Color, width: float, life: float) -> void:
	var d := tail.distance_squared_to(head)
	if strokes.size() >= MAX_STROKES or d < .00004 or d > 2.25:return
	var s := Stroke.new()
	s.tail = tail
	s.head = head
	s.color = color
	s.width = width
	s.life = life
	strokes.append(s)

# Les points sont ceux du squelette interpolé, et non une extrapolation de la vitesse.
func sample(actor, p: Dictionary, f: Dictionary, step: bool, local: bool, dt: float) -> void:
	var pos: Vector3 = actor.position
	var prev: Vector3 = f.get("last_pos", pos)
	f.last_pos = pos
	if p.get("rewind",0.) > 0. or p.get("inv",0.) > 0. or pos.distance_squared_to(prev) > 3. or dt > .12:
		f.erase("feet")
		f.erase("wall_grace")
		return
	var ground: bool = p.get("grounded",false)
	var slide: bool = p.get("sliding",false)
	var wall: int = p.get("wall_mode",0)
	var dash: bool = p.get("dashing",false)
	var air: bool = p.get("air_jump",false)
	var flat: Vector3 = p.vel.slide(Vector3.UP)
	var speed := flat.length()
	var direction := flat.normalized()
	var color := Color(actor.ACCENTS[actor.skin]).lerp(IVORY,.23)
	var feet := PackedVector3Array()
	for i in 2:
		feet.append(actor.shoes[i].global_transform * Vector3(0,-.055,.046))
	var jumping: bool = not ground and p.vel.y > 3.5
	if ground and not f.floor and f.vy < -3.:
		var force := clampf(-f.vy * .093,.5,1.3)
		spray(pos,Vector3.UP,-flat*.12,roundi(force*13.),force,DUST)
		if local:pulse = -2.85 * force
	elif jumping and f.floor and not wall:
		spray(prev,Vector3.UP,-flat*.21,8,.78,DUST)
		if local:pulse = 2.3
	if air and not f.get("air",false):
		spray(pos,Vector3.DOWN,-flat*.14,11,1.2,AIR)
		if local:pulse = 4.
	if wall:
		var normal: Vector3 = p.get("wall_normal",Vector3.ZERO)
		if normal.length_squared()>.8:
			normal = normal.normalized()
			f.wall_grace = .13
			f.normal = normal
			f.contact = pos - normal*.29 + Vector3.UP*(.33 if wall==1 else .54)
			if step or not f.wall:
				spray(f.contact,normal,-p.vel*.25,6,.86,IVORY)
	elif f.get("wall_grace",0.)>0.:
		# La touche peut être relâchée entre le contact et le rebond.
		f.wall_grace -= dt
		if jumping and p.vel.dot(f.normal)>3.:
			spray(f.contact,f.normal,-flat.slide(f.normal)*.28,17,1.34,color)
			f.wall_grace = 0.
			if local:pulse = 4.7
	if dash and not f.dash:
		spray(pos+Vector3.UP*.76,-direction,Vector3.UP*.6,14,1.3,color)
		if local:
			pulse = 6.
			tilt = -.043 * direction.dot(actor.basis.x)
	if slide and ground:
		if not f.slide and local:
			pulse = 3.1
			tilt = -.028
		f.scrape = f.get("scrape",0.) - dt
		if f.scrape<=0.:
			spray(pos-direction*.21,Vector3.UP,-flat*.15,6,1.05,DUST)
			f.scrape = .047
	elif step and ground and speed>7.:
		var heel := feet[f.step%2]
		heel.y = pos.y
		spray(heel,Vector3.UP,-flat*.22,4,.63,DUST)
	var boosted: bool = dash or wall or slide or (air and jumping)
	var sprint := speed>7.2 and ground
	if (sprint or boosted) and f.has("feet"):
		for i in 2:
			_stroke(f.feet[i],feet[i],AIR if air and jumping else color,
				.046 if boosted else .028,.15 if boosted else .089)
			if dash or slide:
				var base: Vector3 = actor.basis.x * (.32 if i==0 else -.32)
				base.y = (.51 if slide else 1.18) - i*.15
				_stroke(prev+base,pos+base,IVORY,.018,.13)
	f.feet = feet

func _vertex(point:Vector3, tint:Color) -> void:
	_batch.surface_set_color(tint)
	_batch.surface_add_vertex(point)

func draw_marks(eye:Vector3) -> void:
	_batch.clear_surfaces()
	if strokes.is_empty() and chips.is_empty():return
	_batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in strokes:
		var fade := 1. - s.age/s.life
		var side := (s.head-s.tail).cross(eye-s.head).normalized() * s.width
		var edge := side * fade
		var tail_width := side * maxf(0.,fade-.13)
		var hue := Color(s.color,fade*.88)
		var light := Color(IVORY,fade*.73)
		_vertex(s.head+edge,light)
		_vertex(s.tail+tail_width,light)
		_vertex(s.head-edge,hue)
		_vertex(s.tail+tail_width,light)
		_vertex(s.tail-tail_width,hue)
		_vertex(s.head-edge,hue)
	for c in chips:
		var fade := 1. - c.age/c.life
		var side := c.velocity.cross(eye-c.pos).normalized()*c.width*sqrt(fade)
		var hue := Color(c.color,fade*.95)
		_vertex(c.pos+side,hue)
		_vertex(c.pos-side,hue)
		_vertex(c.pos-c.velocity*.053*fade,Color(c.color,fade*.21))
	_batch.surface_end()

# Un seul lot de triangles pour les appels, les traînées de gants et les éclats.
# Les couleurs suivent les sceaux du HUD. Aucune ligne entre caméra et cible.
func technique(id:int, start:Vector3, end:Vector3, color:Color, mine:bool):
	var dir=start.direction_to(end)
	if dir.length_squared()<.8:dir=Vector3.UP
	var ult=id>=12 and id<=15
	var mote=start-Vector3.UP*.28
	if mine:pulse=maxf(pulse,4.2 if ult else (3.4 if id in [0,2,16] else 1.65))
	match id:
		0,3,4,16:
			spray(mote,dir,-dir*2.,12,.83,color)
			spray(end,-dir,dir*2.,13,.94,color)
		1,5,6,8:
			spray(mote,dir,dir*2.,9,.64,color)
		7,9,10:
			for side in [-1,1]:
				spray(mote+Vector3.RIGHT*.24*side,Vector3.UP,Vector3.RIGHT*side,9,.72,color)
		2,17:
			spray(mote,dir,dir*3.,16,1.22,color)
		11,12,13,14,15:
			for i in 12:
				var radial=Vector3.FORWARD.rotated(Vector3.UP,i*TAU/12.)
				var pull=radial.cross(Vector3.UP)*2.-radial*6.
				spray(end+radial*(2.45 if ult else 1.6),-radial,pull,3,.8,color)

func impact(point:Vector3,dir:Vector3,col:Color,heavy:bool):
	if dir.length_squared()<.8:dir=Vector3.UP
	var axis=dir.cross(Vector3.UP if absf(dir.y)<.96 else Vector3.RIGHT).normalized()
	spray(point,-dir,Vector3.UP*1.1,14 if heavy else 6,1.24 if heavy else .74,col)
	for i in (12 if heavy else 6):
		var r=axis.rotated(dir,i*2.39996)
		var length=(1.03 if heavy else .67)*_random.randf_range(.55,1.)
		_stroke(point+r*.08,point+r*length-dir*.14,col,.034 if heavy else .019,.13)

func fist(actor,book:Dictionary):
	if actor.punch_time<=0.:
		book.erase("glove")
		book.erase("fist_reach")
		return
	var edge=actor.elbows[actor.punch_fist].to_global(Vector3(0.,-.28,-.028))
	var reach:float=actor.punch_extension()
	if book.has("glove") and reach>.10 and reach>book.get("fist_reach",0.):
		# Trois accents qui filent avec le poignet, uniquement à l’aller.
		var speed:Vector3=edge-book.glove
		var strength:float=actor.punch_strength
		var trail:Vector3=speed.limit_length(.42)*(.77+strength*.5)
		_stroke(book.glove-trail,edge,Color("ff763f"),.041+.043*strength,.082)
		for side in [-1,1]:
			var offset:Vector3=Vector3.UP*side*.084
			_stroke(book.glove-trail*(1.45 if side>0 else .7)+offset,edge+offset*.72,Color("fff0c8"),.012+.009*strength,.068)
	book.glove=edge
	book.fist_reach=reach
