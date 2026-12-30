extends RefCounted
# Bibliothèque commune à toutes les tenues. La physique de l’hôte reste seule
# responsable de la position. Une transition ne décale jamais une collision.
const LIB: AnimationLibrary = preload("res://art/parkour.res")
const WALL_RUN := 1
const WALL_CLIMB := 2
const GROUPS = [
	["COURSE",["Idle_Loop","Walk_Loop","Jog_Fwd_Loop","Sprint_Loop"],["Repos","Marche","Course","Sprint"]],
	["SAUT",["Jump_Start","Jump_Loop","Jump_Land","NinjaJump_Start","NinjaJump_Idle_Loop","NinjaJump_Land"],["Impulsion","Suspension","Réception","Saut groupé","Genoux relevés","Réception en course"]],
	["OBSTACLES",["ClimbUp_1m","Crouch_Idle_Loop","Crouch_Fwd_Loop","Slide_Start","Slide_Loop","Slide_Exit","Roll"],["Franchissement","Accroupi","Marche basse","Départ en glissade","Glissade","Redressement","Roulade"]],
	["COMBAT",["Hit_Knockback","LayToIdle","Shield_Dash","Sword_Dash"],["Projection","Relevé","Ruée en garde","Fente armée"]],
	["OBJETS",["Interact","PickUp_Table","Push_Loop","Walk_Carry_Loop"],["Interaction","Ramassage","Poussée","Portage"]],
	["EAU",["Swim_Idle_Loop","Swim_Fwd_Loop"],["Flottaison","Nage"]],
	["MURS",["WallRun_L_Loop","WallRun_R_Loop","WallRun_Jump_L","WallRun_Jump_R","Climb_Up_Loop","ClimbLedge","ClimbUp_2m"],["Course à gauche","Course à droite","Rebond à gauche","Rebond à droite","Escalade verticale","Sortie du mur","Traction haute"]],
	["APPUI",["DoubleJump","NinjaJump_Double","SafetyVault","BackFlip","Climb_Idle_Loop","Climb_Left_Loop","Climb_Right_Loop"],["Double saut","Double saut en course","Passement rapide","Salto arrière","Suspension","Traversée à gauche","Traversée à droite"]]
]
var current := ""
var elapsed := 0.
var last: Array[Transform3D] = []
var stride := 0.
var turn := 0.
var prev: Array[Transform3D] = []
var jump_time := 0.
var land_time := 1.
var running_jump := false
var falling := false
var on_slide := false
var slide_time := 0.
var exit_time := 1.
var dash_time := 1.
var dashing := false
var dash_air := false
var pinned := false
var on_wall_pin := false
var recovery := 1.
var knock_time := 0.
var last_wall_mode := 0
var wall_time := 0.
var wall_side := -1.
var airborne_clip := ""
var ledge_clip := ""
var on_ledge := false
var air_jump := false
var gaze := 0.0
var rebound_window := 0.
var rebound_normal := Vector3.ZERO

