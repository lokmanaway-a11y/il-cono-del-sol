extends RefCounted

const WORDS = preload("res://art/powers.gd").NAMES
const SHORT_INCANTATIONS = {
	"frappe divine": 15,
	"teleportation": 16,
}

# L’appel doit former un énoncé complet, nom et demande ensemble.
# La même syllabe peut être écrite avec C, K ou QU et le D peut
# se retrouver dans le nom. « Rika et moi » n'a pas le son D.
const RIKA_NAMES := ["rika","rica","reka","reca","prika","prica","preka","preca","riqua","requa","priqua","prequa"]
const RIKA_CALLS := ["aidemoi","daidemoi","edemoi","dedemoi","etdemoi","edmoi"]

static func _rika(compact: String) -> bool:
	if compact == "retaaidemoi":return true
	# La transcription peut coller les trois syllabes finales au prénom.
	if compact in ["ricademois", "rikademois", "ricadeaidemoi", "rikadeaidemoi"]:return true
	for name: String in RIKA_NAMES:
		if compact.begins_with(name):
			return compact.trim_prefix(name).trim_suffix("s") in RIKA_CALLS
	return false

# Ces transcriptions peuvent désigner une autre phrase. Seul un second
# décodage donnant une incantation entière permet de les reconnaître.
const RETRY_TRANSCRIPTS := {
	"ritaaidemoi": 18, "ricaedma": 18, "pricaetdebois": 18, "prikaetdebois": 18,
	"recattemoi": 18, "pommedesmillemasques": 15, "ilrachine": 16,
	"paralysique": 1, "requeteaidemoi": 18,
	"parrepulsion": 2, "paralysez": 1, "encrash": 7,
	"britaaidemoi": 18, "regardeaidemoi": 18,
}
const RETRY_RATES := {
	"paralysique": 1.17, "parrepulsion": 1.11, "encrash": 1.11,
	"pommedesmillemasques": 1.11, "regardeaidemoi": 1.11,
}

# Le décodeur produit du français libre. Un seul nom entier est accepté,
# même si le modèle a séparé ses syllabes ou ajouté un article.
const TRANSCRIPTS = {
	"effacement":0, "paralysie":1, "paralysies":1, "paralyici":1,
	"repulsion":2, "repulsions":2, "repulssion":2, "repution":2, "prepulsion":2,
	"permutation":3, "retour":4, "gravite":5, "inversion":6,
	"ancrage":7, "antrage":7, "entrage":7, "encrage":7, "accrage":7, "accrache":7, "silence":8,
	"ricochet":9, "ricochets":9, "ricocher":9, "recocher":9, "recochet":9, "retoche":9,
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
	"pommedesmillements":15, "pommedesmillementents":15, "pauldesmillemains":15,
	"pauldesmillements":15, "commedesmillemains":15, "commedesmillements":15,
	# Transcriptions observées pour le nom prononcé à la française.
	"hiraishin":16, "iraishin":16, "hiraichine":16, "iraichine":16,
	"irishin":16, "irishine":16, "irachim":16, "iraetchine":16, "iraetchin":16, "iraetshin":16,
	"iraychine":16, "iraichin":16, "iraichi":16,
	"irayechine":16, "ireishin":16, "ireshin":16, "irachin":16, "etraichin":16,
	"barrage":17,
	"repulsionceleste":19,
	# Variantes de Shinra Tensei sur la formule entière.
	"shinratensei":19, "shinratense":19, "shinratensait":19, "chinratensei":19, "chinratense":19,
	"charatensei":19, "charatense":19, "charatensait":19, "charatanse":19, "chartense":19,
}

static func _normalize(raw: String) -> String:
	var normalized := raw.to_lower().strip_edges()
	for ch in ["é","è","ê","ë"]:
		normalized = normalized.replace(ch,"e")
	normalized = normalized.replace("à", "a").replace("ï", "i").replace("̈", "").replace("́", "")
	for ch in ["’", "'", "-", "‑", ".", "?", "!", ",", "«", "»", "…", "\t", "\n", "\r", " ", " "]:
		normalized = normalized.replace(ch," ")
	return normalized.strip_edges()

static func retry_spell(raw: String) -> int:
	return RETRY_TRANSCRIPTS.get(_normalize(raw).replace(" ", ""), -1)

static func retry_rate(raw: String) -> float:
	return RETRY_RATES.get(_normalize(raw).replace(" ", ""), 1.14)

static func identify(raw: String) -> int:
	var normalized := _normalize(raw)
	# Les formules courtes doivent former un énoncé complet, sans article ajouté.
	var short_spell: int = SHORT_INCANTATIONS.get(" ".join(normalized.split(" ", false)), -1)
	if short_spell >= 0:
		return short_spell
	var compact := normalized.replace(" ", "")
	if _rika(compact):
		return 18
	# « La gravité » déclenche un faux positif dans les deux séries de témoins.
	if compact == "lagravite":
		return -1
	for article in ["la ", "le ", "l "]:
		if normalized.begins_with(article):
			normalized = normalized.trim_prefix(article)
			break
	return TRANSCRIPTS.get(normalized.replace(" ",""),-1)
