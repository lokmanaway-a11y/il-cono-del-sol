extends SceneTree

const Incantations = preload("res://voice/incantations.gd")
const Voice = preload("res://voice/voice.gd")
const Codec = preload("res://voice/adpcm.gd")
const PALM := 15
const HIRAISHIN := 16
const BARRAGE := 17
const REPULSION := 2
const CELESTIAL_REPULSION := 19

var _failures := 0

func _initialize() -> void:
	for spell: int in Incantations.WORDS.size():
		var name: String = Incantations.WORDS[spell]
		_check(Incantations.identify(name) == spell, name)
	_check(Incantations.identify("Sert de l’espace infini") == 13, "variante de Sphère de l’espace infini")
	_check(Incantations.identify("La répulsion") == 2, "article retranscrit avant Répulsion")
	_check(Incantations.identify("Prépulsion.") == REPULSION, "variante de transcription tinyASR pour Répulsion")
	_check(Incantations.identify("Accrage.") == 7, "variante de transcription tinyASR pour Ancrage")
	_check(Incantations.identify("Accrache.") == 7, "variante de transcription faible pour Ancrage")
	_check(Incantations.identify("Récochet.") == 9, "variante de transcription tinyASR pour Ricochet")
	_check(Incantations.identify("Retoché.") == 9, "variante de transcription rapide pour Ricochet")
	for raw: String in ["Paume des 1000 mains", "« La PAUME des 1 000 mains ! »",
			"Paume des 1 000 mains", "Paumes des mille mains", "Pomme des mille mains.",
			"Paume des mille main", "Paume\tdes mille mains", "Paume des milles mains",
			"Pomme des millements", "La pomme des mille mentents", "Paul des mille mains",
			"Comme des millements", "« Frappe\tdivine ! »"]:
		_check(Incantations.identify(raw) == PALM, raw)
	for raw: String in ["Hiraishin", "« Hiraïshin ! »", "Iraï-chine", "Irishin.", "Irachim.", "Ira et Chine.",
			"Iray Chine.", "Iraïchin.", "Iraye chine", "Ireishin", "Ireshin", "Irachin",
			"Et Raichin", "Irishine", "Ira et Chin", "Ira et Shin", "Téléportation", "« TÉLÉPORTATION ! »"]:
		_check(Incantations.identify(raw) == HIRAISHIN, raw)
	for raw: String in ["Barrage", "« BARRAGE ! »", "Le barrage."]:
		_check(Incantations.identify(raw) == BARRAGE, raw)
	for raw: String in ["Répulsion céleste", "La répulsion céleste", "« RÉPULSION CÉLESTE ! »",
			"Shinra Tensei", "Shinra Tenseï", "Chinra Tensé", "Shinra tensait", "Chara Tensei",
			"Char a tensé", "Chartensé", "Chara tensait", "Charatansé"]:
		_check(Incantations.identify(raw) == CELESTIAL_REPULSION, raw)
	for raw: String in ["Rika, aide-moi !", "Rica aide moi", "Rika aide‑moi", "Reta, aide-moi",
			"Préqua, aide-moi", "Ricademois", "Rica d’aide-moi", "Récadaide-moi", "Rekad, aide-moi",
			"Ricade, aide-moi", "Prika aide-moi"]:
		_check(Incantations.identify(raw) == 18, raw)
	_check(Incantations.retry_spell("Rita, aide-moi.") == 18, "seconde lecture possible pour un nom incertain")
	_check(Incantations.retry_spell("Rita, aide-moi maintenant.") < 0, "phrase entière exigée avant la seconde lecture")
	_check(Incantations.retry_spell("En crash.") == 7, "Ancrage exige une relecture si le texte dit « En crash »")
	for raw: String in ["Rika", "à moi", "Rika à moi", "Rica à moi", "Rika et moi", "Rika aide", "aide-moi",
			"Rika aide-moi maintenant", "est-ce que Rika aide-moi", "Rika aide-moi Rika aide-moi", "Erika aide-moi",
			"Préqua de, aide-moi",
			"Rita aide-moi", "Brita, aide-moi", "Regarde, aide-moi", "Requête aide-moi", "Rika et moi", "Rika a des amis", "Rica Edma", "Prica et debois", "Récatte-moi",
			"Retouché", "retouche cette photo", "Arrache", "En crash", "Par répulsion", "Paralysique",
			"paume", "mille mains", "paume des mille", "paume de la main", "comme des mille moments",
			"paume des deux mains", "paume des mille mètres", "pomme des mille pains",
			"je prépare Paume des mille mains", "Paume des mille mains du temple",
			"Paume des mille mains, paume des mille mains", "paume des 100 mains", "pomme des mille vingt",
			"il sert de l’espace infini", "La gravité", "Hiroshima", "racine", "la Chine",
			"il ira en Chine", "ira en Chine", "Irak et Chine", "Iran et Chine", "j’irai en Chine", "ira chiner", "Irashine", "irai", "irech",
			"Il est riche", "Irène chine", "Iris chiné", "Pomme des mille mentons", "Pomme des mille moments",
			"frappe la vigne", "la frappe divine", "frappe divine maintenant", "frappe divine frappe divine",
			"téléportations", "la téléportation fonctionne", "la téléportation", "téléportation, téléportation",
			"hiraishin maintenant", "attends je lance hiraishin", "coups", "parage", "par âge",
			"barrage de coup", "barrage de coups", "barrage de cou", "barrage de coupe", "barrage en cours",
			"barrage de coups de pied", "je lance un barrage de coups",
			"Céleste", "Shinra", "Tensei", "Répulsion céleste maintenant", "Shinra Tensei maintenant",
			"je lance Répulsion céleste", "Répulsion et Céleste", "Répulsion de Céleste", "Répression céleste",
			"Chine intense", "Char a dansé", "Chara t’enseigne", "Chara tensait maintenant"]:
		_check(Incantations.identify(raw) == -1, "rejet de « %s »" % raw)
	_check_recognized_signal()
	_check_repulsion_signals()
	_check_short_pause()
	print("Vérifications de la reconnaissance : %d échec(s)" % _failures)
	quit(int(_failures > 0))

