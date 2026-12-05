extends RefCounted
# gdlint: disable=max-line-length
## Mends what's mechanical in a schema-valid spec before it's checked, rather than spending a
## retry on it:
## - features that are people ("innkeeper") or parts of a building ("porch") are taken out, and
##   anything pointing at them points at the first feature instead;
## - an arrival with no implied feature gets one: the first feature nothing in the narration names
##   (the model often adds the stables unasked but doesn't say so);
## - the time of day or the weather changing when the narration says nothing about it: it stays as
##   it was ("It starts to rain" took dusk to night every time, whatever the prompt said: M8).
## Returns what it did, as notes for the log ([] if nothing).

const Coverage = preload("res://scripts/spec/coverage.gd")

## Words that say something about the time of day, or the weather (matched by their stems).
const TIME_SAID := ["night", "midnight", "dark", "darkness", "nightfall", "dusk", "evening", "sunset", "sundown",
	"twilight", "gloaming", "morning", "noon", "midday", "day", "daybreak", "dawn", "afternoon", "sunrise", "sun",
	"light", "moon", "moonlight", "star", "late", "later", "early", "hour", "tonight"]
const WEATHER_SAID := ["rain", "raining", "rained", "storm", "drizzle", "shower", "downpour", "fog", "mist", "misty",
	"foggy", "haze", "clear", "cleared", "sunny", "sunshine", "sun", "cloud", "cloudy", "snow", "wet", "dry",
	"thunder", "lightning"]


static func repair(narration: String, spec: Dictionary, catalogue: Dictionary) -> Array:
	var notes := _unsaid_changes(narration, spec)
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


## Puts the time of day and the weather back as they were, if they changed and the narration
## said nothing about them.
static func _unsaid_changes(narration: String, spec: Dictionary) -> Array:
	var notes := []
	var said := Coverage.words(narration)
	for pair in [["time_of_day", TIME_SAID], ["weather", WEATHER_SAID]]:
		var change = spec.get(pair[0], null)
		if not (change is Dictionary) or str(change.get("to", "")) == str(change.get("from", "")):
			continue
		if (pair[1] as Array).any(func(w): return said.has(Coverage.stem(w))):
			continue
		notes.append("kept the %s at %s (the narration didn't change it; the model said %s)" % [str(pair[0]).replace("_", " "), change["from"], change["to"]])
		change["to"] = change["from"]
	return notes
