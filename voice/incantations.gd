extends RefCounted

const WORDS = preload("res://art/powers.gd").NAMES
# Le décodeur produit du français libre. Un seul nom entier est accepté,
# même si le modèle a séparé ses syllabes ou ajouté un article.
const TRANSCRIPTS = {
	"effacement":0, "paralysie":1, "paralysies":1,
	"repulsion":2, "repulsions":2, "repulssion":2,
	"permutation":3, "retour":4, "gravite":5, "inversion":6,
	"ancrage":7, "antrage":7, "encrage":7, "silence":8,
	"ricochet":9, "ricochets":9, "ricocher":9, "recocher":9,
	"duplication":10, "compression":11, "rupturespatiale":12,
	"rupturespatial":12, "spheredelespaceinfini":13, "spheredelespaceinfinie":13,
	# Une initiale /s/ coupée par une porte de bruit peut produire « faire ».
	"fairedelespaceinfini":13, "sferedelespaceinfini":13,
	"boucletemporelle":14, "boucletemporel":14,
}

static func identify(raw:String) -> int:
	var normalized := raw.to_lower().strip_edges()
	for ch in ["é","è","ê","ë"]:
		normalized = normalized.replace(ch,"e")
	for ch in ["’", "'", "-", ".", "?", "!", ",", "«", "»", "…", " ", "́"]:
		normalized = normalized.replace(ch," ")
	normalized = normalized.strip_edges()
	for article in ["la ", "le ", "l "]:
		if normalized.begins_with(article):
			normalized = normalized.trim_prefix(article)
			break
	return TRANSCRIPTS.get(normalized.replace(" ",""),-1)