func _check_recognized_signal() -> void:
	var voice := Voice.new()
	var events: Array = []
	voice.recognized.connect(func(spell: int, word: String): events.append([spell, word]))
	voice._kit = [0]
	_transcript(voice, 1, "Paume des mille mains", 1000)
	_check(events.is_empty(), "aucun signal pour un ultime hors du kit")
	voice._kit = [PALM]
	_transcript(voice, 2, "Téléportation", 1005)
	_check(events.is_empty(), "aucun signal pour une formule courte hors du kit")
	_transcript(voice, 3, "Paume des mille mains" + " ".repeat(75) + "du temple", 1010)
	_check(events.is_empty(), "aucun signal pour une phrase plus longue que le diagnostic")
	_transcript(voice, 4, "Paume des 1000 mains", 1020)
	_transcript(voice, 5, "Frappe divine", 1030)
	_check(events == [[PALM, "Paume des mille mains"]], "nom complet puis formule courte rapprochés")
	events.clear()
	_transcript(voice, 6, "Iraïchine", 2000)
	_check(events.is_empty(), "aucun signal pour Hiraishin hors du vocabulaire")
	voice._kit = [HIRAISHIN]
	_transcript(voice, 7, "Il ira en Chine", 2010)
	_transcript(voice, 8, "Téléportation", 2020)
	_transcript(voice, 9, "Iraichine", 2030)
	_check(events == [[HIRAISHIN, "Hiraishin"]], "formule courte puis nom complet rapprochés")
	voice._kit = [PALM, HIRAISHIN]
	_transcript(voice, 10, "Frappe divine", 2050)
	_transcript(voice, 11, "Iraye chine", 2080)
	_check(events == [[HIRAISHIN, "Hiraishin"], [PALM, "Paume des mille mains"]],
		"dédoublonnage par sort, même entre deux sorts différents")
	_transcript(voice, 12, "Iraye chine", 2670)
	voice._handle_recognition({"kind": "transcript", "utterance": 12, "text": "Téléportation"}, 2800)
	_check(events == [[HIRAISHIN, "Hiraishin"], [PALM, "Paume des mille mains"], [HIRAISHIN, "Hiraishin"]],
		"nouvel énoncé après 650 ms, réponse déjà traitée ignorée")
	events.clear()
	_transcript(voice, 13, "Barrage", 3000)
	_check(events.is_empty(), "aucun signal pour Barrage hors du vocabulaire")
	voice._kit = [BARRAGE]
	_transcript(voice, 14, "Barrage de coups de pied", 3010)
	_transcript(voice, 15, "Barrage", 3020)
	_transcript(voice, 16, "BARRAGE !", 3030)
	_check(events == [[BARRAGE, "Barrage"]], "un seul signal pour deux détections rapprochées de Barrage")
	events.clear()
	voice._pending[17] = {"expires": 6550, "first_transcript": "Barrage",
		"expected_spell": BARRAGE, "confirming": true}
	voice._handle_recognition({"kind": "transcript", "utterance": 17, "text": "Parage"}, 4100)
	_check(events.is_empty(), "rejet de Barrage si le second décodage donne Parage")
	voice.free()

