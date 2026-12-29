extends RefCounted

# Le fragment est lu par le jeu, sans passer dans la requête HTTP du navigateur.
const PREFIX = "#salon="

static func make(link: String, code: String) -> String:
	return link.trim_suffix("/") + "/" + PREFIX + code

static func parse(value: String) -> Dictionary:
	var parts := value.strip_edges().split(PREFIX)
	if parts.size() != 2 or not RegEx.create_from_string("^[a-zA-Z0-9_-]{1,12}$").search(parts[1]):
		return {}
	var origin := parts[0].trim_suffix("/").to_lower()
	if not RegEx.create_from_string("^https://[a-z0-9][a-z0-9-]{0,61}[a-z0-9][.]trycloudflare[.]com$").search(origin):
		return {}
	return {"address":origin,"code":parts[1]}
