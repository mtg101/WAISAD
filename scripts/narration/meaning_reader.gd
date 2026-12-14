extends RefCounted
## The meaning reader (plan: "Two readers checking each other"): a second opinion on the hard
## question, what the narration makes happen, that works nothing like the storyteller. embeddinggemma
## turns where the traveller is and what was said into numbers for their meaning, and a small
## classifier trained on narrations Claude labelled blind (tools/meaning_reader.py, saved to
## data/meaning_reader.json) says the movement from them: a sum, in milliseconds, with no room on
## the card. Everything it knows is in the file: its movements, which of them end stopped, how its
## texts were asked (embeddinggemma's prefix) and its numbers.

const PATH := "res://data/meaning_reader.json"

var moves: Array = []
## {movement: true if the traveller ends it stopped at a place}.
var stops := {}
var prefix := ""
var bias := PackedFloat32Array()
## One row of numbers a movement, as long as the two meanings side by side.
var weights: Array = []


## The saved reader; null if there's none or it doesn't make sense.
static func load_from(path: String = PATH) -> RefCounted:
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("weights", null) is Array) or not (data.get("moves", null) is Array):
		return null
	var reader = new()
	reader.moves = data["moves"]
	reader.stops = data.get("stops", {})
	reader.prefix = str(data.get("prefix", ""))
	reader.bias = PackedFloat32Array(data.get("bias", []))
	for row in data["weights"]:
		reader.weights.append(PackedFloat32Array(row))
	if reader.weights.size() != reader.moves.size() or reader.bias.size() != reader.moves.size():
		return null
	return reader


## The movement two meanings (where, and what was said) add up to; "" if they don't fit the numbers.
func movement(where: PackedFloat32Array, said: PackedFloat32Array) -> String:
	var both := where + said
	var best := -INF
	var found := ""
	for i in moves.size():
		var row: PackedFloat32Array = weights[i]
		if row.size() != both.size():
			return ""
		var total := bias[i]
		for j in both.size():
			total += row[j] * both[j]
		if total > best:
			best = total
			found = str(moves[i])
	return found


## Reads a narration with the backend's embedder: {movement, stops, ms}; {} if it couldn't.
func read(backend: Node, where: String, said: String) -> Dictionary:
	var started := Time.get_ticks_msec()
	var vectors: Array = await backend.embed([prefix + where, prefix + said])
	if vectors.size() != 2:
		return {}
	var found := movement(vectors[0], vectors[1])
	if found == "":
		return {}
	return {"movement": found, "stops": bool(stops.get(found, false)), "ms": Time.get_ticks_msec() - started}


## Where the traveller is, said the way the reader's training narrations had it.
static func context(state: Dictionary) -> String:
	var where := str(state.get("where", "")).strip_edges()
	if where == "" or where == "on the way":
		where = "on the road"
	var riding := str(state.get("riding", "")).strip_edges()
	return "%s, travelling %s; it is %s, and the weather is %s." % [
		where, riding if riding != "" else "by road", state.get("time_of_day", "day"), state.get("weather", "clear")]
