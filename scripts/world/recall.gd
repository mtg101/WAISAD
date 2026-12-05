extends RefCounted
# gdlint: disable=max-line-length
## Going back: does the narration return somewhere already made ("we went back to the inn by the
## river"), and if so, where?
##
## Two things must hold. The narration says it's a return (back, again, return, the same...), and
## it names something the place has: its type, or one of its features ("the inn", "the mill",
## "the hamlet"), not just the road. Of the places that pass, the one whose description is
## nearest the narration's meaning (embeddings) is it. So "back on the road through the woods"
## goes nowhere, and "back to the inn by the river" picks that inn over the one in the hills.

const Coverage = preload("res://scripts/spec/coverage.gd")
const Vectors = preload("res://scripts/util/vectors.gd")
const WorldStore = preload("res://scripts/world/world_store.gd")

## Words that say the traveller is going somewhere they've been.
const RETURN_WORDS := ["back", "return", "returned", "returning", "returns", "again", "revisit", "revisited", "revisiting", "familiar", "earlier", "previous"]
const RETURN_PHRASES := ["once more", "the same", "last time", "we'd stayed", "we had stayed", "where we'd been"]
## Words every place has, which don't pick one out.
const NOT_NAMING := ["road", "path", "place", "way"]


static func wants_return(narration: String) -> bool:
	var lower := narration.to_lower()
	for phrase in RETURN_PHRASES:
		if lower.contains(phrase):
			return true
	var regex := RegEx.create_from_string("[a-z']+")
	for found in regex.search_all(lower):
		if RETURN_WORDS.has(found.get_string()):
			return true
	return false


## The words that name a place: its type's and its features' (ids and the assets' words).
static func naming_words(made: Dictionary, catalogue: Dictionary) -> Dictionary:
	var out := {}
	var add := func(text: String) -> void:
		for w in Coverage.words(text.replace("_", " ")):
			if w.length() > 2 and not Coverage.GENERIC_WORDS.has(w) and not NOT_NAMING.has(w):
				out[w] = true
	add.call(str(made.get("type", "")))
	var assets := {}
	for asset in catalogue.get("assets", []):
		assets[asset["id"]] = asset
	for feature in made["spec"].get("features", []):
		add.call(str(feature.get("id", "")))
		for word in assets.get(str(feature.get("asset", "")), {}).get("words", []):
			add.call(str(word))
	return out


## The places the narration names (see naming_words), leaving out the one the traveller's at.
static func candidates(narration: String, places: Array, catalogue: Dictionary, here := "") -> Array:
	var said := {}
	for w in Coverage.words(narration):
		said[w] = true
	return places.filter(func(p): return p["id"] != here and naming_words(p, catalogue).keys().any(func(w): return said.has(w)))


## Where the narration goes back to: {"place", "score", "candidates"}, or {} if it isn't a return
## to anywhere made. Places with no embedding yet (or one from another model) are embedded now.
static func find(narration: String, store: RefCounted, backend: Node, catalogue: Dictionary, here := "") -> Dictionary:
	if not wants_return(narration):
		return {}
	var named := candidates(narration, store.places(), catalogue, here)
	if named.is_empty():
		return {}
	var query: Array = await backend.embed([narration], "query")
	if query.is_empty():
		return {"place": named[-1], "score": 0.0, "candidates": named.size()}
	var vector: PackedFloat32Array = query[0]
	var stale := named.filter(func(p): return p["embedding"].size() != vector.size())
	if not stale.is_empty():
		var fresh: Array = await backend.embed(stale.map(func(p): return WorldStore.description(p)), "document")
		for i in fresh.size():
			store.set_embedding(stale[i]["id"], fresh[i])
	var vectors := named.map(func(p): return PackedFloat32Array(p["embedding"]))
	var best := Vectors.nearest(vector, vectors)
	return {"place": named[best], "score": Vectors.cosine(vector, vectors[best]), "candidates": named.size()}
