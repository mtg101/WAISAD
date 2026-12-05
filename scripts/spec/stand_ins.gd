extends RefCounted
## Things a place's narration named that the kit has nothing for ("a ruined tower", "a scarecrow",
## M9) get a stand-in in the spec, so they're laid out and built: a kit piece of about the right
## size, which the model's shape of the thing replaces once it's made (made_shapes.gd). Before
## this they weren't built at all. The size comes from what kind of thing the words say it is,
## never from the nearest kit piece in meaning (a lighthouse isn't a lantern's size).
##
##   StandIns.add(result["spec"], result["substitutions"])   # after a narration's judged

const Workshop = preload("res://scripts/mesh/workshop.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## The kit piece standing in for each size of thing.
const STAND_IN := {"building": "building_hut", "structure": "well", "prop": "crate"}
## Words for things a building's size (and anything ending "house" or "hall").
const BUILDING_WORDS := ["tower", "castle", "manor", "keep", "fort", "fortress", "abbey", "priory", "cathedral", "monastery",
	"palace", "temple", "lighthouse", "windmill", "warehouse", "smithy", "forge", "bakery", "granary", "ruin", "ruins"]
## Words for things a structure's size: bigger than you'd carry, smaller than a house.
const STRUCTURE_WORDS := ["arch", "archway", "gate", "gateway", "gallows", "monument", "obelisk", "cross", "stone", "pillar",
	"column", "fountain", "tomb", "cairn", "dovecote", "pump", "trough", "maypole", "beacon", "stile", "pavilion",
	"gazebo", "bandstand", "scaffold", "crane", "menhir", "dolmen", "memorial", "tent", "windpump", "haystack", "hayrick"]
## The most stand-ins one narration adds (as many as get shapes: Workshop.MOST_A_NARRATION).
const MOST := 3


## How big a thing its words say it is: "building", "structure" or "prop".
static func size_of(words: String) -> String:
	var last := words.get_slice(" ", words.get_slice_count(" ") - 1)
	if BUILDING_WORDS.has(last) or last.ends_with("house") or last.ends_with("hall"):
		return "building"
	if STRUCTURE_WORDS.has(last):
		return "structure"
	return "prop"


## Adds a feature for each thing a place spec's substitutions built as nothing (if it's worth a
## shape), and marks the substitution as stood in for. Journeys are left alone. Returns the
## features added.
static func add(spec: Dictionary, substitutions: Array) -> Array:
	var place = spec.get("place", null)
	if not (place is Dictionary):
		return []
	var features: Array = place.get("features", [])
	var ids := features.map(func(f): return str(f.get("id", "")))
	var added := []
	for sub in substitutions:
		if added.size() >= MOST or str(sub.get("used", "")) != "nothing":
			continue
		var words := Workshop.worth(str(sub.get("asked", "")))
		var id := words.replace(" ", "_")
		if words == "" or ids.has(id):
			continue
		var feature := {"id": id, "asset": STAND_IN[size_of(words)], "implied": false, "relations": []}
		features.append(feature)
		ids.append(id)
		sub["used"] = feature["asset"]
		sub["stand_in"] = true
		added.append(feature)
		RunLog.write("stand_in", {"id": id, "asset": feature["asset"]})
	return added
