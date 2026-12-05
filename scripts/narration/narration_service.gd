extends RefCounted
## Narration in, spec out: builds the prompt, asks the backend, and checks the reply: the schema,
## then the rules (SpecRules), then that the world matches the words (Coverage). A reply with
## problems gets one retry with them listed, and the better of the two is kept. If neither
## attempt gives a spec that fits the schema, the spec is built from the narration's keywords
## (FallbackSpec), so the world never stalls. Words the catalogue's lists don't know are matched
## by meaning first (KitMeaning), so "a hovel" is checked as the hut. Everything is logged;
## substitutions also go to the substitution log.
##
##   var service := NarrationService.new(backend)
##   var result := await service.narrate("The road winds down to a river.", state)

## Each step, as it starts, in a few words for the player: "asking", "checking", "asking again (it
## left out the well)", "keywords" (the model failed).
signal stage(what: String, detail: String)

const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecSchema = preload("res://scripts/spec/spec_schema.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const KitMeaning = preload("res://scripts/spec/kit_meaning.gd")
const SpecRepair = preload("res://scripts/spec/spec_repair.gd")
const SubstitutionLog = preload("res://scripts/spec/substitution_log.gd")
const StandIns = preload("res://scripts/spec/stand_ins.gd")
const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## Tries in all: the first, and one retry with the problems listed.
const ATTEMPTS := 2

var backend: Node
var catalogue: Dictionary
var schema: Dictionary
var meaning: KitMeaning


func _init(with_backend: Node, with_catalogue: Dictionary = {}) -> void:
	backend = with_backend
	catalogue = with_catalogue if not with_catalogue.is_empty() else Catalogue.load_from()
	schema = SpecSchema.build(catalogue)
	meaning = KitMeaning.new(backend, catalogue)


## The spec for this narration.
## state: the world now ({"time_of_day", "weather", "travel_mode", "where" (optional)}).
## Returns {
##   "ok": a spec that fits the schema (always, unless the narration was empty),
##   "source": "llm" or "fallback" (built from keywords after the model failed),
##   "spec", "raw" (the kept reply), "error" (why the model failed, if it did),
##   "schema_problems", "rule_problems", "coverage_problems" (of the kept spec),
##   "substitutions": [{"asked", "used", "how": "declared"|"detected"}],
##   "missing": [words the player named that aren't built],
##   "repairs": [what SpecRepair mended in the kept spec],
##   "attempts", "ms" (all attempts), "backend" }.
func narrate(narration: String, state: Dictionary) -> Dictionary:
	var result := {"ok": false, "source": "llm", "spec": {}, "raw": "", "error": "", "schema_problems": [],
		"rule_problems": [], "coverage_problems": [], "substitutions": [], "missing": [],
		"repairs": [], "attempts": 0, "ms": 0, "backend": backend.describe()}
	if narration.strip_edges() == "":
		result["error"] = "Nothing was narrated."
		return result
	var chat := Prompts.messages(narration, state, catalogue)
	var best := {}
	var why := ""
	for attempt in ATTEMPTS:
		result["attempts"] = attempt + 1
		stage.emit("asking" if attempt == 0 else "asking again", why)
		RunLog.write("ask", {"attempt": attempt + 1, "backend": result["backend"], "why": why})
		var reply: Dictionary = await backend.ask_json(chat, schema)
		result["ms"] += int(reply.get("ms", 0))
		if not reply.get("ok", false):
			result["error"] = str(reply.get("error", "the backend failed"))
			why = result["error"]
			RunLog.write("reply", {"attempt": attempt + 1, "ms": int(reply.get("ms", 0)), "ok": false, "error": why})
			if best.is_empty():
				result["raw"] = str(reply.get("text", ""))
			continue
		stage.emit("checking", "")
		var meanings := await _meanings(narration, str(reply.get("text", "")))
		var judged := judge(narration, str(reply.get("text", "")), str(state.get("where", "")), meanings)
		if best.is_empty() or _worse(best, judged):
			best = judged
		var problems: Array = judged["schema_problems"] + judged["rule_problems"] + judged["coverage_problems"]
		RunLog.write("reply", {"attempt": attempt + 1, "ms": int(reply.get("ms", 0)), "ok": true, "problems": problems, "repairs": judged["repairs"]})
		if problems.is_empty():
			break
		if attempt + 1 < ATTEMPTS:
			chat = _with_feedback(chat, judged["raw"], problems)
			why = _in_brief(judged)

	if not best.is_empty():
		result.merge(best, true)
	if not result["ok"]:
		if result["error"] == "":
			result["error"] = "The reply didn't fit the schema."
		stage.emit("keywords", str(result["error"]))
		RunLog.write("keywords", {"error": result["error"]})
		var fallback := JSON.stringify(FallbackSpec.build(narration, state, catalogue), "", false)
		result.merge(judge(narration, fallback, "", await _meanings(narration, fallback)), true)
		result["source"] = "fallback"
	else:
		result["error"] = ""

	if result["ok"]:
		StandIns.add(result["spec"], result["substitutions"])
	SubstitutionLog.write(result["substitutions"], narration, "%s (%s)" % [result["backend"], result["source"]])
	RunLog.write("narration", {
		"narration": narration,
		"state": state,
		"backend": result["backend"],
		"source": result["source"],
		"ok": result["ok"],
		"error": result["error"],
		"attempts": result["attempts"],
		"ms": result["ms"],
		"raw": result["raw"],
		"spec": result["spec"],
		"schema_problems": result["schema_problems"],
		"rule_problems": result["rule_problems"],
		"coverage_problems": result["coverage_problems"],
		"substitutions": result["substitutions"],
		"missing": result["missing"],
		"repairs": result["repairs"],
	})
	return result


## A reply, checked: {"ok": fits the schema, "spec", "raw", "schema_problems", "rule_problems",
## "coverage_problems", "substitutions", "missing"}. `where`: where the traveller already is; a
## thing named there isn't missing ("after we crossed the bridge", told just over the bridge).
## `meanings`: words matched by meaning (KitMeaning.meanings()).
func judge(narration: String, raw: String, where := "", meanings: Dictionary = {}) -> Dictionary:
	var out := {"ok": false, "spec": {}, "raw": raw, "schema_problems": [], "rule_problems": [],
		"coverage_problems": [], "substitutions": [], "missing": [], "repairs": []}
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		out["schema_problems"] = ["the reply must be a single JSON object"]
		return out
	out["spec"] = parsed
	out["schema_problems"] = SchemaCheck.problems(parsed, schema)
	if not out["schema_problems"].is_empty():
		return out
	out["ok"] = true
	# The checks read the narration as the model says it was meant (misheard or mistyped words put
	# right), unless that's more a rewrite than a correction.
	var heard := meant(narration, parsed)
	out["repairs"] = SpecRepair.repair(heard, parsed, catalogue, where)
	out["rule_problems"] = SpecRules.problems(parsed) + SpecRules.narration_problems(heard, parsed)
	var found := Coverage.check(heard, parsed, catalogue, meanings)
	var there := Coverage.words(where)
	found["missing"] = found["missing"].filter(func(w): return not there.has(w))
	out["coverage_problems"] = Coverage.problems(found)
	out["substitutions"] = found["substitutions"]
	out["missing"] = found["missing"]
	return out


## The words in a reply and its narration that the word lists don't know, matched by meaning ({}
## if there are none, or the reply isn't a spec).
func _meanings(narration: String, raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	var unknown := Coverage.unknown(meant(narration, parsed), parsed, catalogue)
	if unknown.is_empty():
		return {}
	return await meaning.meanings(unknown)


## The narration as the spec says it was meant ("meant"), if it's a correction: at least half the
## narration's words still in it. Otherwise the narration as it came.
static func meant(narration: String, spec: Dictionary) -> String:
	var said := str(spec.get("meant", "")).strip_edges()
	if said == "" or said == narration.strip_edges():
		return narration
	var theirs := Coverage.words(said)
	var words := Coverage.words(narration)
	var kept := words.filter(func(w): return theirs.has(w)).size()
	return said if kept * 2 >= words.size() else narration


## The world after this spec: its time of day, weather and way of travelling, and where the
## traveller is (the spec's "ends": the next narration is told it, so "after we crossed the bridge"
## can be heard as where it left off, not a new bridge).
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
	if str(spec.get("ends", "")) != "":
		next["where"] = str(spec["ends"])
	return next


## Whether the kept reply is worse than a new one: one that fits the schema beats one that
## doesn't; then fewer problems wins.
static func _worse(kept: Dictionary, new: Dictionary) -> bool:
	if kept["ok"] != new["ok"]:
		return new["ok"]
	var count := func(r): return r["schema_problems"].size() + r["rule_problems"].size() + r["coverage_problems"].size()
	return count.call(new) < count.call(kept)


## What was wrong with a reply, in a few words for the player: "it left out the well".
static func _in_brief(judged: Dictionary) -> String:
	if not judged["missing"].is_empty():
		return "it left out " + ", ".join(PackedStringArray(judged["missing"].slice(0, 3)))
	if not judged["schema_problems"].is_empty():
		return "its answer wasn't in the right form"
	return "its answer broke a rule"


static func _with_feedback(chat: Array, reply: String, problems: Array) -> Array:
	var shown := PackedStringArray(problems.slice(0, 8))
	return chat + [
		{"role": "assistant", "content": reply},
		{"role": "user", "content": "That reply had problems:\n- %s\nReply again with the whole corrected JSON." % "\n- ".join(shown)},
	]
