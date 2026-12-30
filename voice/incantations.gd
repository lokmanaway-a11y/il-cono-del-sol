extends RefCounted

const WORDS = preload("res://art/powers.gd").NAMES
const TUSK := preload("res://sim/spells.gd").TUSK
const RASENGAN := preload("res://sim/spells.gd").RASENGAN
const SHORT_INCANTATIONS = {
	"rasengan": RASENGAN, "rasengane": RASENGAN, "rasangan": RASENGAN,
	"razangan": RASENGAN, "razengan": RASENGAN,
	# Même prononciation courte, transcrite de plusieurs façons par tinyASR.
	"tusk": TUSK, "teusk": TUSK, "teusque": TUSK, "teusques": TUSK, "teusc": TUSK, "teusq": TUSK,
	"tusque": TUSK, "tusques": TUSK, "teuske": TUSK, "kiusk": TUSK, "dusk": TUSK,
	"thiosque": TUSK, "tiosk": TUSK, "tesque": TUSK, "tosc": TUSK,
	# Les confusions de Barrage sont des formules entières. « Rage » seul
	# et une phrase qui contient ces mots ne doivent pas déclencher le sort.
	"parage": 17, "par age": 17, "la rage": 17, "a l age": 17,
	# Transcriptions secondaires obtenues avec « Parage » et « Par âge ».
	"arage": 17, "par rage": 17, "par rache": 17, "par hash": 17, "par h": 17,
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
	"britaaidemoi": 18, "regardeaidemoi": 18, "pritaaidemoi": 18, "caraidemoi": 18,
	"parmutation": 3, "pauldesmillemorts": 15, "oncrache": 7,
	"recoucher": 9, "rickochef": 9, "ricochef": 9, "ricardaidemoi": 18, "pommedesmillemorts": 15,
	"chiendans": 19, "sherradansait": 19, "cherradansait": 19, "charadansait": 19, "cheradansait": 19, "charatenseigne": 19, "charatels": 19, "chartenseigne": 19,
}
const RETRY_RATES := {
	"paralysique": 1.17, "parrepulsion": 1.11, "encrash": 1.11,
	"recoucher": 1.0, "ricardaidemoi": 1.08, "pommedesmillemorts": 1.0,
	"rickochef": 1.0, "ricochef": 1.0, "chiendans": 1.0, "sherradansait": 1.0, "cherradansait": 1.0, "charadansait": 1.08, "cheradansait": 1.08,
	"charatenseigne": 1.0, "charatels": 1.0, "chartenseigne": 1.0,
	"pommedesmillemasques": 1.11, "regardeaidemoi": 1.11,
}

# Le décodeur produit du français libre. Un seul nom entier est accepté,
# même si le modèle a séparé ses syllabes ou ajouté un article.
const TRANSCRIPTS = {
	"effacement":0, "effasement":0, "paralysie":1, "paralysies":1, "paralyici":1,
	"repulsion":2, "repulsions":2, "repulssion":2, "repution":2, "prepulsion":2,
	"permutation":3, "retour":4, "gravite":5, "inversion":6,
	"ancrage":7, "antrage":7, "entrage":7, "encrage":7, "accrage":7, "accrache":7, "silence":8,
	"ricochet":9, "ricochets":9, "ricocher":9, "recocher":9, "recochet":9, "retoche":9, "recoche":9,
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
	"naissancedelastredivin":20, "chibakutensei":20, "chibakutense":20, "chibakoutensei":20, "chibakoutense":20,
	# Transcriptions de la formule entière sur les voix françaises.
	"shibaputanc":20, "shibacutenc":20, "chibacutenc":20, "shibacutanc":20, "chibacutanc":20, "chibakutancest":20, "thibackoutenseigne":20, "chibakoutenseigne":20,
	"kibakutenseigne":20, "shibacutansait":20, "shibacutensait":20, "shibakoutansey":20,
	"tchibakoutensei":20, "tchibakutensei":20, "shibakutensei":20, "chibakoutensai":20,
	"repulsionceleste":19,
	# Variantes de Shinra Tensei sur la formule entière.
	"charatensi":19, "shinratensi":19, "shinratensei":19, "shinratense":19, "shinratensait":19, "chinratensei":19, "chinratense":19,
	"charatensei":19, "charatense":19, "charatensait":19, "charatanse":19, "chartense":19,
}

