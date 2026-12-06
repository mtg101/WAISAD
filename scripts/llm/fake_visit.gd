extends RefCounted
# gdlint: disable=max-line-length
## The fake AI's visits (M10), for tests and the fake game: at a place (its things are in the
## message), a narration that goes somewhere ("go to the chapel", "visit the forge") is a visit to
## the thing it names, if the place has one, else to a new one: the catalogue asset its word names,
## or a hut standing in for it, declared.
##
##   var text := FakeVisit.reply(messages)   # "" if it isn't a visit

const Prompts = preload("res://scripts/narration/prompts.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

const GOING := ["go to", "goes to", "went to", "visit", "walk over", "walk to", "head to", "head over", "over to", "up to", "towards", "look at"]
const THINGS := "Its things (id: asset): "


static func reply(messages: Array) -> String:
	var content := str(messages[-1].get("content", "")) if not messages.is_empty() else ""
	var at := content.find(THINGS)
	if at < 0:
		return ""
	var narration := Prompts.narration_in(messages).strip_edges()
	var said := narration.to_lower()
	if not GOING.any(func(g): return said.contains(g)):
		return ""
	var things := {}
	var listed := content.substr(at + THINGS.length()).get_slice("\n", 0).trim_suffix(".")
	for pair in listed.split(", ", false):
		things[pair.get_slice(": ", 0)] = pair.get_slice(": ", 1)
	var words := Array(said.replace("'s", "").replace(".", "").replace(",", "").replace("!", "").split(" ", false))
	var to := {}
	var substitutions := []
	for id in things:
		if str(id).split("_").has(words[-1]) or words.has(str(id)):
			to = {"id": id, "new": false, "asset": things[id], "relations": []}
	if to.is_empty():
		var word: String = words[-1]
		var asset := ""
		for entry in Catalogue.load_from().get("assets", []):
			if str(entry["id"]).split("_").has(word):
				asset = str(entry["id"])
		if asset == "":
			asset = "building_hut"
			substitutions.append({"asked": word, "used": asset})
		to = {"id": word, "new": true, "asset": asset, "relations": []}
	return JSON.stringify({"meant": narration, "ends": "at the " + str(to["id"]).replace("_", " "), "kind": "visit",
		"time_of_day": {"from": _now(content, "time of day"), "to": _now(content, "time of day")}, "weather": {"from": _now(content, "weather"), "to": _now(content, "weather")},
		"narration_echo": [str(to["id"]).replace("_", " ")], "to": to, "substitutions": substitutions}, "", false)


## The time of day or weather the message says it is now.
static func _now(content: String, what: String) -> String:
	var mark := "Current %s: " % what
	var at := content.find(mark)
	return content.substr(at + mark.length()).get_slice(".", 0) if at >= 0 else ("day" if what == "time of day" else "clear")
