extends RefCounted
# gdlint: disable=max-line-length
## Mends what's mechanical in a schema-valid spec before it's checked, rather than spending a
## retry on it:
## - features that are people ("innkeeper") or parts of a building ("porch") are taken out, and
##   anything pointing at them points at the first feature instead;
## - an arrival with no implied feature gets one: the first feature nothing in the narration names
##   (the model often adds the stables unasked but doesn't say so).
## Returns what it did, as notes for the log ([] if nothing).

const Coverage = preload("res://scripts/spec/coverage.gd")


static func repair(narration: String, spec: Dictionary, catalogue: Dictionary) -> Array:
	var notes := []
	var place = spec.get("place", null)
	if str(spec.get("kind", "")) != "arrive" or not (place is Dictionary) or not (place.get("features", null) is Array):
		return notes
	var features: Array = place["features"]
	var removed := {}
	for feature in features.duplicate():
		var id := str(feature.get("id", ""))
		var what := Coverage.not_a_thing(id)
		if what != "" and features.size() > 1:
			features.erase(feature)
			removed[id] = true
			notes.append("took out feature '%s' (a %s, not a thing to build)" % [id, what])
	if not removed.is_empty():
		var first := str(features[0].get("id", ""))
		for feature in features:
			for relation in feature.get("relations", []):
				if removed.has(str(relation.get("target", ""))):
					relation["target"] = first if str(feature.get("id", "")) != first else "road"
		for prop in place.get("props", []):
			if removed.has(str(prop.get("near", ""))):
				prop["near"] = first
	if not features.any(func(f): return f.get("implied", false) == true):
		var named := {}
		for mention in Coverage.mentioned(narration, catalogue):
			for asset in mention["assets"]:
				named[asset] = true
		for feature in features:
			if not named.has(str(feature.get("asset", ""))):
				feature["implied"] = true
				notes.append("marked '%s' as the implied feature (nothing in the narration names it)" % feature.get("id", ""))
				break
	return notes
