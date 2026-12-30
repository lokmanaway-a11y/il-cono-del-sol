extends RefCounted

# Des silhouettes originales tirées des habitudes de quatre boxeurs animés.
# Miyata : appuis serrés, épaule de profil. Mashiba : main avant basse et longue.
# Ippo : base large, coudes plus proches. Joe : deux mains décalées, buste souple.
# Les hauteurs des mains sont relatives à la tête, les appuis au sol du personnage.
const STYLES = [
	{"rear":1,"hips":Vector3(-.013,.849,.023),"chest":Vector3(-.07,-.49,.045),"head_roll":.015,
		"lead":Vector3(.209,-.318,-.378),"back":Vector3(.225,-.401,-.218),
		"feet":Vector4(.145,.132,-.239,.181),"foot_yaw":Vector2(.095,-.47),"breath":Vector2(2.24,.014)},
	{"rear":0,"hips":Vector3(.035,.839,.036),"chest":Vector3(.075,-.59,-.068),"head_roll":-.048,
		"lead":Vector3(.237,-.465,-.398),"back":Vector3(.190,-.281,-.184),
		"feet":Vector4(.154,.132,-.245,.214),"foot_yaw":Vector2(.02,-.58),"breath":Vector2(1.95,.016)},
	{"rear":1,"hips":Vector3(-.023,.802,.004),"chest":Vector3(-.19,-.25,.012),"head_roll":-.022,
		"lead":Vector3(.196,-.258,-.285),"back":Vector3(.198,-.283,-.233),
		"feet":Vector4(.211,.183,-.212,.188),"foot_yaw":Vector2(.19,-.31),"breath":Vector2(2.65,.011)},
	{"rear":0,"hips":Vector3(-.044,.839,-.022),"chest":Vector3(-.10,-.18,.144),"head_roll":.077,
		"lead":Vector3(.221,-.296,-.282),"back":Vector3(.259,-.465,-.192),
		"feet":Vector4(.179,.204,-.201,.147),"foot_yaw":Vector2(.15,-.39),"breath":Vector2(2.05,.017)},
]

static func style(skin: int) -> Dictionary:
	return STYLES[mini(skin,STYLES.size()-1)]
