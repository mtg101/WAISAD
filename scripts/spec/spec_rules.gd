extends RefCounted
# gdlint: disable=max-line-length
## The rules a spec must keep that the schema can't say: an arrival has a place, one implied
## detail and a twist; a journey has its route; relations point at real things. In M0 these are
## reported (the console shows them); M1 repairs what it can.

const SpecSchema = preload("res://scripts/spec/spec_schema.gd")


## Saying the narration stops somewhere: stop at, pull into, draw up at, come to, arrive at, reach.
const STOPS_AT := "\\b(?:(?:stop(?:s|ped|ping)?|pull(?:s|ed|ing)?(?: up)?|dr[ae]ws? up|c[oa]mes?|arriv(?:e|es|ed|ing)) (?:at|in|into|to)|reach(?:es|ed)?)\\b"


## A journey whose narration says it stops somewhere: the model sometimes calls stopping at a place
## that isn't one of the place types (a farm) travel, with "ends" still on the road (M8). [] if fine.
static func narration_problems(narration: String, spec: Dictionary) -> Array:
	if str(spec.get("kind", "")) != "travel":
		return []
	var found := RegEx.create_from_string(STOPS_AT).search(narration.to_lower())
	if found == null:
		return []
	return ["the narration stops at a place ('%s'): unless it goes on past it, kind is \"arrive\", with the place (the nearest place type if it is none of them)" % found.get_string()]


## Every broken rule, in plain words; [] if none. Assumes the spec already fits the schema.
static func problems(spec: Dictionary) -> Array:
	var out := []
	match str(spec.get("kind", "")):
		"arrive":
			out.append_array(_arrival_problems(spec))
		"travel":
			if not spec.has("travel"):
				out.append("a journey needs 'travel' (its mode and segments)")
			elif (spec["travel"].get("segments", []) as Array).is_empty():
				out.append("a journey needs at least one segment")
		"visit":
			if not (spec.get("to", null) is Dictionary) or str(spec["to"].get("id", "")).strip_edges() == "":
				out.append("a visit needs 'to': where in the place the traveller goes")
	return out


static func _arrival_problems(spec: Dictionary) -> Array:
	var out := []
	if not spec.has("place"):
		return ["an arrival needs a 'place'"]
	if str(spec.get("twist", "")).strip_edges() == "":
		out.append("an arrival needs a twist: one thing the world chose, that the player didn't say")
	var place: Dictionary = spec["place"]
	var features: Array = place.get("features", [])
	if features.is_empty():
		out.append("a place needs at least one feature")
	var implied := features.filter(func(f): return bool(f.get("implied", false))).size()
	if implied == 0:
		out.append("no implied feature: add one thing the narration implies but didn't say")
	var ids := {}
	for feature in features:
		var id := str(feature.get("id", ""))
		if ids.has(id):
			out.append("two features are called '%s'" % id)
		ids[id] = true
	for feature in features:
		for relation in feature.get("relations", []):
			var target := str(relation.get("target", ""))
			if target == str(feature.get("id", "")):
				out.append("'%s' is related to itself" % target)
			elif not ids.has(target) and not SpecSchema.LANDMARKS.has(target):
				out.append("'%s' relates to '%s', which isn't a feature or one of %s" % [feature.get("id", ""), target, SpecSchema.LANDMARKS])
	for prop in place.get("props", []):
		var near := str(prop.get("near", ""))
		if not ids.has(near) and not SpecSchema.LANDMARKS.has(near):
			out.append("a %s is near '%s', which isn't a feature or one of %s" % [prop.get("asset", "prop"), near, SpecSchema.LANDMARKS])
	return out
