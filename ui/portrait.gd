extends RefCounted

# Les déplacements ne concernent que la présentation du combattant.
static func pose(doll,t:float,clock:float,dt:float):
	var clip="Idle_Loop"
	var phase=fposmod(clock/2.5,1.)
	var yaw=2.76+sin(clock*.84)*.21
	var offset=Vector3.ZERO
	var fade=.23
	match doll.skin:
		0: # Rei rejoint le premier plan à pied et pivote sur le dernier pas.
			var walk=smoothstep(.0,1.26,t)
			offset=Vector3(.32,0,-1.62)*(1.-walk)
			yaw=lerpf(2.98,yaw,smoothstep(.72,1.39,t))
			if t<1.10:
				clip="Walk_Loop"
				phase=fposmod(.08+t*.93,1.)
		1: # Sora se redresse depuis sa garde basse.
			if t<.49:
				clip="Crouch_Idle_Loop"
				phase=t
			elif t<.97:
				clip="Jump_Land"
				phase=.32+.68*smoothstep(.49,.97,t)
			yaw+=.61*(1.-smoothstep(.2,1.05,t))
		2: # Kai se retourne, le regard précède les épaules.
			yaw=lerpf(-.22,yaw,smoothstep(.26,1.14,t))+.11*sin(smoothstep(.78,1.39,t)*PI)
			if t>.31 and t<1.05:
				clip="Walk_Loop"
				phase=(t-.31)*1.24
		3: # Mika atterrit sur le côté puis reprend sa garde.
			var flight=1.-smoothstep(.04,.44,t)
			offset=Vector3(-.43*flight,.43*flight,-.95*flight)
			yaw=lerpf(3.83,yaw,smoothstep(.10,.99,t))
			fade=.13
			if t<.36:
				clip="NinjaJump_Idle_Loop"
				phase=t
			elif t<.92:
				clip="NinjaJump_Land"
				phase=(t-.36)/.56
	doll.rotation.y=yaw
	doll.position=offset
	doll.motion.sample(doll.pieces,clip,phase,dt,fade)
	if doll.skin==2:doll.limbs[1].rotate_y(.65*smoothstep(.08,.38,t)*(1.-smoothstep(.55,1.06,t)))
	doll.rig.follow(doll.pieces)
