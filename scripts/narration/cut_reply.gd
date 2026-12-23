extends RefCounted
## A reply that ran out kept, not lost (Russell, 23 Dec): when the storyteller's reply runs past its
## tokens (a busy place: a village with two inns, two pubs, houses round a square and a statue ran
## past 3,072 tokens twice in play, and nothing was drawn), what came is kept up to its last complete
## part. The reply is cut back to the latest point where every open bracket can close and the answer
## still fits the schema, so a thing half said at the end is left out, never guessed at.
##
## What the reply never reached is kept as the scene has it: a field of one value (the light, the
## weather, what's heard) as the answer before said it; a list (more things, far off) none, nothing
## new said of it. Nothing the model said is changed (golden rules 1 and 2): this only builds what it
## did say. Kept only if most of the reply is (at least half of it): a reply cut off near its start
## isn't "most of that".

const SchemaCheck = preload("res://scripts/spec/schema_check.gd")

## The least of the reply that must be kept for it to count as caught (a share of its length).
const MOST := 0.5


## {"answer": the answer kept, or {} if none could be, "dropped": the text left out}.
static func kept(text: String, schema: Dictionary, before: Dictionary) -> Dictionary:
	var cuts := _cuts(text)
	for i in range(cuts.size() - 1, -1, -1):
		var at: int = cuts[i]["at"]
		if at < text.length() * MOST:
			break
		var parsed = JSON.parse_string(text.left(at) + str(cuts[i]["closing"]))
		if not parsed is Dictionary:
			continue
		var answer := _filled(parsed, schema, before)
		if not answer.is_empty() and SchemaCheck.problems(answer, schema).is_empty():
			return {"answer": answer, "dropped": text.substr(at)}
	return {"answer": {}, "dropped": text}


## Each point the reply can be cut at: just after a bracket that closes (an object or a list ended),
## with what closes everything still open there. {"at", "closing"}, in order.
static func _cuts(text: String) -> Array:
	var out := []
	var open: Array = []
	var quoted := false
	var escaped := false
	for i in text.length():
		var c := text[i]
		if quoted:
			if escaped:
				escaped = false
			elif c == "\\":
				escaped = true
			elif c == "\"":
				quoted = false
		elif c == "\"":
			quoted = true
		elif c == "{" or c == "[":
			open.append("}" if c == "{" else "]")
		elif (c == "}" or c == "]") and not open.is_empty():
			open.pop_back()
			if not open.is_empty():
				var closing := ""
				for j in range(open.size() - 1, -1, -1):
					closing += open[j]
				out.append({"at": i + 1, "closing": closing})
	return out


## The answer with every field it never reached: a list none, anything else as the answer before
## had it; {} if one isn't there to keep.
static func _filled(parsed: Dictionary, schema: Dictionary, before: Dictionary) -> Dictionary:
	var out := parsed.duplicate(true)
	var props: Dictionary = schema.get("properties", {})
	for key in schema.get("required", []):
		if out.has(key):
			continue
		if str(props.get(key, {}).get("type", "")) == "array":
			out[key] = []
		elif before.has(key):
			out[key] = before[key].duplicate(true) if before[key] is Dictionary or before[key] is Array else before[key]
		else:
			return {}
	return out