func sample(parts, id: String, phase: float, dt: float, fade: float = .09, wall_pin := false):
	var clip := LIB.get_animation(id)
	if current != id or wall_pin != on_wall_pin:
		on_wall_pin = wall_pin
		prev.clear()
		if not current.is_empty() and fade > 0.:
			prev.assign(last)
		current = id
		elapsed = 0.
	elapsed += dt
	var blend := 1. if fade <= 0. or prev.is_empty() else smoothstep(0.,fade,elapsed)
	var t := clampf(phase,0.,1.) * clip.length
	# Le squelette source court à environ 74 cm du mur, la collision du jeu à 34 cm.
	# Déplacer le corps entier avant le fondu conserve la flexion des jambes.
	var shift:=Vector3.ZERO
	if id.begins_with("WallRun_"):
		var side := -1. if id in ["WallRun_L_Loop","WallRun_Jump_L"] else 1.
		shift.x=-side*.402*(1.-smoothstep(.0,.48,phase) if id.begins_with("WallRun_Jump") else 1.)
	elif id=="Climb_Up_Loop":shift.z=.126
	elif id=="SafetyVault":
		# La capsule effectue déjà l’élévation du passement.
		shift.y=-maxf(0.,clip.position_track_interpolate(12,t).y-1.11)
	last.resize(12)
	for i in 12:
		var b := Basis(clip.rotation_track_interpolate(i,t))
		var pos: Vector3 = clip.position_track_interpolate(12+i,t) if i<6 else parts[i].position
		var pose := Transform3D(b,pos+shift if i<6 else pos)
		if wall_pin and i < 6:
			# Les six segments principaux sont dans le repère du corps.
			# Coudes et genoux héritent déjà de la rotation de leur parent.
			var up_wall := Basis(Vector3.RIGHT, -PI * .5)
			pose = Transform3D(up_wall, Vector3(0., .71, .33)) * pose
			# Les épaules s'ouvrent au choc. Les genoux se replient puis retombent.
			var shock := 1. - smoothstep(.5, 1., phase)
			if i in [2,3]:
				var side := -1. if i == 2 else 1.
				pose.basis = Basis.from_euler(Vector3(.19,0.,side*(.91+.35*shock))) * pose.basis
			elif i in [4,5]:
				pose.basis = Basis.from_euler(Vector3((.34 if i==4 else .16)+.36*shock,0.,-.19 if i==4 else .20)) * pose.basis
		last[i] = prev[i].interpolate_with(pose,blend) if blend < 1. else pose
		parts[i].transform = last[i]

