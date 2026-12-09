extends RefCounted
# gdlint: disable=max-line-length
## Going to part of the place you're at (M10), for the game (game.gd): a narration the storyteller
## calls a visit ("go to the chapel") walks there; one to something the place hasn't got ("visit
## the forge", in a hamlet without one) adds it where you can't see it, keeps it in the world, and
## walks there as it rises. The storyteller's id is tried first, then a thing of the same asset
## (it said "church" for the chapel), and only then is it new. What the narration named besides
## (the spec's "with": "we sit by the fire on a bench") is added near it too.
##
##   var said := Visits.go(game, spec)   # what the status line says

const RunLog = preload("res://scripts/util/run_log.gd")

## The way the game's state tells the storyteller about the place you're at.
static func place_now(journey: Node3D) -> Dictionary:
	if journey.place_state != "arrived" or journey.place.is_empty():
		return {}
	# "called": where the arrival said it ended ("the monastery gate", built as a hamlet).
	return {"type": str(journey.place["plan"]["type"]), "things": journey.on_foot.things_here(),
		"called": str(journey.place.get("spec", {}).get("called", ""))}


static func go(game: Node, spec: Dictionary) -> String:
	var journey: Node3D = game.journey
	var to: Dictionary = spec.get("to", {})
	var things: Array = journey.on_foot.things_here()
	var id := str(to.get("id", "")).strip_edges().to_lower().replace(" ", "_")
	var asset := str(to.get("asset", ""))
	var found := ""
	for thing in things:
		if thing["id"] == id:
			found = id
	if found == "" and not to.get("new", false):
		for thing in things:
			if thing["asset"] == asset:
				found = str(thing["id"])
				break
	var words := id.replace("_", " ")
	if found != "":
		RunLog.write("visit", {"to": found, "asked": id, "new": false})
		_bring(game, spec, found)
		journey.on_foot.walk_to(found)
		return "Walking over to the %s." % found.replace("_", " ")
	var known := things.map(func(t): return t["id"])
	var feature := {"id": id, "asset": asset, "implied": false, "relations": to.get("relations", []).filter(func(r): return known.has(str(r.get("target", ""))) or ["road", "river", "path", "square", "water"].has(str(r.get("target", ""))))}
	var added: Dictionary = journey.on_foot.add_thing(feature)
	RunLog.write("visit", {"to": id, "asset": asset, "new": true, "ok": added["ok"], "problems": added.get("problems", [])})
	if not added["ok"]:
		return "There's no room here for a %s: try somewhere else." % words
	if game.here != "":
		feature["pin"] = {"at": added["placement"]["at"], "turn": added["placement"]["turn"]}
		game.store.add_feature(game.here, feature)
	_bring(game, spec, id)
	journey.on_foot.walk_to(id)
	return "Walking round to the %s." % words


## What comes with the visit (the spec's "with": Mends.with_visit), each added new near the thing
## gone to (`near`) and kept in the world, as the visit's own new thing is. One with no room is
## left out.
static func _bring(game: Node, spec: Dictionary, near: String) -> void:
	var journey: Node3D = game.journey
	for thing in spec.get("with", []):
		var id := str(thing.get("id", "")).strip_edges().to_lower().replace(" ", "_")
		if id == "" or journey.on_foot.things_here().any(func(t): return t["id"] == id):
			continue
		var feature := {"id": id, "asset": str(thing.get("asset", "")), "implied": false, "relations": [{"rel": "near", "target": near}]}
		var added: Dictionary = journey.on_foot.add_thing(feature)
		RunLog.write("visit_with", {"id": id, "asset": feature["asset"], "near": near, "ok": added["ok"], "problems": added.get("problems", [])})
		if added["ok"] and game.here != "":
			feature["pin"] = {"at": added["placement"]["at"], "turn": added["placement"]["turn"]}
			game.store.add_feature(game.here, feature)

