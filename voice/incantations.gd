extends RefCounted

const WORDS = preload("res://art/powers.gd").NAMES
const SHORT_INCANTATIONS = {
	"frappe divine": 15,
	"teleportation": 16,
}

# Le décodeur produit du français libre. Un seul nom entier est accepté,
# même si le modèle a séparé ses syllabes ou ajouté un article.
const TRANSCRIPTS = {
	"effacement":0, "paralysie":1, "paralysies":1,
	"repulsion":2, "repulsions":2, "repulssion":2,
	"permutation":3, "retour":4, "gravite":5, "inversion":6,
	"ancrage":7, "antrage":7, "encrage":7, "accrage":7, "silence":8,
	"ricochet":9, "ricochets":9, "ricocher":9, "recocher":9, "recochet":9,
	"duplication":10, "compression":11, "rupturespatiale":12,
	"rupturespatial":12, "spheredelespaceinfini":13, "spheredelespaceinfinie":13,
	# Variantes de transcription observées sur la formule entière.
	"fairedelespaceinfini":13, "sferedelespaceinfini":13, "sertdelespaceinfini":13,
	"boucletemporelle":14, "boucletemporel":14,
	# Le modèle écrit parfois « pomme » et peut transcrire le nombre en chiffres.
	"paumedesmillemains":15, "paumedesmillemain":15, "paumesdesmillemains":15,
	"pommedesmillemains":15, "pommedesmillemain":15, "pommesdesmillemains":15,
	"paumedes1000mains":15, "paumedes1000main":15, "paumesdes1000mains":15,
	"pommedes1000mains":15, "pommedes1000main":15, "pommesdes1000mains":15,
	"paumedesmillesmains":15, "pommedesmillesmains":15,
	"pommedesmillements":15, "pommedesmillementents":15,
	# Transcriptions observées pour le nom prononcé à la française.
	"hiraishin":16, "iraishin":16, "hiraichine":16, "iraichine":16,
	"irishin":16, "irishine":16, "irachim":16, "iraetchine":16, "iraetchin":16, "iraetshin":16,
	"iraychine":16, "iraichin":16,
	"irayechine":16, "ireishin":16, "ireshin":16, "irashine":16, "irachin":16, "etraichin":16,
	"barrage":17,
	# Transcriptions de l’appel entier, y compris les liaisons et les
	# variantes observées sur les deux voix de vérification françaises.
	"rikaamoua":18, "ricaamoua":18, "rekaamoi":18, "rekamoi":18,
	"prikaamoi":18, "prequaamoi":18, "precaamoi":18,
	"rikaamoi":18, "ricaamoi":18, "ricardmoi":18, "ricardamoi":18, "rikamoi":18, "ricamoi":18,
}

static func identify(raw:String) -> int:
	var normalized := raw.to_lower().strip_edges()
	for ch in ["é","è","ê","ë"]:
		normalized = normalized.replace(ch,"e")
	normalized = normalized.replace("à", "a").replace("ï", "i").replace("̈", "").replace("́", "")
	for ch in ["’", "'", "-", ".", "?", "!", ",", "«", "»", "…", "\t", "\n", "\r", " ", " "]:
		normalized = normalized.replace(ch," ")
	normalized = normalized.strip_edges()
	# Les formules courtes doivent former un énoncé complet, sans article ajouté.
	var short_spell: int = SHORT_INCANTATIONS.get(" ".join(normalized.split(" ", false)), -1)
	if short_spell >= 0:
		return short_spell
	# « La gravité » déclenche un faux positif dans les deux séries de témoins.
	if normalized.replace(" ", "") == "lagravite":
		return -1
	for article in ["la ", "le ", "l "]:
		if normalized.begins_with(article):
			normalized = normalized.trim_prefix(article)
			break
	return TRANSCRIPTS.get(normalized.replace(" ",""),-1)
