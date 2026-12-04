extends RefCounted
## Narration in, spec out: builds the prompt, asks the backend, parses and checks the reply
## (schema, then the rules), retries once with the problems if the reply doesn't fit, and logs it
## all to the run log.
##
##   var service := NarrationService.new(backend)
##   var result := await service.narrate("The road winds down to a river.", state)

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## Tries in all: a reply that isn't JSON or doesn't fit the schema is asked for again, once.
const ATTEMPTS := 2

var backend: Node
var catalogue: Dictionary
var schema: Dictionary


func _init(with_backend: Node, with_catalogue: Dictionary = {}) -> void:
	backend = with_backend
	catalogue = with_catalogue if not with_catalogue.is_empty() else Catalogue.load_from()
	schema = SpecSchema.build(catalogue)


## The spec for this narration.
## state: the world now ({"time_of_day", "weather", "travel_mode"}).
## Returns {"ok": a spec that fits the schema, "spec", "raw" (the last reply), "error",
## "schema_problems", "rule_problems", "attempts", "ms" (all attempts), "backend"}.
func narrate(narration: String, state: Dictionary) -> Dictionary:
	var chat := Prompts.messages(narration, state, catalogue)
	var result := {"ok": false, "spec": {}, "raw": "", "error": "", "schema_problems": [], "rule_problems": [],
		"attempts": 0, "ms": 0, "backend": backend.describe()}
	for attempt in ATTEMPTS:
		result["attempts"] = attempt + 1
		var reply: Dictionary = await backend.ask_json(chat, schema)
		result["ms"] += int(reply.get("ms", 0))
		result["raw"] = str(reply.get("text", ""))
		if not reply.get("ok", false):
			result["error"] = str(reply.get("error", "the backend failed"))
			continue
		var parsed = JSON.parse_string(result["raw"])
		if not (parsed is Dictionary):
			result["error"] = "The reply wasn't a JSON object."
			chat = _with_feedback(chat, result["raw"], ["the reply must be a single JSON object"])
			continue
		result["spec"] = parsed
		result["schema_problems"] = SchemaCheck.problems(parsed, schema)
		if not result["schema_problems"].is_empty():
			result["error"] = "The reply didn't fit the schema."
			chat = _with_feedback(chat, result["raw"], result["schema_problems"])
			continue
		result["ok"] = true
		result["error"] = ""
		result["rule_problems"] = SpecRules.problems(parsed)
		break
	RunLog.write("narration", {
		"narration": narration,
		"state": state,
		"backend": result["backend"],
		"ok": result["ok"],
		"error": result["error"],
		"attempts": result["attempts"],
		"ms": result["ms"],
		"raw": result["raw"],
		"spec": result["spec"],
		"schema_problems": result["schema_problems"],
		"rule_problems": result["rule_problems"],
	})
	return result


## The world after this spec: its time of day, weather and way of travelling.
static func state_after(state: Dictionary, spec: Dictionary) -> Dictionary:
	var next := state.duplicate()
	if spec.get("time_of_day", null) is Dictionary:
		next["time_of_day"] = str(spec["time_of_day"].get("to", state.get("time_of_day", "day")))
	if spec.get("weather", null) is Dictionary:
		next["weather"] = str(spec["weather"].get("to", state.get("weather", "clear")))
	if str(spec.get("kind", "")) == "travel" and spec.get("travel", null) is Dictionary:
		next["travel_mode"] = str(spec["travel"].get("mode", ""))
	elif str(spec.get("kind", "")) == "arrive":
		next["travel_mode"] = ""
	return next


static func _with_feedback(chat: Array, reply: String, problems: Array) -> Array:
	var shown := PackedStringArray(problems.slice(0, 8))
	return chat + [
		{"role": "assistant", "content": reply},
		{"role": "user", "content": "That reply had problems:\n- %s\nReply again with the corrected JSON only." % "\n- ".join(shown)},
	]