func _transcript(voice: Node, serial: int, raw: String, now: int) -> void:
	voice._pending[serial] = {"expires": now + Voice.RECOGNITION_TIMEOUT_MS}
	voice._handle_recognition({"kind": "transcript", "utterance": serial, "text": raw}, now)

func _check_repulsion_signals() -> void:
	var voice := Voice.new()
	var events: Array = []
	voice.recognized.connect(func(spell: int, word: String): events.append([spell, word]))
	voice._kit = [REPULSION]
	_transcript(voice, 1, "Répulsion céleste", 1000)
	_transcript(voice, 2, "Shinra Tensei", 1050)
	_check(events.is_empty(), "les deux formules du sort céleste sont écartées s’il est hors du kit")
	voice._kit = [CELESTIAL_REPULSION]
	_transcript(voice, 3, "Répulsion", 1100)
	_check(events.is_empty(), "Répulsion reste écartée si seule Répulsion céleste est équipée")
	voice._kit = [REPULSION, CELESTIAL_REPULSION]
	_transcript(voice, 4, "Répulsion céleste", 1200)
	_transcript(voice, 5, "Répulsion", 1300)
	_transcript(voice, 6, "Shinra Tensei", 1400)
	_transcript(voice, 7, "Shinra Tensei", 1900)
	_check(events == [[CELESTIAL_REPULSION, "Répulsion céleste"], [REPULSION, "Répulsion"],
		[CELESTIAL_REPULSION, "Répulsion céleste"]],
		"les deux Répulsions restent distinctes et l’autre formule partage le même délai de répétition")
	voice.free()

func _check_short_pause() -> void:
	var voice := Voice.new()
	var frame := PackedByteArray()
	frame.resize(Codec.FRAME * 2)
	for i in 3:
		voice._recognition_audio(frame, 0.02)
	var serial := voice._utterance
	for i in 7:
		voice._recognition_audio(frame, 0.0)
	voice._recognition_audio(frame, 0.02)
	_check(serial >= 0 and voice._utterance == serial, "pause de 280 ms gardée dans le même énoncé")
	for i in 8:
		voice._recognition_audio(frame, 0.0)
	_check(voice._utterance < 0, "fin d’énoncé après 320 ms de silence")
	voice.free()

func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr("ÉCHEC : " + description)
