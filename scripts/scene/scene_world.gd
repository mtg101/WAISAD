extends RefCounted
# gdlint: disable=max-line-length
## The new game's world, kept between plays (a journey's file, SceneJourneys): where the traveller's got to
## (the storyteller's state), the last narrations, and each place stopped at, with what the
## storyteller put round the traveller there (the things and ground at stretch -1, in its own words
## and numbers). Next play carries on from the last place. What the expected question added there
## (SceneExpected: the horses, a cat, crates on the cobbles) is kept with it too (`keep_expected`), so a
## reopen or a return draws it at once, as the model made it (Russell, 22 Dec: object permanence).
##
## Going back: the storyteller's told the places been to (`been`, in Language.prompt), so it can
## name one again; an answer that stops at a place kept before, by its name, coming from somewhere
## else, has the place's kept things round its end beside
## its own (`back_to`): what it draws this time stays (the inn burned down, a crowd outside), and a
## kept thing it drew again (the same id) is drawn once, as it drew it now. Nothing in code decides
## it's a return: the storyteller does, by naming a place been to (places have names of their own,
## scene_place_names.gd). Its "somewhere new" isn't asked here: being back, it said new in 4 of 6
## (Russell's call, 20 Dec: go by the name).
##
##   var world := SceneWorld.open(file)   # a journey's file (SceneJourneys); "" keeps nothing (tests, --say, --shots)
##   answer = world.back_to(answer, where_before); world.after(text, answer, state)
##   world.keep_expected(scene_answer_with_what_was_expected)

const Language = preload("res://scripts/narration/language.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## How many places' ways back the storyteller's told, and how many ways in each (the nearest).
const WAYS_BACK := 6
## The way ridden is kept on the map a point every this many metres.
const TRAIL_EVERY := 10.0
## How many narrations are kept, for the story list and the storyteller's recent words.
const STORY_KEPT := 20
## Carrying on, the place stopped at is drawn at the end of this much of the way in, in metres.
const SET_OFF_M := 20.0
## An expected thing on the last stretch this near its end (m) is at the place: kept round its end.
const AT_PLACE_M := 70.0

## {"state": the storyteller's state, "places": {key: {"called", "things", "ground", "at": [x, z] on
## the map}}, "last": the last place's words, "story": the last narrations, "trail": the way ridden,
## [x, z] every TRAIL_EVERY m, for the map, "legs": the ways ridden from each place stopped at,
## [{"from": its key ('' before the first), "ways": the ways' words in order}]}.
var data := _empty()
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
				elif parsed.has(key) and world.data[key] is int and parsed[key] is float:
					world.data[key] = int(parsed[key])  # JSON's numbers come back as floats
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
	data = _empty()
	if file != "" and FileAccess.file_exists(file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	remove_book(file)
	RunLog.write("world_forgotten", {"file": file})


## Where a journey's storybook is kept (scene_storybook.gd): beside its file.
static func book_of(journey: String) -> String:
	return journey.get_basename() + "_book"


## A journey's storybook gone with it (deleted, or begun again).
static func remove_book(journey: String) -> void:
	var dir := book_of(journey)
	if journey == "" or not DirAccess.dir_exists_absolute(dir):
		return
	for entry in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(entry)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


static func _empty() -> Dictionary:
	return {"state": {}, "places": {}, "last": "", "story": [], "trail": [], "legs": [], "narrations": 0}  # list-check: not content (the kept file's field names)


## The places been to, in the storyteller's words.
func been() -> Array:
	return data["places"].values().map(func(p): return str(p["called"]))


## The places been to as the storyteller's told them (Language.prompt's "been"): each one's words
## and its way back, the ways ridden since leaving it, the other way round ([] where they are now).
func been_told() -> Array:
	var told := []
	for key in data["places"]:
		told.append({"called": str(data["places"][key]["called"]), "back": ways_back(key)})
	return told


## The ways ridden since last leaving the place, nearest first (the way back to it), each once in a row.
func ways_back(key: String) -> Array:
	var since := -1
	for k in data["legs"].size():
		if str(data["legs"][k].get("from", "")) == key:
			since = k
	var ways := []
	for k in range(maxi(since, 0), data["legs"].size()) if since >= 0 else []:
		for way in data["legs"][k].get("ways", []):
			if ways.is_empty() or ways[-1] != way:
				ways.append(way)
	ways.reverse()
	return ways.slice(0, WAYS_BACK)


## The place's own name (asked on its own, scene_place_names.gd): it's called that from now on, in
## the world, on the map and to the storyteller, its old words kept as "was". Nothing changes if the
## name's empty, the same, or another place's; either way it's been named. The old words, or "".
func rename(key: String, name: String) -> String:
	var kept: Dictionary = data["places"].get(key, {})
	if kept.is_empty():
		return ""
	kept["named"] = true
	var new_key := key_of(name)
	if name.strip_edges() == "" or new_key == key or data["places"].has(new_key):
		save()
		return ""
	var was := str(kept["called"])
	kept["called"] = name.strip_edges()
	kept["was"] = was
	data["places"].erase(key)
	data["places"][new_key] = kept
	for leg in data["legs"]:
		if str(leg.get("from", "")) == key:
			leg["from"] = new_key
	if str(data["last"]) == was:
		data["last"] = kept["called"]
	RunLog.write("place_named", {"was": was, "name": kept["called"]})
	save()
	return was


## Where the traveller is now, on the map (x, z): a point on the trail every TRAIL_EVERY m; the place
## they've stopped at, if it has no spot yet, gets this one.
func mark(at: Vector2, stopped: bool) -> void:
	var trail: Array = data["trail"]
	if trail.is_empty() or Vector2(trail[-1][0], trail[-1][1]).distance_to(at) >= TRAIL_EVERY:
		trail.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1)])
	var last := place(str(data["last"]))
	if stopped and not last.is_empty() and not last.has("at"):
		last["at"] = [snappedf(at.x, 0.1), snappedf(at.y, 0.1)]
		save()


