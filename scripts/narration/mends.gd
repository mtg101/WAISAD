extends RefCounted
## What code can put right in a reply itself, instead of asking the storyteller again. A retry
## costs a second or two and is the storyteller's guess again; these are what the checks already
## know the answer to. NarrationService.check() mends a reply before counting its problems, so a
## mended first try is right first time (and keeps no lesson: nothing for the model to learn).
##
## The second night (8 Dec) showed which retries were spent on what code knew:
## - at a place, a narration that doesn't leave it was "travel" 171 times, and the retry made it a
##   visit 144 times (as_visit);
## - on the way, a kit thing named but not built (a fire by the road, a stone bridge ahead) was
##   sent back 177 times, and the retry built it only 44 (passed_on_the_way);
## - on a visit, a kit thing named besides the one gone to ("we sit by the fire on a bench") was
##   sent back 104 times, and the retry built it only 29: a visit goes to one thing (with_visit).

const Coverage = preload("res://scripts/spec/coverage.gd")


## At a place, a reply that doesn't leave it made a visit (`stays`: NarrationService.staying()
## said so): to the place's thing the narration names last ("we walk past the monk towards the
## gates": the gates), else to a new kit thing it names last, else to a new thing the reply put
## in an arrival. {} if it names nothing to go to ("we stand still, taking in the scene"): that
## one's still asked again. Keeps the reply's time, weather and words.
static func as_visit(narration: String, spec: Dictionary, place: Dictionary, catalogue: Dictionary, meanings: Dictionary = {}) -> Dictionary:
	var to := _named_there(narration, place)
	if to.is_empty():
		to = _named_new(narration, place, catalogue, meanings)
	if to.is_empty():
		to = _arrival_new(spec, place)
	if to.is_empty():
		return {}
	var out := {}
	var meant := str(spec.get("meant", "")).strip_edges()
	out["meant"] = meant if meant != "" else narration
	out["ends"] = str(spec.get("ends", ""))
	out["kind"] = "visit"
	for key in ["time_of_day", "weather"]:
		out[key] = spec.get(key, null)
	var echo = spec.get("narration_echo", [])
	out["narration_echo"] = echo if echo is Array and not echo.is_empty() else [narration]
	out["to"] = to
	out["substitutions"] = spec.get("substitutions", [])
	return out


## The place's thing named last in the narration, by the words of its id and asset.
static func _named_there(narration: String, place: Dictionary) -> Dictionary:
	var said := Coverage.words(narration)
	var best := {}
	var at := -1
	for thing in place.get("things", []):
		var id := str(thing.get("id", ""))
		for word in Coverage._thing_words(("%s %s" % [id, str(thing.get("asset", ""))]).replace("_", " ")):
			var i := said.rfind(word)
			if i > at:
				at = i
				best = {"id": id, "new": false, "asset": str(thing.get("asset", "")), "relations": []}
	return best


## A new kit thing the narration names last (not ground, and not the traveller's own ride).
static func _named_new(narration: String, place: Dictionary, catalogue: Dictionary, meanings: Dictionary) -> Dictionary:
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = str(asset.get("kind", ""))
	var own := Coverage.own(narration)
	var said := Coverage.words(narration)
	var best := {}
	var at := -1
	for mention in Coverage.mentioned(narration, catalogue, meanings):
		var word := str(mention["word"])
		var assets: Array = (mention["assets"] as Array).filter(func(a): return kinds.get(a, "") != "ground" and not Coverage.VEHICLES.has(a))
		if assets.is_empty() or own.has(word):
			continue
		var i := said.rfind(word)
		if i > at:
			at = i
			best = {"id": word, "new": true, "asset": str(assets[0]), "relations": _near_first(place)}
	return best


## A feature of the reply's arrival that isn't one of the place's things.
static func _arrival_new(spec: Dictionary, place: Dictionary) -> Dictionary:
	var arrival = spec.get("place", null)
	if not arrival is Dictionary:
		return {}
	var there: Array = place.get("things", []).map(func(t): return str(t.get("asset", "")))
	for feature in arrival.get("features", []):
		var asset := str(feature.get("asset", ""))
		if asset != "" and not there.has(asset):
			return {"id": str(feature.get("id", asset)), "new": true, "asset": asset, "relations": _near_first(place)}
	return {}


static func _near_first(place: Dictionary) -> Array:
	var things: Array = place.get("things", [])
	return [{"rel": "near", "target": str(things[0].get("id", ""))}] if not things.is_empty() else []


## On a journey, the kit things named but not built (`missing`, from the checks) put on the way:
## a bridge as a bridge in the road, anything else passed. Each goes in the stretch about as far
## along as it's said ("the road climbed past an old well" near the end). Takes what's built off
## `missing`; returns notes.
static func passed_on_the_way(narration: String, spec: Dictionary, missing: Array, catalogue: Dictionary, meanings: Dictionary = {}) -> Array:
	var travel = spec.get("travel", null)
	if str(spec.get("kind", "")) != "travel" or not travel is Dictionary or missing.is_empty():
		return []
	var segments: Array = travel.get("segments", [])
	if segments.is_empty():
		return []
	var said := Coverage.words(narration)
	var notes := []
	for mention in Coverage.mentioned(narration, catalogue, meanings):
		var word := str(mention["word"])
		var assets: Array = mention["assets"]
		if not missing.has(word) or assets.is_empty():
			continue
		var segment: Dictionary = segments[mini(segments.size() - 1, int(float(said.find(word)) / maxf(1.0, said.size()) * segments.size()))]
		if assets.any(func(a): return Coverage.BRIDGE_ASSETS.has(a)):
			segment["feature"] = "bridge"
			notes.append("a bridge in the road: named but not built")
		else:
			segment.get_or_add("passing", []).append(str(assets[0]))
			notes.append("passing %s: named but not built" % assets[0])
		missing.erase(word)
	return notes


## On a visit, the kit things named but not built besides the one gone to (`missing`): they come
## with it ("we sit on a bench by the fire", visiting the bench: the fire too), in the spec's
## "with" (code's, not the storyteller's schema), each new, near the thing visited. The game adds
## them as it adds a visit's new thing (Visits.go). Not ground, and not the traveller's own ride
## (a vehicle named with "a" is someone else's).
## Takes what's built off `missing`; returns notes.
static func with_visit(narration: String, spec: Dictionary, missing: Array, catalogue: Dictionary, meanings: Dictionary = {}) -> Array:
	var to = spec.get("to", null)
	if str(spec.get("kind", "")) != "visit" or not to is Dictionary or missing.is_empty():
		return []
	var kinds := {}
	for asset in catalogue.get("assets", []):
		kinds[asset["id"]] = str(asset.get("kind", ""))
	var own := Coverage.own(narration)
	var near := str(to.get("id", ""))
	var notes := []
	for mention in Coverage.mentioned(narration, catalogue, meanings):
		var word := str(mention["word"])
		# A vehicle that isn't the traveller's ("a small boat" by the jetty, not "the carriage": Coverage.own)
		# comes too (the fourth night: boats and a ferry at the water, asked for again).
		var assets: Array = (mention["assets"] as Array).filter(func(a): return kinds.get(a, "") != "ground")
		if not missing.has(word) or assets.is_empty() or own.has(word):
			continue
		spec.get_or_add("with", []).append({"id": word, "new": true, "asset": str(assets[0]), "relations": [{"rel": "near", "target": near}]})
		notes.append("with the visit, a %s by the %s: named but not built" % [word, near])
		missing.erase(word)
	return notes
