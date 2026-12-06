extends RefCounted
# gdlint: disable=max-line-length
## Canon: everywhere the traveller has been, saved, so the world is the same when they come back to
## it (after quitting, too). Kept as one JSON file:
##   seed: the world's seed;
##   state: the time of day, weather and way of travelling when last saved;
##   places: [{id, type, narration (the words that made it), spec (its place, as built), twist,
##            seed (its layout's), embedding (of its description, for finding it again)}];
##   visits: [{place, route}]: each arrival in order, with the way narrated on the way there
##           (segments as the spec gives them, with their mode: {feature, scenery, passing, mode});
##   road: the road narrated since the last arrival.
## A place is rebuilt from its spec and seed: the layout's the same, so the place is.
##
##   var store := WorldStore.open("user://world.json", 1)   # loads it if it's there
##   store.add_road(segments); var place := store.add_place(spec, narration, seed); store.visit(place["id"])

const SeededRng = preload("res://scripts/util/seeded_rng.gd")

const VERSION := 1
## The most narrated segments a way back is made of (the nearest ones each end are kept).
const ROUTE_MOST := 8
const NEAR_END := 4

## Where it's saved ("": nowhere, kept in memory: tests, and scripted runs).
var path := ""
var data := {}


## The world saved at path, or a new one with this seed if there's none (or it can't be read).
static func open(at: String, new_seed: int) -> RefCounted:
	var store: RefCounted = load("res://scripts/world/world_store.gd").new()
	store.path = at
	store.data = {"version": VERSION, "seed": new_seed, "state": {}, "places": [], "visits": [], "road": []}
	if at != "" and FileAccess.file_exists(at):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(at))
		if parsed is Dictionary and int(parsed.get("version", 0)) == VERSION:
			store.data.merge(parsed, true)
	return store


func save() -> void:
	if path == "":
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, " ", false))


func world_seed() -> int:
	return int(data["seed"])


func places() -> Array:
	return data["places"]


func place(id: String) -> Dictionary:
	for each in data["places"]:
		if each["id"] == id:
			return each
	return {}


## Whether anything's been made yet (a world to carry on, rather than a new one).
func is_new() -> bool:
	return data["places"].is_empty() and data["road"].is_empty()


## The place last arrived at ({} if none).
func last_place() -> Dictionary:
	if data["visits"].is_empty():
		return {}
	return place(str(data["visits"][-1]["place"]))


## The seed the next new place is laid out with: its own, so two inns aren't the same inn.
func next_seed() -> int:
	return SeededRng.seed_for(world_seed(), "place/%d" % data["places"].size())


func set_state(state: Dictionary) -> void:
	data["state"] = state.duplicate()
	save()


## The way narrated on the journey, by `mode` (or each segment's own): it's the route to
## wherever comes next.
func add_road(segments: Array, mode := "") -> void:
	for segment in segments:
		data["road"].append({"feature": str(segment.get("feature", "")), "scenery": segment.get("scenery", []).duplicate(), "passing": segment.get("passing", []).duplicate(), "mode": str(segment.get("mode", mode if mode != "" else "road"))})
	save()


## A new place, now canon. Its description is what's embedded to find it again.
func add_place(spec: Dictionary, narration: String, place_seed: int) -> Dictionary:
	var made := {
		"id": "place_%d" % (data["places"].size() + 1),
		"type": str(spec["place"].get("type", "")),
		"narration": narration,
		"spec": spec["place"].duplicate(true),
		"twist": str(spec.get("twist", "")),
		"seed": place_seed,
		"embedding": [],
	}
	data["places"].append(made)
	save()
	return made


## A thing added to a place that's already canon (M10: "go to the forge", where there wasn't one),
## pinned where it was put ({"at", "turn"}), so it's there, in the same spot, when you come back.
func add_feature(id: String, feature: Dictionary) -> void:
	var found := place(id)
	if found.is_empty():
		return
	found["spec"]["features"].append(feature.duplicate(true))
	save()


func set_embedding(id: String, vector: PackedFloat32Array) -> void:
	var found := place(id)
	if not found.is_empty():
		found["embedding"] = Array(vector)
		save()


## Arrived at a place: the road narrated since the last one is the route there.
func visit(id: String) -> void:
	data["visits"].append({"place": id, "route": data["road"]})
	data["road"] = []
	save()


## The way back to a place: the road narrated since the traveller was last there, in reverse
## ([] if they've never been, or nothing was narrated on the way).
func route_back(id: String) -> Array:
	var visits: Array = data["visits"]
	var last := -1
	for i in visits.size():
		if visits[i]["place"] == id:
			last = i
	if last < 0:
		return []
	var since := []
	for i in range(last + 1, visits.size()):
		since.append_array(visits[i]["route"])
	since.append_array(data["road"])
	since.reverse()
	if since.size() > ROUTE_MOST:
		since = since.slice(0, ROUTE_MOST - NEAR_END) + since.slice(since.size() - NEAR_END)
	return since.map(func(s): return s.duplicate(true))


## What a place is, in words, for its embedding: its type, what's there, and what was said.
static func description(made: Dictionary) -> String:
	var things := []
	for feature in made["spec"].get("features", []):
		things.append(str(feature.get("id", "")).replace("_", " "))
	return "%s with %s. %s" % [str(made["type"]).replace("_", " "), ", ".join(PackedStringArray(things)), made["narration"]]


## A place's name in a sentence: its first building, if it isn't a hamlet ("the inn" by a river,
## "the hut" in a clearing), or its type ("the hamlet", "the river crossing").
static func name_of(made: Dictionary) -> String:
	var type := str(made.get("type", "place"))
	if type != "hamlet":
		for feature in made.get("spec", {}).get("features", []):
			if str(feature.get("asset", "")).begins_with("building_"):
				return "the " + str(feature.get("id", "")).replace("_", " ")
	return "the " + type.replace("_", " ")
