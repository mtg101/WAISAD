extends RefCounted
## The kit matched by meaning (M9): a word the catalogue's lists don't know ("hovel", "wharf") is
## matched to the nearest entry by the embedding model, each entry embedded as its list of words
## (better than its description: tools/meaning_try.py). Only a close match counts as the entry
## (SURE); the rest are "nothing in the kit", kept with their nearest entry for the logs. Each word
## is looked up once a session; the entries are embedded once.
##
##   var meaning := KitMeaning.new(backend, catalogue)
##   var meanings := await meaning.meanings(["hovel", "lighthouse"])
##   # {"hovel": {"asset": "building_hut", "closeness": 0.55, "sure": true}, "lighthouse": {..., "sure": false}}
##
## Coverage.check() takes the result, so a sure word counts as the entry's own.

const RunLog = preload("res://scripts/util/run_log.gd")

## How close a word must be to count as the entry. Set on tests/data/meaning_words.json: at 0.52
## the matches above it are fair (a hovel the hut, a wharf the jetty, a woodshed the hut), and a
## lighthouse (0.51, the lantern) falls below: a wrong piece looks worse than a made shape.
const SURE := 0.52

var backend: Node
var catalogue: Dictionary
## [{"asset", "vector"}], once embedded.
var _entries := []
## {word: {"asset", "closeness", "sure"}}, every word looked up so far.
var _known := {}


func _init(with_backend: Node, with_catalogue: Dictionary) -> void:
	backend = with_backend
	catalogue = with_catalogue


## {word: {"asset", "closeness", "sure"}} for each word that could be looked up ({} for none if
## the embedding model can't be had: then only the word lists count, as before).
func meanings(words: Array) -> Dictionary:
	var fresh := []
	for w in words:
		if not _known.has(w) and not fresh.has(w):
			fresh.append(w)
	if not fresh.is_empty() and await _ready_entries():
		# Asked as a thing is named ("a hovel"): closer to how it was set (tools/meaning_try.py),
		# and the bare word leaves a hovel (0.505) and a lighthouse (0.495) too close together.
		var vectors: Array = await backend.embed(fresh.map(func(w): return "a " + w), "query")
		if vectors.size() == fresh.size():
			for i in fresh.size():
				var found := nearest(vectors[i], _entries)
				found["sure"] = float(found["closeness"]) >= SURE
				_known[fresh[i]] = found
				RunLog.write("meaning", {"word": fresh[i], "asset": found["asset"], "closeness": found["closeness"],
					"next": found["next"], "sure": found["sure"]})
	var out := {}
	for w in words:
		if _known.has(w):
			out[w] = _known[w]
	return out


## The entry nearest a vector: {"asset", "closeness" (cosine, rounded to 3 places), "next" (the
## runner-up's asset)}.
static func nearest(vector: PackedFloat32Array, entries: Array) -> Dictionary:
	var best := {"asset": "", "closeness": -1.0, "next": ""}
	var second := -1.0
	for entry in entries:
		var closeness := cosine(vector, entry["vector"])
		if closeness > float(best["closeness"]):
			second = float(best["closeness"])
			best["next"] = best["asset"]
			best["asset"] = entry["asset"]
			best["closeness"] = closeness
		elif closeness > second:
			second = closeness
			best["next"] = entry["asset"]
	best["closeness"] = snappedf(float(best["closeness"]), 0.001)
	return best


static func cosine(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var dot := 0.0
	var aa := 0.0
	var bb := 0.0
	for i in mini(a.size(), b.size()):
		dot += a[i] * b[i]
		aa += a[i] * a[i]
		bb += b[i] * b[i]
	return dot / sqrt(aa * bb) if aa > 0.0 and bb > 0.0 else 0.0


## Each entry as the embedding model reads it: its words, comma-separated.
static func entry_texts(with_catalogue: Dictionary) -> Array:
	var out := []
	for asset in with_catalogue.get("assets", []):
		out.append({"asset": str(asset["id"]), "text": ", ".join(PackedStringArray(asset.get("words", [])))})
	return out


func _ready_entries() -> bool:
	if not _entries.is_empty():
		return true
	var texts := entry_texts(catalogue)
	var vectors: Array = await backend.embed(texts.map(func(t): return t["text"]), "document")
	if vectors.size() != texts.size():
		return false
	for i in texts.size():
		_entries.append({"asset": texts[i]["asset"], "vector": vectors[i]})
	return true
