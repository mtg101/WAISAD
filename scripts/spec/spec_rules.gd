extends RefCounted
# gdlint: disable=max-line-length
## The rules a spec must keep that the schema can't say: an arrival has a place, one implied
## detail and a twist; a journey has its route; relations point at real things. In M0 these are
## reported (the console shows them); M1 repairs what it can.

const SpecSchema = preload("res://scripts/spec/spec_schema.gd")


## Words for a whole place, not a part of one: at a hamlet, going to "the monastery" leaves it, but
## going to "the chapel" doesn't (NarrationService.elsewhere).
const WHOLE_PLACES := ["inn", "tavern", "village", "hamlet", "town", "city", "port", "harbour", "harbor", "station", "castle",
	"monastery", "abbey", "priory", "fortress", "fort", "lighthouse"]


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
