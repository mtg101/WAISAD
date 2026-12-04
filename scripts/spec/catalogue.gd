extends RefCounted
## The asset catalogue (assets/catalogue.json): every asset the world can be built from, with
## what kind of thing it is, a description (for the LLM and for embeddings) and which place
## types it suits. The spec schema's asset IDs come from here, so the LLM can't invent any.

const PATH := "res://assets/catalogue.json"
const KINDS := ["building", "ground", "structure", "prop", "foliage"]


## The catalogue at path, parsed; {} if it can't be read.
static func load_from(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Every asset ID, in catalogue order.
static func ids(catalogue: Dictionary) -> Array:
	return catalogue.get("assets", []).map(func(a): return str(a.get("id", "")))


## The asset with this ID, or {}.
static func find(catalogue: Dictionary, id: String) -> Dictionary:
	for asset in catalogue.get("assets", []):
		if str(asset.get("id", "")) == id:
			return asset
	return {}


## What's wrong with the catalogue itself, in plain words; [] if nothing.
static func problems(catalogue: Dictionary) -> Array:
	var out := []
	var place_types: Array = catalogue.get("place_types", [])
	if place_types.is_empty():
		out.append("no place_types")
	var assets: Array = catalogue.get("assets", [])
	if assets.is_empty():
		out.append("no assets")
	var seen := {}
	for asset in assets:
		var id := str(asset.get("id", ""))
		if id == "" or not id.is_valid_ascii_identifier() or id != id.to_lower():
			out.append("bad asset id '%s' (lower_case_with_underscores)" % id)
		if seen.has(id):
			out.append("duplicate asset id '%s'" % id)
		seen[id] = true
		if not KINDS.has(str(asset.get("kind", ""))):
			out.append("%s: unknown kind '%s'" % [id, asset.get("kind", "")])
		if str(asset.get("description", "")).strip_edges() == "":
			out.append("%s: no description" % id)
		var suits: Array = asset.get("suits", [])
		if suits.is_empty():
			out.append("%s: suits no place type" % id)
		for place_type in suits:
			if not place_types.has(place_type):
				out.append("%s: suits unknown place type '%s'" % [id, place_type])
	return out
