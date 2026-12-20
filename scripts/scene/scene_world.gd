extends RefCounted
# gdlint: disable=max-line-length
## The new game's world, kept between plays (user://scene_world.json): where the traveller's got to
## (the storyteller's state), the last narrations, and each place stopped at, with what the
## storyteller put round the traveller there (the things and ground at stretch -1, in its own words
## and numbers). Next play carries on from the last place.
##
## Going back: the storyteller's told the places been to (`been`, in Language.prompt), so it can
## name one again; an answer that stops at a place kept before, coming from somewhere else, and
## that the storyteller says isn't somewhere new, has the place's kept things round its end beside
## its own (`back_to`): what it draws this time stays (the inn burned down, a crowd outside), and a
## kept thing it drew again (the same id) is drawn once, as it drew it now. Nothing in code decides
## it's a return: the storyteller does.
##
##   var world := SceneWorld.open(SceneWorld.path)   # "" keeps nothing (tests, --say, --shots)
##   answer = world.back_to(answer, where_before); world.after(text, answer, state)

const Language = preload("res://scripts/narration/language.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## How many narrations are kept, for the story list and the storyteller's recent words.
const STORY_KEPT := 20
## Setting off again, the place left is drawn round this much of the way out, in metres.
const SET_OFF_M := 20.0

static var path := "user://scene_world.json"

## {"state": the storyteller's state, "places": {key: {"called", "things", "ground"}}, "last": the
## last place's words, "story": the last narrations}.
var data := {"state": {}, "places": {}, "last": "", "story": []}  # list-check: not content (the kept file's field names)
## The file ("": nothing's kept).
var file := ""


static func open(at: String) -> RefCounted:
	var world: RefCounted = load("res://scripts/scene/scene_world.gd").new()
	world.file = at
	if at != "" and FileAccess.file_exists(at):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(at))
		if parsed is Dictionary:
			for key in world.data:
				if parsed.has(key) and typeof(parsed[key]) == typeof(world.data[key]):
					world.data[key] = parsed[key]
	return world


## Nothing kept yet: a new journey.
func is_new() -> bool:
	return data["places"].is_empty() and data["story"].is_empty()


func save() -> void:
	if file == "":
		return
	var out := FileAccess.open(file, FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify(data, "\t"))


## Starts again: nothing kept, and the file gone.
func forget() -> void:
	data = {"state": {}, "places": {}, "last": "", "story": []}  # list-check: not content (the kept file's field names)
	if file != "" and FileAccess.file_exists(file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	RunLog.write("world_forgotten", {"file": file})


## The places been to, in the storyteller's words.
func been() -> Array:
	return data["places"].values().map(func(p): return str(p["called"]))


## What's kept of a place (its things and ground), {} if it isn't one.
func place(words: String) -> Dictionary:
	return data["places"].get(key_of(words), {})


static func key_of(words: String) -> String:
	return words.strip_edges().to_lower().trim_prefix("the ")


## After each answer: the state and the story kept, and a place stopped at kept with what's round it
## (merged by id with what was kept there before).
func after(text: String, answer: Dictionary, state: Dictionary) -> void:
	data["state"] = state.duplicate(true)
	data["story"].append(text)
	data["story"] = data["story"].slice(-STORY_KEPT)
	var called := str(answer.get("place", "")).strip_edges()
	if Language.stops(answer) and called != "":
		var key := key_of(called)
		var kept: Dictionary = data["places"].get(key, {"called": called, "things": [], "ground": []})
		var round_it := around(answer)
		for thing in round_it["things"]:
			var id := str(thing.get("id", ""))
			kept["things"] = kept["things"].filter(func(t): return id == "" or str(t.get("id", "")) != id)
			kept["things"].append(thing)
		if not round_it["ground"].is_empty():
			kept["ground"] = round_it["ground"]
		data["places"][key] = kept
		data["last"] = str(kept["called"])
	save()


## The things and ground round where an answer ends (stretch -1).
static func around(answer: Dictionary) -> Dictionary:
	var things := []
	for thing in answer.get("things", []) if answer.get("things", []) is Array else []:
		if thing is Dictionary and _here(thing.get("at", {}).get("stretch", 0) if thing.get("at", {}) is Dictionary else 0):
			things.append(thing.duplicate(true))
	var ground := []
	for each in answer.get("ground", []) if answer.get("ground", []) is Array else []:
		if each is Dictionary and _here(each.get("stretch", 0)):
			ground.append(each.duplicate(true))
	return {"things": things, "ground": ground}


static func _here(stretch: Variant) -> bool:
	return (stretch is int or stretch is float) and int(stretch) == -1


## Setting off again: the place left (the last one stopped at), drawn round the traveller before the
## way out: a short first stretch of the opening's own way, with the place's kept things and ground
## (the opening's if it kept none). {} if there's no place, or it kept nothing.
func set_off_from(answer: Dictionary) -> Dictionary:
	var kept := place(str(data.get("last", "")))
	if kept.is_empty() or kept["things"].is_empty():
		return {}
	var stretches: Array = answer.get("stretches", []) if answer.get("stretches", []) is Array else []
	var first: Dictionary = stretches[0].duplicate(true) if not stretches.is_empty() and stretches[0] is Dictionary else {}
	first.merge({"way_width_m": 4.0}, false)
	first.merge({"length_m": SET_OFF_M, "turn_deg": 0.0, "climb_m": 0.0}, true)
	first.erase("hides_what_follows")
	var ground: Array = kept["ground"] if not kept["ground"].is_empty() else answer.get("ground", [])
	RunLog.write("set_off_from", {"place": kept["called"], "things": kept["things"].size()})
	return {"ends": "still travelling", "place": kept["called"], "stretches": [first], "ground": ground.duplicate(true), "things": kept["things"].duplicate(true),
		"particles": [], "light": answer.get("light", {}), "only_mentioned": []}


## Going back: an answer that stops at a kept place, coming from somewhere else (where_before), and
## not somewhere new by the storyteller's word, has the place's kept things round its end beside its
## own (those it drew again, by id, as it drew them now), and the kept ground if it gave none there
## ("back_to": the place's words). Any other answer comes back as it was.
func back_to(answer: Dictionary, where_before: String) -> Dictionary:
	var called := str(answer.get("place", "")).strip_edges()
	if not Language.stops(answer) or called == "" or bool(answer.get("somewhere_new", false)) or key_of(called) == key_of(where_before):
		return answer
	var kept := place(called)
	if kept.is_empty():
		return answer
	var out := answer.duplicate(true)
	var own := around(answer)
	var drawn_ids := (answer.get("things", []) as Array).map(func(t): return str(t.get("id", "")) if t is Dictionary else "")
	var added: Array = kept["things"].filter(func(t): return not drawn_ids.has(str(t.get("id", ""))))
	out["things"] = (answer.get("things", []) as Array) + added.duplicate(true)
	if own["ground"].is_empty() and not kept["ground"].is_empty():
		out["ground"] = (answer.get("ground", []) as Array) + kept["ground"].duplicate(true)
	out["back_to"] = kept["called"]
	RunLog.write("back_to", {"place": kept["called"], "kept_added": added.size(), "own": own["things"].size()})
	return out
