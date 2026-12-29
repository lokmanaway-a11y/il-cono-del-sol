extends RefCounted

# Le fragment est lu par le jeu, sans passer dans la requête HTTP de téléchargement.
const PREFIX = "https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/tag/v0.3.6#salon="
const DOMAIN = ".trycloudflare.com"

static func make(link: String, code: String) -> String:
	var name := link.trim_prefix("https://").trim_suffix(DOMAIN)
	return PREFIX + name + "." + code

static func parse(value: String) -> Dictionary:
	value = value.strip_edges()
	if not value.begins_with(PREFIX):
		return {}
	var match_data := RegEx.create_from_string("^([a-z0-9][a-z0-9-]{0,61}[a-z0-9])[.]([a-zA-Z0-9_-]{1,12})$").search(value.trim_prefix(PREFIX))
	if match_data == null:
		return {}
	return {"address":"https://" + match_data.get_string(1) + DOMAIN, "code":match_data.get_string(2)}