## What's kept of a place (its things and ground), {} if it isn't one.
func place(words: String) -> Dictionary:
	return data["places"].get(key_of(words), {})


## What's kept of a place by its words now, or by the words it had before it was named; {} if neither.
func called_or_was(words: String) -> Dictionary:
	var kept := place(words)
	if kept.is_empty() and key_of(words) != "":
		for each in data["places"].values():
			if key_of(str(each.get("was", ""))) == key_of(words):
				return each
	return kept


static func key_of(words: String) -> String:
	return words.strip_edges().to_lower().trim_prefix("the ")


## After each answer: the state and the story kept, and a place stopped at kept with what's round it
## (merged by id with what was kept there before).
func after(text: String, answer: Dictionary, state: Dictionary) -> void:
	data["state"] = state.duplicate(true)
	data["story"].append(text)
	data["narrations"] = int(data["narrations"]) + 1  # every one, for the storybook (the story keeps the last few)
	data["story"] = data["story"].slice(-STORY_KEPT)
	if data["legs"].is_empty():
		data["legs"].append({"from": key_of(str(data["last"])) if str(data["last"]) != "" else "", "ways": []})
	for stretch in answer.get("stretches", []) if answer.get("stretches", []) is Array else []:
		var way := str(stretch.get("way", {}).get("what", "")).strip_edges() if stretch is Dictionary and stretch.get("way", {}) is Dictionary else ""
		var ways: Array = data["legs"][-1]["ways"]
		if way != "" and (ways.is_empty() or ways[-1] != way):
			ways.append(way)
	var called := str(answer.get("place", "")).strip_edges()
	if Language.stops(answer) and called != "":
		var key := key_of(called)
		var kept: Dictionary = data["places"].get(key, {"called": called, "things": [], "ground": [], "said": text})
		var round_it := around(answer)
		for thing in round_it["things"]:
			var id := str(thing.get("id", ""))
			kept["things"] = kept["things"].filter(func(t): return id == "" or str(t.get("id", "")) != id)
			kept["things"].append(thing)
		if not round_it["ground"].is_empty():
			kept["ground"] = round_it["ground"]
		data["places"][key] = kept
		data["last"] = str(kept["called"])
		data["legs"].append({"from": key, "ways": []})
	save()


