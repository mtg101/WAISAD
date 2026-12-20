extends Node
# gdlint: disable=max-line-length
## Places have names (20 Dec): reaching somewhere new, the storyteller's asked the place's own name,
## on its own, as the stand-ins are asked: the narration's, word for word, or one it makes up. Asked in
## the language's place field (drafts 32 to 34), the trained 4B kept given names but never made one
## up ("the large village", so the next large village was the same place); asked on its own, it keeps
## every given name and makes up a proper one in most (tools/name_try.py: 20 of 24). The place is then
## called that in the world, on the map and in what the storyteller's told next (SceneWorld.rename).
##
## A child of the map: it asks while nothing's being read, one place at a time, each place once.

const RunLog = preload("res://scripts/util/run_log.gd")

const TITLE := "place name"
## tools/name_try.py's ASK, word for word, as measured there.
const ASK := ("A traveller in a story has just arrived somewhere new.\n"
	+ "The narration: \"%s\"\n"
	+ "The place, as the storyteller put it: %s.\n"
	+ "What is this place's own name? If the narration gives it a name, that name, word for word. If not, make up a name of its own "
	+ "for it, as real places and inns have: a proper name that suits it, not made from the words of what it is.")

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
	var given := await ask(game.service.backend, str(kept.get("said", "")), str(kept["called"]))
	_asking = false
	if not game.world.data["places"].has(key):
		return
	var was: String = game.world.rename(key, given)
	if was != "" and str(game.state.get("where", "")) == was:
		game.state["where"] = given.strip_edges()  # what the storyteller's told next
	RunLog.write("place_name", {"was": str(kept.get("was", kept["called"])), "asked": given, "renamed": was != ""})


## The place's own name, as the storyteller answers ("" if it doesn't).
static func ask(backend: Node, said: String, called: String) -> String:
	var schema := {"title": TITLE, "type": "object", "properties": {"name": {"type": "string"}}, "required": ["name"]}
	var reply: Dictionary = await backend.ask_json([{"role": "user", "content": ASK % [said, called]}], schema)  # list-check: not content (the chat's keys)
	var parsed: Variant = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	return str(parsed.get("name", "")).strip_edges() if parsed is Dictionary else ""
