extends RefCounted

# Chaîne à deux segments. La cible et le pôle sont exprimés dans le repère du personnage.
static func reach(upper:Node3D,lower:Node3D,end:Vector3,target:Vector3,pole:Vector3,weight:float):
	var a=lower.position.length()
	var b=end.length()
	var axis=(target-upper.position).normalized()
	var d=clampf(target.distance_to(upper.position),absf(a-b)+.002,a+b-.002)
	var along=(a*a-b*b+d*d)/(2.*d)
	var joint=axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,a*a-along*along))
	var shoulder=Basis(Quaternion(lower.position.normalized(),joint.normalized()))
	var wrist=Basis(Quaternion(end.normalized(),(axis*d-joint).normalized()))
	upper.basis=upper.basis.slerp(shoulder,weight)
	lower.basis=lower.basis.slerp(shoulder.inverse()*wrist,weight)