## What the expected question added to a scene that stops at a place, kept with the place: its things
## round the end (on the last stretch, near its end, kept round the end too), its ground with what's
## scattered on it, and what was added (so the question isn't asked there again on a reopen). The
## place found by its name now or the words it had before it was named (the answer was read before:
## Russell, 22 Dec, what Hartshorn had was lost when it became Hartley's).
func keep_expected(answer: Dictionary) -> void:
	var kept := called_or_was(str(answer.get("place", "")))
	if not Language.stops(answer) or kept.is_empty() or not answer.get("expected", null) is Dictionary:
		return
	var stretches: Array = answer.get("stretches", []) if answer.get("stretches", []) is Array else []
	var last := stretches.size() - 1
	var added: Array = answer["expected"].get("things", [])
	for thing in answer.get("things", []) if answer.get("things", []) is Array else []:
		var at: Dictionary = thing.get("at", {}) if thing is Dictionary and thing.get("at", {}) is Dictionary else {}
		var on := int(at.get("stretch", -1)) if at.get("stretch", -1) is float or at.get("stretch", -1) is int else -1
		var near_end := on == last and last >= 0 and float(stretches[last].get("length_m", 0.0)) - float(at.get("along_m", 0.0)) <= AT_PLACE_M
		if not added.has(str(thing.get("what", ""))) or not (on == -1 or near_end):
			continue
		var kept_thing: Dictionary = thing.duplicate(true)
		kept_thing["at"]["stretch"] = -1
		var id := str(kept_thing.get("id", ""))
		kept["things"] = kept["things"].filter(func(t): return str(t.get("what", "")) != str(kept_thing.get("what", "")) and (id == "" or str(t.get("id", "")) != id))
		kept["things"].append(kept_thing)
	var ground: Array = around(answer)["ground"]
	if not ground.is_empty():
		kept["ground"] = ground
	kept["expected"] = answer["expected"].duplicate(true)
	RunLog.write("expected_kept", {"place": kept["called"], "things": kept["things"].size()})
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


## Carrying on: the first scene is the place last stopped at, stopped there, the traveller already
## at its end (SceneRide.be_there): its kept things and ground (the answer's if it kept none) at the
## end of a short stretch of the answer's own way in, with the answer's light and reading. The answer
## as it was if there's no place, or it kept nothing.
func stay_at(answer: Dictionary) -> Dictionary:
	var kept := place(str(data.get("last", "")))
	if kept.is_empty() or kept["things"].is_empty():
		return answer
	var stretches: Array = answer.get("stretches", []) if answer.get("stretches", []) is Array else []
	var first: Dictionary = stretches[0].duplicate(true) if not stretches.is_empty() and stretches[0] is Dictionary else {}
	first.merge({"way_width_m": 4.0}, false)
	first.merge({"length_m": SET_OFF_M, "turn_deg": 0.0, "climb_m": 0.0}, true)
	first.erase("hides_what_follows")
	var ground: Array = kept["ground"] if not kept["ground"].is_empty() else answer.get("ground", [])
	RunLog.write("stay_at", {"place": kept["called"], "things": kept["things"].size()})
	var out := answer.duplicate(true)
	out.merge({"ends": Language.STOPPED, "place": kept["called"], "stretches": [first], "ground": ground.duplicate(true),
		"things": kept["things"].duplicate(true), "particles": [], "only_mentioned": []}, true)
	if kept.has("expected"):
		out["expected"] = kept["expected"].duplicate(true)  # asked here before: drawn with the rest, not asked again
	return out


## Going back: an answer that stops at a kept place, by its name, coming from somewhere else
## (where_before), has the place's kept things round its end beside its
## own (those it drew again, by id, as it drew them now), and the kept ground if it gave none there
## ("back_to": the place's words). Any other answer comes back as it was.
func back_to(answer: Dictionary, where_before: String) -> Dictionary:
	var called := str(answer.get("place", "")).strip_edges()
	if not Language.stops(answer) or called == "" or key_of(called) == key_of(where_before):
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
