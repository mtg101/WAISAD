extends RefCounted
## Things a place's narration named that the kit has nothing for ("a ruined tower", "a scarecrow",
## M9) get a stand-in in the spec, so they're laid out and built: a kit piece of about the right
## size, which the model's shape of the thing replaces once it's made (made_shapes.gd). Before
## this they weren't built at all. The size comes from what kind of thing the words say it is,
## never from the nearest kit piece in meaning (a lighthouse isn't a lantern's size).
##
## The storyteller also swaps quietly: it names a feature for what was said ("gallows",
## "tortoise") but builds it as any kit piece (a rock), so the checks are happy. swapped() finds
## those (the feature's words aren't its piece's words) and stands in for them too, so they're
## designed (M11): a rough thing of the right kind beats the nearest piece of something else.
##
##   StandIns.add(result["spec"], result["substitutions"])   # after a narration's judged
##   StandIns.swapped(result["spec"], catalogue, result["substitutions"])

const Workshop = preload("res://scripts/mesh/workshop.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")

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


## Turns each feature of a place whose words aren't its piece's (a "gallows" built as a rock, a
## "dragon" as a campfire) into a stand-in of its size, adding a substitution for it ("how":
## "swapped", with what it "was"), so it's designed. Ground, plants and things already stood in
## for are left; at most MOST stand-ins in all. Returns the features changed.
static func swapped(spec: Dictionary, catalogue: Dictionary, substitutions: Array) -> Array:
	var place = spec.get("place", null)
	if not (place is Dictionary):
		return []
	var index := Coverage.word_index(catalogue)
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = str(asset.get("kind", ""))
	var stood := substitutions.filter(func(sub): return sub.get("stand_in", false)).size()
	var changed := []
	for feature in place.get("features", []):
		var was := str(feature.get("asset", ""))
		if stood >= MOST or STAND_IN.values().has(was) or kinds.get(was, "") == "ground" or _plant(was):
			continue
		var words := Workshop.worth(str(feature.get("id", "")).replace("_", " ").rstrip("0123456789 "))
		if words == "" or Coverage.words(words).any(func(w): return index.get(w, []).has(was)):
			continue
		feature["asset"] = STAND_IN[size_of(words)]
		substitutions.append({"asked": words, "used": feature["asset"], "how": "swapped", "was": was, "stand_in": true})
		stood += 1
		changed.append(feature)
		RunLog.write("stand_in", {"id": feature["id"], "asset": feature["asset"], "was": was})
	return changed


## A kit plant (trees, bushes, flowers): a yew built as an oak is near enough.
static func _plant(asset: String) -> bool:
	return asset.begins_with("tree_") or asset in ["bush", "flowers"]
