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
	["EAU",["Swim_Idle_Loop","Swim_Fwd_Loop"],["Flottaison","Nage"]]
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
var recovery := 1.
var knock_time := 0.
var last_wall_mode := 0
var wall_time := 0.
var wall_lean := 0.
const IK=preload("res://art/pose_ik.gd")
var rebound_window := 0.
var rebound_normal := Vector3.ZERO

func sample(parts, id: String, phase: float, dt: float, fade: float = .09):
	var clip := LIB.get_animation(id)
	if current != id:
		prev.clear()
		if not current.is_empty() and fade > 0.:
			prev.assign(last)
		current = id
		elapsed = 0.
	elapsed += dt
	var blend := 1. if fade <= 0. or prev.is_empty() else smoothstep(0.,fade,elapsed)
	var t := clampf(phase,0.,1.) * clip.length
	last.resize(12)
	for i in 12:
		var b := Basis(clip.rotation_track_interpolate(i,t))
		var pos: Vector3 = clip.position_track_interpolate(12+i,t) if i<6 else parts[i].position
		var pose := Transform3D(b,pos)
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
	var lean := 0.
	if wall == WALL_CLIMB:
		var into := -normal.rotated(Vector3.UP,-yaw)
		angle = atan2(-into.x,-into.z)
	elif wall == WALL_RUN:
		var tangent: Vector3 = s.vel.slide(Vector3.UP).slide(normal).normalized()
		var heading := tangent.rotated(Vector3.UP,-yaw)
		angle = atan2(-heading.x,-heading.z)
		lean = normal.dot(tangent.cross(Vector3.UP)) * -.49
	elif speed > .6 and not pin:
		angle = atan2(-local.x,-local.z)
		if backwards and not dash:
			angle = wrapf(angle+PI,-PI,PI)
		angle = clampf(angle,-1.23,1.23)
	turn = lerp_angle(turn,angle,1.-exp(-dt*(24. if wall else 13.)))
	wall_lean = lerpf(wall_lean,lean,1.-exp(-dt*16.))
	if wall != last_wall_mode:
		wall_time = 0.
	last_wall_mode = wall
	wall_time += dt
	rebound_window = maxf(0.,rebound_window-dt)
	if wall != 0:
		rebound_window = .24
		rebound_normal = normal
	var rebound: bool = wall == 0 and rebound_window > 0. and s.vel.y > 4. and s.vel.dot(rebound_normal) > 3.5
	if rebound:
		rebound_window = 0.
	if dash and not dashing:
		dash_time = 0.
		dash_air = airborne and absf(s.vel.y) > 1.
	dashing = dash
	if pin and not pinned:knock_time = 0.
	if not pin and pinned:recovery = 0.
	pinned = pin
	if slide and not on_slide:slide_time = 0.
	if not slide and on_slide:exit_time = 0.
	on_slide = slide
	if rebound or (airborne and not falling):
		jump_time = 0. if s.vel.y > 1. else .34
		running_jump = rebound or (speed > 7.3 and s.vel.y > 1.)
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
		sample(parts,"Hit_Knockback",lerpf(.47,1.,minf(knock_time/.18,1.)),dt,.072)
	elif mantle > 0.:
		sample(parts,"ClimbUp_1m",mantle,dt,.053)
	elif wall == WALL_RUN:
		var clip := LIB.get_animation("Sprint_Loop")
		var rate := clampf(speed/7.4,.85,1.35)
		stride = fposmod(stride+dt*rate/clip.length,1.)
		sample(parts,"Sprint_Loop",stride,dt,.075)
	elif wall == WALL_CLIMB:
		# Rejouer la traction du clip sans la phase de redressement sur le rebord.
		var pull := .5-.5*cos(wall_time*TAU/.64)
		sample(parts,"ClimbUp_1m",lerpf(.10,.52,pull),dt,.075)
	elif dash_time < .47 and s.stun <= 0.:
		sample(parts,"Shield_Dash" if dash_air else "Roll",dash_time/.47,dt,.053)
	elif slide:
		if slide_time < .22:sample(parts,"Slide_Start",slide_time/.22,dt,.045)
		else:sample(parts,"Slide_Loop",fposmod((slide_time-.22)/2.,1.),dt,.04)
	elif airborne:
		if jump_time < .31:
			# Le personnage a déjà quitté le sol au premier pas du saut.
			sample(parts,"NinjaJump_Start" if running_jump else "Jump_Start",.09+.91*jump_time/.31,dt,.064)
		else:
			var hang := "NinjaJump_Idle_Loop" if running_jump else "Jump_Loop"
			sample(parts,hang,fposmod((jump_time-.31)/LIB.get_animation(hang).length,1.),dt,.065)
	elif recovery < .26:
		sample(parts,"LayToIdle",recovery/.26,dt,.05)
	elif exit_time < .19:
		sample(parts,"Slide_Exit",exit_time/.19,dt,.045)
	elif land_time < (.18 if speed > 3. else .29):
		sample(parts,"NinjaJump_Land" if running_jump else "Jump_Land",land_time/(.23 if speed>3. else .32),dt,.05)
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
	if absf(wall_lean) > .001:
		var pivot: Vector3 = (parts[4].position+parts[5].position)*.5
		var tilt := Basis(Vector3.BACK,wall_lean)
		for i in 6:
			parts[i].position = pivot+tilt*(parts[i].position-pivot)
			parts[i].basis = tilt*parts[i].basis

		if wall==WALL_RUN:
			# Les semelles poussent alternativement contre la paroi.
			var side=signf(wall_lean)
			var weight=smoothstep(0.,.105,wall_time)
			var cycle=wall_time*clampf(speed/3.25,1.85,3.2)
			for leg in 2:
				var u=fposmod(cycle+.5*leg,1.)
				var push=sin(PI*clampf((u-.35)/.65,0.,1.))
				var z=lerpf(-.30,.30,u/.35) if u<.35 else .30*cos((u-.35)*PI/.65)
				var ankle=pivot+Vector3(side*(.245-.34*push),-.49+.165*push+.055*(leg*2-1),z)
				var thigh=parts[4+leg]
				var knee=parts[8+leg]
				var foot=parts[10+leg]
				IK.reach(thigh,knee,foot.position,ankle,Vector3(-side*.2,.2,-1.),weight)
				var sole=Basis(Vector3.BACK,side*(1.4-.92*push))*Basis(Vector3.RIGHT,.32*push)
				foot.basis=foot.basis.slerp((thigh.basis*knee.basis).inverse()*sole,weight)
