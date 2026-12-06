extends RefCounted
# gdlint: disable=max-line-length
## Mends what's mechanical in a schema-valid spec before it's checked, rather than spending a
## retry on it:
## - features that are people ("innkeeper") or parts of a building ("porch") are taken out, and
##   anything pointing at them points at the first feature instead;
## - an arrival with no implied feature gets one: the first feature nothing in the narration names
##   (the model often adds the stables unasked but doesn't say so);
## - the time of day or the weather changing when the narration says nothing about it: it stays as
##   it was ("It starts to rain" took dusk to night every time, whatever the prompt said: M8);
## - things a journey passes that the narration doesn't name are taken out, unless they stand in
##   for something it does (a declared substitution): the model fills the way with the worked
##   example's things (barrels and a fence passed on a river nobody said had them: M8); what the
##   model echoes counts as said, so a word it reads as meant ("them in": an inn) stays;
## - a journey by another way than the one the narration names goes the named way ("take a train"
##   came back by river, the way the traveller was already going: M8), and a fog bank where the
##   narration says nothing of fog is a plain stretch;
## - a fork, turn or bend the narration says goes left or right goes that way, whatever side the
##   model gave it (in order: the first fork said is the first fork in the spec);
## - a narration that opens with what's just happened ("After we crossed the bridge, ...") where the
##   traveller already is (`where`: "just over a stone bridge") doesn't build it again: it's taken
##   out of what's passed, and a bridge stretch is a plain one (the prompt says so, but llama3.1:8b
##   built the bridge again 2 times in 3: M8).
## Returns what it did, as notes for the log ([] if nothing).

const Coverage = preload("res://scripts/spec/coverage.gd")
const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")

## Words that say something about the time of day, or the weather (matched by their stems).
const TIME_SAID := ["night", "midnight", "dark", "darkness", "nightfall", "dusk", "evening", "sunset", "sundown",
	"twilight", "gloaming", "morning", "noon", "midday", "day", "daybreak", "dawn", "afternoon", "sunrise", "sun",
	"light", "moon", "moonlight", "star", "late", "later", "early", "hour", "tonight"]
const FOG_SAID := ["fog", "foggy", "mist", "misty", "haze", "hazy", "murk"]
const WEATHER_SAID := ["rain", "raining", "rained", "storm", "drizzle", "shower", "downpour", "fog", "mist", "misty",
	"foggy", "haze", "clear", "cleared", "sunny", "sunshine", "sun", "cloud", "cloudy", "snow", "wet", "dry",
	"thunder", "lightning", "overcast", "grey", "gray", "gale", "stormy", "bright", "blue", "brighten", "brightens",
	"brightened", "clears", "clearing", "darken", "darkens", "darkened", "gloomy", "sunlit", "cloudless"]


static func repair(narration: String, spec: Dictionary, catalogue: Dictionary, where := "") -> Array:
	var notes := _unsaid_changes(narration, spec)
	notes.append_array(_already_there(narration, spec, catalogue, where))
	notes.append_array(_unsaid_passing(narration, spec, catalogue))
	notes.append_array(_own_ride(narration, spec, catalogue))
	notes.append_array(_named_way(narration, spec))
	notes.append_array(_said_sides(narration, spec))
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


## Takes out what a journey passes that the narration doesn't name (or a substitution doesn't use).
static func _unsaid_passing(narration: String, spec: Dictionary, catalogue: Dictionary) -> Array:
	var notes := []
	var travel = spec.get("travel", null)
	if str(spec.get("kind", "")) != "travel" or not (travel is Dictionary):
		return notes
	var named := {}
	var echoed := " ".join(PackedStringArray(spec.get("narration_echo", [])))
	for mention in Coverage.mentioned(narration + " " + echoed, catalogue):
		for asset in mention["assets"]:
			named[asset] = true
	for sub in spec.get("substitutions", []):
		named[str(sub.get("used", ""))] = true
	for segment in travel.get("segments", []):
		var passing: Array = segment.get("passing", [])
		for asset in passing.duplicate():
			if not named.has(str(asset)):
				passing.erase(asset)
				notes.append("took out '%s' passed on the way (the narration doesn't name it)" % asset)
	return notes