func move(parts, s, dt: float, speed: float):
	var mantle: float = s.get("mantle",0.)
	var pin: bool = s.get("pin",0.) > 0.
	var slide: bool = s.get("sliding",false)
	var dash: bool = s.get("dashing",false)
	var wall: int = s.get("wall_mode",0)
	var normal: Vector3 = s.get("wall_normal",Vector3.ZERO)
	var yaw: float = s.get("yaw",0.)
	var airborne: bool = not s.get("grounded",true) and mantle <= 0. and not pin and not slide
	var local: Vector3 = s.vel.rotated(Vector3.UP,-yaw)
	var backwards := local.z > absf(local.x)*.7
	var angle := 0.
	if wall == WALL_CLIMB:
		var into := -normal.rotated(Vector3.UP,-yaw)
		angle = atan2(-into.x,-into.z)
	elif wall == WALL_RUN:
		var tangent: Vector3 = s.vel.slide(Vector3.UP).slide(normal).normalized()
		var heading := tangent.rotated(Vector3.UP,-yaw)
		angle = atan2(-heading.x,-heading.z)
		if tangent.length_squared()>.1:wall_side=-signf(normal.dot(tangent.cross(Vector3.UP)))
	elif speed > .6 and not pin:
		angle = atan2(-local.x,-local.z)
		if backwards and not dash:
			angle = wrapf(angle+PI,-PI,PI)
		angle = clampf(angle,-1.23,1.23)
	turn = wrapf(lerp_angle(turn,angle,1.-exp(-dt*(17. if wall else 12.))),-PI,PI)
	# Compenser seulement un angle borné du cou, même après un tour complet.
	gaze = lerpf(gaze, clampf(-turn*.65,-.79,.79),1.-exp(-dt*11.))
	if mantle>0. and not on_ledge:
		if s.get("vault",false):ledge_clip="SafetyVault"
		elif last_wall_mode==WALL_CLIMB:ledge_clip="ClimbLedge"
		elif s.get("high_ledge",false):ledge_clip="ClimbUp_2m"
		else:ledge_clip="ClimbUp_1m"
	on_ledge=mantle>0.
	if wall != last_wall_mode:
		wall_time = 0.
	last_wall_mode = wall
	wall_time += dt
	rebound_window = maxf(0.,rebound_window-dt)
	if wall == WALL_RUN:
		rebound_window = .24
		rebound_normal = normal
	var rebound: bool = wall == 0 and rebound_window > 0. and s.vel.y > 4. and s.vel.dot(rebound_normal) > 3.5
	if rebound:
		rebound_window = 0.
	if dash and not dashing:
		dash_time = 0.
		dash_air = airborne and absf(s.vel.y) > 1.
	dashing = dash
	var wall_pin: bool = pin and s.get("pin_normal", Vector3.ZERO) != Vector3.ZERO
	if pin and (not pinned or wall_pin != on_wall_pin):knock_time = 0.
	if not pin and pinned:recovery = 1. if on_wall_pin else 0.
	pinned = pin
	if slide and not on_slide:slide_time = 0.
	if not slide and on_slide:exit_time = 0.
	on_slide = slide
	var second_jump:bool=s.get("air_jump",false) and !air_jump
	air_jump=s.get("air_jump",false)
	if second_jump or rebound or (airborne and not falling):
		airborne_clip=""
		if rebound:airborne_clip="WallRun_Jump_L" if wall_side<0. else "WallRun_Jump_R"
		elif second_jump:airborne_clip="NinjaJump_Double" if speed>7.3 else "DoubleJump"
		jump_time = 0. if s.vel.y > 1. else .34
		running_jump = second_jump or rebound or (speed > 7.3 and s.vel.y > 1.)
	if falling and not airborne and not pin and mantle <= 0. and jump_time > .09:
		land_time = 0.
	falling = airborne
	dash_time += dt
	jump_time += dt
	slide_time += dt
	exit_time += dt
	land_time += dt
	knock_time += dt
	recovery += dt
	if pin:
		dash_time = 1.
		if wall_pin:
			turn = 0.
			sample(parts,"Hit_Knockback",lerpf(.47,1.,minf(knock_time/.26,1.)),dt,.064,true)
		else:
			sample(parts,"Hit_Knockback",lerpf(.47,1.,minf(knock_time/.18,1.)),dt,.072)
	elif mantle > 0.:
		sample(parts,ledge_clip,mantle,dt,.081)
	elif wall == WALL_RUN:
		var id:="WallRun_L_Loop" if wall_side<0. else "WallRun_R_Loop"
		# La foulée parcourt 4,2 m par cycle dans le clip d’origine.
		sample(parts,id,fposmod(wall_time*clampf(speed,4.,11.)/4.2,1.),dt,.092)
	elif wall == WALL_CLIMB:
		sample(parts,"Climb_Up_Loop",fposmod(wall_time/.48,1.),dt,.084)
	elif dash_time < .47 and s.stun <= 0.:
		sample(parts,"Shield_Dash" if dash_air else "Roll",dash_time/.47,dt,.105)
	elif slide:
		if slide_time < .22:sample(parts,"Slide_Start",slide_time/.22,dt,.045)
		else:sample(parts,"Slide_Loop",fposmod((slide_time-.22)/2.,1.),dt,.04)
	elif airborne:
		if not airborne_clip.is_empty() and jump_time<.44:
			sample(parts,airborne_clip,jump_time/.44,dt,.073)
		elif jump_time < .31:
			# Le personnage a déjà quitté le sol au premier pas du saut.
			sample(parts,"NinjaJump_Start" if running_jump else "Jump_Start",.09+.91*jump_time/.31,dt,.11)
		else:
			var hang := "NinjaJump_Idle_Loop" if running_jump else "Jump_Loop"
			sample(parts,hang,fposmod((jump_time-.31)/LIB.get_animation(hang).length,1.),dt,.065)
	elif recovery < .26:
		sample(parts,"LayToIdle",recovery/.26,dt,.09)
	elif exit_time < .19:
		sample(parts,"Slide_Exit",exit_time/.19,dt,.045)
	elif land_time < (.18 if speed > 3. else .29):
		sample(parts,"NinjaJump_Land" if running_jump else "Jump_Land",land_time/(.23 if speed>3. else .32),dt,.09)
	else:
		var id := "Idle_Loop"
		if s.crouch:id = "Crouch_Fwd_Loop" if speed > .38 else "Crouch_Idle_Loop"
		elif speed > 7.4:id = "Sprint_Loop"
		elif speed > 3.6:id = "Jog_Fwd_Loop"
		elif speed > .38:id = "Walk_Loop"
		var clip := LIB.get_animation(id)
		var rate := 1. if speed <= .38 else clampf(speed/(4.8 if id=="Jog_Fwd_Loop" else (7.4 if id=="Sprint_Loop" else 2.25)),.7,1.72)
		stride = fposmod(stride+dt*rate/clip.length*(-1. if backwards else 1.),1.)
		sample(parts,id,stride,dt,.107)