static func _normalize(raw: String) -> String:
	var normalized := raw.to_lower().strip_edges()
	for ch in ["é","è","ê","ë"]:
		normalized = normalized.replace(ch,"e")
	normalized = normalized.replace("â", "a").replace("̂", "").replace("̀", "").replace("à", "a").replace("ï", "i").replace("̈", "").replace("́", "")
	for ch in ["’", "'", "-", "‑", ".", "?", "!", ",", "«", "»", "…", "\t", "\n", "\r", " ", " "]:
		normalized = normalized.replace(ch," ")
	return normalized.strip_edges()

static func confirms_variant(raw: String, expected: int) -> bool:
	match _normalize(raw).replace(" ", ""):
		"ancrache": return expected == 7
		"ricademoi", "rikademoi": return expected == 18
		"shinradansait", "chinradansait": return expected == 19
		"diusc", "busque": return expected == TUSK
	return false

static func retry_spell(raw: String) -> int:
	var compact := _normalize(raw).replace(" ", "")
	if RETRY_TRANSCRIPTS.has(compact):
		return RETRY_TRANSCRIPTS[compact]
	# Une consonne ou une voyelle mal entendue autorise une vérification
	# acoustique. Ne jamais lancer un sort sur cette ressemblance seule.
	if compact.length() < 7 or compact.length() > 25 or identify(raw) >= 0:
		return -1
	for id in WORDS.size():
		var name := _normalize(WORDS[id]).replace(" ", "")
		if name.length() != compact.length():
			continue
		var differences := 0
		for i in name.length():
			if name[i] != compact[i]:
				differences += 1
				if differences > 1:break
		if differences == 1:
			return id
	return -1

# Poids en dixièmes de point dans la recherche de tinyASR. Toujours exiger
# une nouvelle transcription complète du sort pressenti, jamais un préfixe.
static func context_weight(raw: String) -> int:
	match _normalize(raw).replace(" ", ""):
		"ritaaidemoi", "pritaaidemoi", "caraidemoi": return 18
		"recoucher", "ricardaidemoi", "pommedesmillemorts", "rickochef", "ricochef": return 18
		"charadansait", "chiendans", "sherradansait", "cherradansait": return 18
		"", "parmutation", "cheradansait", "charatenseigne", "charatels", "chartenseigne", "pauldesmillemorts", "oncrache": return 13
	return 18 if not RETRY_TRANSCRIPTS.has(_normalize(raw).replace(" ", "")) else 0

static func clarify_consonants(raw: String) -> bool:
	return _normalize(raw).replace(" ", "") in ["charadansait", "cheradansait"]

static func retry_rate(raw: String) -> float:
	var key := _normalize(raw).replace(" ", "")
	return RETRY_RATES.get(key, 1.14 if RETRY_TRANSCRIPTS.has(key) else 1.0)

# Sur les deux syllabes japonaises, tinyASR hésite entre « en » et
# « an », et entre « sei », « sey » et « saï ». Exiger les deux mots.
static func _shinra(key: String) -> bool:
	for start: String in ["shinra", "chinra", "shinera", "chinera", "shynra", "shira", "shara", "chara", "shera", "chera", "shinla", "chinla"]:
		if key.begins_with(start) and key.substr(start.length()) in ["tensei","tensey","tensai","tense","tensi","tensait","tansei","tansey","tansai","tanse","tanc","tenc","teense","tenseil","tenseille","tenseye"]:
			return true
	return key in ["charatempsc", "charlesattensi", "chainlatnc", "chinlatnc", "chantlatnc"]

static func identify(raw: String) -> int:
	var normalized := _normalize(raw)
	# Les formules courtes doivent former un énoncé complet, sans article ajouté.
	var short_spell: int = SHORT_INCANTATIONS.get(" ".join(normalized.split(" ", false)), -1)
	if short_spell >= 0:
		return short_spell
	var compact := normalized.replace(" ", "")
	if _shinra(compact):return 19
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