## Things passed that the narration only names as the traveller's own ride ("we ride our carriage
## over a bridge": the kit's carriage was put on the way) are taken out.
static func _own_ride(narration: String, spec: Dictionary, catalogue: Dictionary) -> Array:
	var notes := []
	var travel = spec.get("travel", null)
	if str(spec.get("kind", "")) != "travel" or not (travel is Dictionary):
		return notes
	var owned := Coverage.own(narration)
	var others := {}
	var ours := {}
	for mention in Coverage.mentioned(narration, catalogue):
		for asset in mention["assets"]:
			(ours if owned.has(mention["word"]) else others)[asset] = mention["word"]
	for segment in travel.get("segments", []):
		var passing: Array = segment.get("passing", [])
		for asset in passing.duplicate():
			if ours.has(asset) and not others.has(asset):
				passing.erase(asset)
				notes.append("took out '%s' passed on the way (it's the traveller's own: '%s')" % [asset, ours[asset]])
	return notes


## What the narration opens with having just happened, or names with "the" as where the traveller
## already is: not built again on this journey.
static func _already_there(narration: String, spec: Dictionary, catalogue: Dictionary, where: String) -> Array:
	var notes := []
	var travel = spec.get("travel", null)
	if where == "" or str(spec.get("kind", "")) != "travel" or not (travel is Dictionary):
		return notes
	var opening := RegEx.create_from_string("^\\s*(?:after|once|having|leaving|as we left|when we(?:'d| had)?)\\b[^,.;]*").search(narration.to_lower())
	var there := Coverage.words(where)
	var done := {}
	for mention in Coverage.mentioned(opening.get_string() if opening != null else "", catalogue):
		if there.has(mention["word"]):
			for asset in mention["assets"]:
				done[asset] = mention["word"]
	# The same one again: named with "the" where the traveller already is ("over the bridge, at its
	# midpoint"; "the bridge creaks as we go on over it" built five bridges for one: autoplay).
	var known := Coverage.definite(narration)
	for mention in Coverage.mentioned(narration, catalogue):
		if known.has(mention["word"]) and there.has(mention["word"]):
			for asset in mention["assets"]:
				done[asset] = mention["word"]
	if done.is_empty():
		return notes
	for segment in travel.get("segments", []):
		var passing: Array = segment.get("passing", [])
		for asset in passing.duplicate():
			if done.has(asset):
				passing.erase(asset)
				notes.append("took out '%s' passed on the way (the traveller is already past it: %s)" % [asset, where])
		if str(segment.get("feature", "")) == "bridge" and Coverage.BRIDGE_ASSETS.any(func(a): return done.has(a)):
			segment["feature"] = "straight"
			notes.append("made a bridge a plain stretch (the traveller is already over it: %s)" % where)
	return notes


## The side the narration gives each fork, turn or bend, on the spec's segments of that kind in
## order (a turn can be a crossroads turned at).
static func _said_sides(narration: String, spec: Dictionary) -> Array:
	var notes := []
	var travel = spec.get("travel", null)
	if str(spec.get("kind", "")) != "travel" or not (travel is Dictionary):
		return notes
	var segments: Array = travel.get("segments", [])
	var next := 0
	for way in FallbackSpec.ways_named(narration):
		var kinds: Array = ["turn", "crossroads"] if way["feature"] == "turn" else [way["feature"]]
		for i in range(next, segments.size()):
			if kinds.has(str(segments[i].get("feature", ""))):
				next = i + 1
				if way["side"] != "either" and str(segments[i].get("side", "")) != way["side"]:
					notes.append("made the %s go %s, as the narration says (the model said %s)" % [segments[i]["feature"], way["side"], segments[i].get("side", "nothing")])
					segments[i]["side"] = way["side"]
				break
	return notes


## The way of travelling the narration names, over the one the model gave; and no fog bank unless
## the narration speaks of fog.
static func _named_way(narration: String, spec: Dictionary) -> Array:
	var notes := []
	var travel = spec.get("travel", null)
	if str(spec.get("kind", "")) != "travel" or not (travel is Dictionary):
		return notes
	var named := FallbackSpec.mode_named(narration)
	if named != "" and str(travel.get("mode", "")) != named:
		notes.append("travelling by %s, as the narration says (the model said %s)" % [named, travel.get("mode", "")])
		travel["mode"] = named
	var said := Coverage.words(narration)
	if FOG_SAID.any(func(w): return said.has(Coverage.stem(w))):
		return notes
	for segment in travel.get("segments", []):
		if str(segment.get("feature", "")) == "fog_bank":
			segment["feature"] = "straight"
			notes.append("made a fog bank a plain stretch (the narration says nothing of fog)")
	return notes
