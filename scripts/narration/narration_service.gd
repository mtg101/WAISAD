extends RefCounted
## Narration in, spec out. On the road, the storyteller first writes the narration in the language
## (Language): its answer says whether the traveller stops, so the spec is asked for as an arrival
## or as a journey, not chosen by code reading the words (plan: the game onto the language). Then it
## builds the prompt, asks the backend, and checks the reply: the schema, then the rules
## (SpecRules), then that the world matches the words (Coverage). A reply with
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
const CutReply = preload("res://scripts/narration/cut_reply.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const Mends = preload("res://scripts/narration/mends.gd")
const KitMeaning = preload("res://scripts/spec/kit_meaning.gd")
const SpecRepair = preload("res://scripts/spec/spec_repair.gd")
const SubstitutionLog = preload("res://scripts/spec/substitution_log.gd")
const StandIns = preload("res://scripts/spec/stand_ins.gd")
const FallbackSpec = preload("res://scripts/narration/fallback_spec.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
const Language = preload("res://scripts/narration/language.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## Tries in all: the first, and one retry with the problems listed.
const ATTEMPTS := 2
## Words that leave a place (staying()): matched at a word's start.
## Words that put the traveller back on the road from a boat or a train (kept_way), as stemmed.
const ROAD_WORDS := ["ashore", "land", "landed", "disembark", "disembarked", "walk", "walked", "ride", "rode", "horse", "carriage", "coach",
	"cart", "wagon", "foot", "road", "lane", "track", "alight", "alighted"]
## Words for going by water, leaving a place (kept_way): with none, leaving goes by road.
const BOAT_WORDS := ["boat", "barge", "row", "rowed", "rowing", "oar", "oars", "paddle", "punt", "raft", "canoe", "ferry", "jetty", "quay",
	"wharf", "aboard", "deck", "cast", "drift", "drifted", "drifting", "downstream", "upstream", "sail", "sailed", "ship", "sea", "moored", "moorings"]
## Going into, over or along the land beyond a place leaves it ("into the woodlands", "down the
## hill", "up the stream", "to the coast"): the third night, very short turns at a place like these
## were told they stayed, 1 in 7 of very_short's first tries. "Down to the river" doesn't: a
## hamlet's river is its own.
const INTO_THE_LAND := ("\\b(?:into|through|across|over|onto|up|down|along|towards?|to) the "
	+ "(?:woods?|woodlands?|forest|hills?|valley|moors?|moorland|heath|coast|sea|shore|mountains?|countryside|fields|downs|wilds|stream|river|brook)\\b"
	+ "(?<!down to the river)(?<!to the river)(?<!to the stream)(?<!to the brook)")
const LEAVING := ["leave", "left", "behind", "ride on", "rode on", "riding on", "set off", "set out", "depart", "onward", "on along",
	"on down", "on up", "on through", "on the road", "road again", "travel on", "drive on", "journey on", "carry on", "carried on",
	"away", "out of", "go on", "went on", "move on", "moved on", "head off", "headed off", "continue on", "continued on", "continue along",
	"continued along", "press on", "pressed on", "continue down", "continued down", "continue up", "continued up",
	"continue through", "continued through",
	# The second night (8 Dec): each of these was told it stayed, and kept as a lesson that it did.
	"cast off", "casting off", "push off", "pushing off", "pushed off", "row out", "rowing out", "rowed out", "out to sea",
	"open sea", "drift down", "drifting down", "drifted down", "exit", "back to the main road", "back onto the main road",
	"began to move", "pick up speed", "picks up speed", "picked up speed", "picking up speed"]
## Setting off by the compass: "we continue east towards Wenford" (the second night).
const COMPASS := "\\b(continu|head|ride|rode|riding|turn|set|go|went)[a-z]* (on )?(north|south|east|west)"

var backend: Node
var catalogue: Dictionary
var schema: Dictionary
## At a place (M10): visits too.
var schema_here: Dictionary
var meaning: KitMeaning
## The schema the narration being judged was asked with.
var _asked_with: Dictionary


func _init(with_backend: Node, with_catalogue: Dictionary = {}) -> void:
	backend = with_backend
	catalogue = with_catalogue if not with_catalogue.is_empty() else Catalogue.load_from()
	schema = SpecSchema.build(catalogue)
	schema_here = SpecSchema.build(catalogue, true)
	_asked_with = schema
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
##   "attempts", "ms" (all attempts), "backend",
##   "language": the language's answer ({} at a place, or if it failed), "language_ms" }.
func narrate(narration: String, state: Dictionary) -> Dictionary:
	var result := {"ok": false, "source": "llm", "spec": {}, "raw": "", "error": "", "schema_problems": [],
		"rule_problems": [], "coverage_problems": [], "substitutions": [], "missing": [],
		"repairs": [], "attempts": 0, "ms": 0, "backend": backend.describe(), "language": {}, "language_ms": 0}
	if narration.strip_edges() == "":
		result["error"] = "Nothing was narrated."
		return result
	var chat := Prompts.messages(narration, state, catalogue)
	var at_place: Dictionary = state.get("place", {})
	_asked_with = schema_here if not at_place.is_empty() else schema
	if at_place.is_empty():
		var read := await read_language(narration, state)
		result["language"] = read["answer"]
		result["language_ms"] = read["ms"]
		if not read["answer"].is_empty():
			# Whether the traveller stops is the language's answer: the spec is asked for as that.
			_asked_with = SpecSchema.branch(schema, "arrive" if Language.stops(read["answer"]) else "travel")
	var where := already_there(state)
	var best := {}
	var why := ""
	for attempt in ATTEMPTS:
		result["attempts"] = attempt + 1
		stage.emit("asking" if attempt == 0 else "asking again", why)
		RunLog.write("ask", {"attempt": attempt + 1, "backend": result["backend"], "why": why})
		var reply: Dictionary = await backend.ask_json(chat, _asked_with)
		result["ms"] += int(reply.get("ms", 0))
		if not reply.get("ok", false):
			result["error"] = str(reply.get("error", "the backend failed"))
			why = result["error"]
			RunLog.write("reply", {"attempt": attempt + 1, "ms": int(reply.get("ms", 0)), "ok": false, "error": why})
			if best.is_empty():
				result["raw"] = str(reply.get("text", ""))
			continue
		stage.emit("checking", "")
		var judged := await check(narration, str(reply.get("text", "")), where, at_place)
		if best.is_empty() or _worse(best, judged):
			best = judged
		var problems := problems_of(judged)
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
		_asked_with = schema_here if not at_place.is_empty() else schema
		result.merge(judge(narration, fallback, "", await _meanings(narration, fallback)), true)
		result["source"] = "fallback"
	else:
		result["error"] = ""

	if result["ok"]:
		mend_visit(result["spec"], at_place, result["repairs"])
		kept_way(narration, result["spec"], str(state.get("travel_mode", "")), result["repairs"])
		var unbuilt: Array = result["missing"].duplicate()
		result["repairs"].append_array(SpecRepair.add_named(narration, result["spec"], result["missing"], catalogue, result.get("meanings", {})))
		built_now(result, unbuilt)
		StandIns.add(result["spec"], result["substitutions"])
		# A word matched by meaning (a wharf: the jetty) isn't a swap.
		var matched: Dictionary = result.get("meanings", {})
		StandIns.swapped(result["spec"], catalogue, result["substitutions"], narration, matched)
		StandIns.narrowed(narration, result["spec"], catalogue, result["substitutions"], matched)
		StandIns.visit_swapped(result["spec"], catalogue, result["substitutions"], matched)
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
		"language": result["language"],
	})
	return result


## The narration written in the language: {"answer": the answer, or {} if the model failed or it
## doesn't fit the schema, "ms", "cut": true if the reply ran out and what came was kept (CutReply)}.
## before: the answer before, for what a reply that ran out never reached. Logged as "language".
func read_language(narration: String, state: Dictionary, before := {}) -> Dictionary:
	stage.emit("reading", "")
	var asking := Language.schema(_around(state))
	var reply: Dictionary = await backend.ask_json(Language.messages(narration, state), asking)
	var cut: Dictionary = _cut(reply, asking, before)
	if not reply.get("ok", false) and str(reply.get("error", "")).contains("ran on") and cut.is_empty():
		# A runaway with nothing to keep (a reply looping past its tokens near its start: 22 Dec, the inn):
		# asked once more, seeded otherwise by the backend, before it's said not caught.
		RunLog.write("language_again", {"error": str(reply.get("error", ""))})
		reply = await backend.ask_json(Language.messages(narration, state), asking)
		cut = _cut(reply, asking, before)
	var answer := {}
	var problems := []
	if not cut.is_empty():
		answer = cut["answer"]
		RunLog.write("language_cut", {"kept_chars": str(reply.get("text", "")).length() - str(cut["dropped"]).length(), "dropped": str(cut["dropped"]).left(1500),
			"things_kept": (answer.get("things", []) as Array).size()})
	elif reply.get("ok", false):
		var parsed = JSON.parse_string(str(reply.get("text", "")))
		problems = SchemaCheck.problems(parsed, Language.schema(_around(state))) if parsed is Dictionary else ["the reply must be a single JSON object"]
		if problems.is_empty():
			answer = parsed
	else:
		problems = [str(reply.get("error", "the backend failed"))]
	RunLog.write("language", {"ms": int(reply.get("ms", 0)), "ok": not answer.is_empty(), "problems": problems.slice(0, 5), "cut": not cut.is_empty(),
		"ends": str(answer.get("ends", "")), "place": str(answer.get("place", "")), "answer": answer, "asked": asked(narration, state)})
	return {"answer": answer, "ms": int(reply.get("ms", 0)), "cut": not cut.is_empty()}


## A reply that ran out, kept up to its last complete part (CutReply.kept), or {} if it didn't run out
## or nothing could be kept.
static func _cut(reply: Dictionary, asking: Dictionary, before: Dictionary) -> Dictionary:
	if reply.get("ok", false) or not str(reply.get("error", "")).contains("ran on"):
		return {}
	var kept := CutReply.kept(str(reply.get("text", "")), asking, before)
	return kept if not (kept["answer"] as Dictionary).is_empty() else {}


## What the reading was asked, as the language's drafts on paper take it (tools/language_try.py's
## items): so a play log can be answered again by Claude, for training (tools/language_data.py).
static func asked(narration: String, state: Dictionary) -> Dictionary:
	var where := str(state.get("where", "")).strip_edges().trim_suffix(".")
	var riding := str(state.get("riding", "")).strip_edges().trim_suffix(".")
	var said := {"narration": narration.strip_edges(), "where": where if where != "" else "on the road", "riding": riding if riding != "" else Language.FIRST_RIDE,
		"time": str(state.get("time_of_day", "day")), "weather": str(state.get("weather", "clear"))}
	if state.get("swells") is float or state.get("swells") is int:
		said["land"] = state["swells"]  # how rolling the land was told (draft 49)
	for key in ["been", "pointed", "around"]:  # list-check: not content (the prompt's own fields)
		if state.get(key, []) is Array and not state.get(key, []).is_empty():
			said[key] = state[key]
	return said


## What's round the traveller, as the prompt tells it (Language.around_of): each thing's already_there is one of these.
static func _around(state: Dictionary) -> Array:
	return state.get("around", []) if state.get("around", []) is Array else []


## At a place, a narration that doesn't leave it isn't "travel": it goes to something there, or
## something new there (the model called the walk to a tollhouse "on the far bank" travel: M10
## bench). The problem it's told, to try again, or "".
##
## Nor is it an arrival, unless it names another whole place (elsewhere: "we came to the town"):
## autoplay walked up a clearing's path "until we come to a small wooden sign", and a sign lit up
## where they stood, and each became a new clearing, built afresh.
static func staying(narration: String, spec: Dictionary, place: Dictionary) -> String:
	var kind := str(spec.get("kind", ""))
	if place.is_empty() or not ["travel", "arrive"].has(kind):
		return ""
	var said := " " + narration.to_lower() + " "
	for words in LEAVING:
		if said.contains(" " + words):
			return ""
	if RegEx.create_from_string(COMPASS).search(said) != null or RegEx.create_from_string(INTO_THE_LAND).search(said) != null:
		return ""
	if elsewhere(narration, place) != "":
		return ""
	return ("the traveller is at the %s and this doesn't leave it: going to something there, or something new there, " +
		"is kind \"visit\" (new true if it isn't one of the place's things), not \"%s\"") % [str(place.get("type", "place")).replace("_", " "), kind]


## A whole place other than the one the traveller is at, that the narration names ("we stopped in
## front of the monastery gate", at a hamlet), or "". Overnight autoplay: at a river crossing, "we
## guide the carriage through the Wenford town gates" was told it was a visit to the crossing, the
## model gave in, and the wrong answer was kept as a lesson; a third of the night's lessons were
## like it, and the traveller never got away.
static func elsewhere(narration: String, place: Dictionary) -> String:
	# The place's own words: its type, what the arrival called it ("the monastery gate", built as a
	# hamlet), and its things.
	var own := Array(str(place.get("type", "")).split("_", false))
	own.append_array(Array(RegEx.create_from_string("[a-z]+").search_all(str(place.get("called", "")).to_lower()).map(func(m): return m.get_string())))
	for thing in place.get("things", []):
		own.append_array(Array(("%s_%s" % [str(thing.get("id", "")), str(thing.get("asset", ""))]).split("_", false)))
	if own.has("inn") or own.has("tavern"):
		own.append_array(["inn", "tavern"])
	for found in RegEx.create_from_string("[a-z]+").search_all(narration.to_lower()):
		var word := found.get_string()
		var one := word if SpecRules.WHOLE_PLACES.has(word) else word.trim_suffix("s")
		if SpecRules.WHOLE_PLACES.has(one) and not own.has(one):
			return word
	return ""


## A journey goes on the way the traveller was going unless the narration names another: a boat,
## a train or a ship (FallbackSpec.mode_named), or for the road, walking, riding or coming ashore
## (ROAD_WORDS). Autoplay: "we leave the clearing, following the river's bend" on horseback went
## by river. Leaving a place, where there's no way yet, it's the road unless it says a boat
## (BOAT_WORDS).
static func kept_way(narration: String, spec: Dictionary, was: String, repairs: Array) -> void:
	var travel = spec.get("travel", null)
	if was == "" and travel is Dictionary and ["river", "sea"].has(str(travel.get("mode", ""))):
		# Leaving a place: by road unless it says it goes by water ("we followed the river towards
		# the hills" from an inn went by boat, on the bench).
		var all := Coverage.words(narration)
		if not BOAT_WORDS.any(func(w): return all.has(Coverage.stem(w))):
			was = "road"
	if str(spec.get("kind", "")) != "travel" or not travel is Dictionary or was == "" or str(travel.get("mode", "")) == was:
		return
	if FallbackSpec.mode_named(narration) != "":
		return
	var said := Coverage.words(narration)
	if str(travel.get("mode", "")) == "road" and ROAD_WORDS.any(func(w): return said.has(w)):
		return
	repairs.append("still by %s: the narration names no other way (the model said %s)" % [was, travel.get("mode", "")])
	travel["mode"] = was


## What's already there, so it isn't missing: where the traveller is, and the place's things, by
## their ids and their pieces (the clearing's "light", built as the lantern, is "the lantern":
## autoplay).
static func already_there(state: Dictionary) -> String:
	var things: Array = state.get("place", {}).get("things", []).map(func(t): return "%s %s" % [str(t["id"]), str(t.get("asset", ""))])
	things.append_array(Coverage.PLACE_GROWS.get(str(state.get("place", {}).get("type", "")), []))
	return " ".join(PackedStringArray([str(state.get("where", ""))] + things.map(func(t): return t.replace("_", " "))))


## Whether a visit's place is new is plain from the place's things, so code says it, not the
## model (which called the stables new with them standing there: M10 bench). The same id or the
## same asset is one that's there, as Visits.go finds it.
static func mend_visit(spec: Dictionary, place: Dictionary, repairs: Array) -> void:
	if str(spec.get("kind", "")) != "visit" or not spec.get("to") is Dictionary:
		return
	var to: Dictionary = spec["to"]
	var there: bool = place.get("things", []).any(
		func(t): return str(t.get("id", "")) == str(to.get("id", "")) or str(t.get("asset", "")) == str(to.get("asset", "")))
	if bool(to.get("new", not there)) == there:
		to["new"] = not there
		repairs.append("visit: the %s is %s" % [str(to.get("id", "")), "already there" if there else "new"])


## A reply checked as a narration's are: judge(), with words matched by meaning ("meanings") and,
## at a place, staying().
func check(narration: String, raw: String, where: String, place: Dictionary) -> Dictionary:
	var meanings := await _meanings(narration, raw)
	var judged := judge(narration, raw, where, meanings)
	var stays := staying(narration, judged["spec"], place)
	if stays != "":
		# Code knows it's a visit, and often to what: mended, not asked again (Mends).
		var visit := Mends.as_visit(narration, judged["spec"], place, catalogue, meanings)
		if not visit.is_empty():
			var mended := judge(narration, JSON.stringify(visit, "", false), where, meanings)
			if mended["ok"]:
				mended["repairs"].push_front("a visit to the %s: at the %s and not leaving it (it said %s)" % [
					str(visit["to"]["id"]), str(place.get("type", "place")).replace("_", " "), str(judged["spec"].get("kind", ""))])
				judged = mended
				stays = ""
	judged["meanings"] = meanings
	var unbuilt: Array = judged["missing"].duplicate()
	judged["repairs"].append_array(Mends.passed_on_the_way(narration, judged["spec"], judged["missing"], catalogue, meanings))
	judged["repairs"].append_array(Mends.with_visit(narration, judged["spec"], judged["missing"], catalogue, meanings))
	built_now(judged, unbuilt)
	if stays != "":
		judged["rule_problems"].append(stays)
	return judged


## What's now built isn't a problem left (as with every repair, which come before the checks):
## the words in `unbuilt` no longer in the result's "missing" lose their coverage problems.
static func built_now(result: Dictionary, unbuilt: Array) -> void:
	for word in unbuilt.filter(func(w): return not result["missing"].has(w)):
		var about := RegEx.create_from_string("named an? %s[, ]" % word)
		result["coverage_problems"] = result["coverage_problems"].filter(func(line): return about.search(str(line)) == null)


static func problems_of(judged: Dictionary) -> Array:
	return judged["schema_problems"] + judged["rule_problems"] + judged["coverage_problems"]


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
	out["schema_problems"] = SchemaCheck.problems(parsed, _asked_with)
	if not out["schema_problems"].is_empty():
		return out
	out["ok"] = true
	# The checks read the narration as the model says it was meant (misheard or mistyped words put
	# right), unless that's more a rewrite than a correction.
	var heard := meant(narration, parsed)
	out["repairs"] = SpecRepair.repair(heard, parsed, catalogue, where, meanings)
	out["rule_problems"] = SpecRules.problems(parsed)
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
## can be heard as where it left off, not a new bridge). And how they travel, from the language's
## answer ("riding"), which the next narration's language prompt is told.
static func state_after(state: Dictionary, spec: Dictionary, language: Dictionary = {}) -> Dictionary:
	var next := state.duplicate()
	if str(language.get("riding", "")).strip_edges() != "":
		next["riding"] = str(language["riding"]).strip_edges()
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
