extends Node
# gdlint: disable=max-line-length
## Places have names (20 Dec): reaching somewhere new, the storyteller's asked the place's own name,
## on its own, as the stand-ins are asked: the narration's, word for word, or one it makes up. Asked in
## the language's place field (drafts 32 to 34), the trained 4B kept given names but never made one
## up ("the large village", so the next large village was the same place); asked on its own, it keeps
## every given name and makes up a proper one in most (tools/name_try.py: 20 of 24). The place is then
## called that in the world, on the map and in what the storyteller's told next (SceneWorld.rename).
## 22 Dec: told the place as the storyteller put it too, it handed that back ("A village by the river",
## "Market Town"): 12 of 36 on name_try's 12 cases (none of 24 made up). Asked from the narration
## alone: 23 of 36 (11 of 24 made up, given names all kept); the made-up names repeat (Hartley's, Tolley's),
## so a name another place has is asked once more, seeded otherwise: 22 of 36 counting a repeat wrong,
## 1 repeat in 36 (20 and 6 without; told the names used, it copied them: 13).
##
## A child of the map: it asks while nothing's being read, one place at a time, each place once.

const RunLog = preload("res://scripts/util/run_log.gd")

const TITLE := "place name"
## tools/name_try.py's wording, word for word, as measured there (the game's since 22 Dec).
const ASK := ("A traveller in a story has just arrived somewhere new.\n"
	+ "The narration: \"%s\"\n"
	+ "What is this place's own name? If the narration calls it by a proper name, one you would find on a map or a sign, give that name, "
	+ "word for word. If not, make up a name of its own for it, as real places and inns have: a proper name that suits it, not made "
	+ "from the words of what it is.")

var game: Node
var _asking := false


func _ready() -> void:
	game = get_parent().game


func _process(_delta: float) -> void:
	if _asking or game == null or game.reading or game.service == null:
		return
	for key in game.world.data["places"]:
		if not game.world.data["places"][key].has("named"):
			_name(key)
			return


func _name(key: String) -> void:
	_asking = true
	var kept: Dictionary = game.world.data["places"][key]
	var given := await ask(game.service.backend, str(kept.get("said", "")))
	var others: Array = game.world.data["places"].keys().filter(func(k: String) -> bool: return k != key).map(func(k: String) -> String: return str(game.world.data["places"][k]["called"]).to_lower())
	var again := others.has(given.to_lower())
	if again:
		# A name another place has (22 Dec: Hartley's 4 times in 24; places are kept by name, so two
		# would be one): asked once more, seeded otherwise. Told the names used, it copied one.
		if "_reseed" in game.service.backend:
			game.service.backend._reseed = true
		given = await ask(game.service.backend, str(kept.get("said", "")))
	_asking = false
	if not game.world.data["places"].has(key):
		return
	var was: String = game.world.rename(key, given)
	if was != "" and str(game.state.get("where", "")) == was:
		game.state["where"] = given.strip_edges()  # what the storyteller's told next
	RunLog.write("place_name", {"was": str(kept.get("was", kept["called"])), "asked": given, "renamed": was != "", "asked_again": again,
		"still_used": others.has(given.to_lower())})


## The place's own name, as the storyteller answers ("" if it doesn't).
static func ask(backend: Node, said: String) -> String:
	var schema := {"title": TITLE, "type": "object", "properties": {"name": {"type": "string"}}, "required": ["name"]}
	var reply: Dictionary = await backend.ask_json([{"role": "user", "content": ASK % said}], schema)  # list-check: not content (the chat's keys)
	var parsed: Variant = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	return str(parsed.get("name", "")).strip_edges() if parsed is Dictionary else ""
