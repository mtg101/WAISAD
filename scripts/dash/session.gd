extends RefCounted
# gdlint: disable=max-line-length
## What happened this session, for the testing dashboard (dashboard.gd): built from the run log's
## events as they're written (run_log.gd), plus samples of the graphics card and the frame rate.
## Each narration keeps its whole chain: what you said (and what whisper heard), what it was sent
## with, each ask of the storyteller and what came back, what it meant, what it made, what was
## looked up by meaning, what stood in, what went on to the shape-maker, and what the game built;
## and its stages, timed to the millisecond (RunLog's at_ms), for the waterfall.
##
##   session.add(line)                     # every run log line
##   session.sample_card(used, total, {"models": mb, "whisper": mb, "drawing": mb})
##   session.sample_frames(fps, worst_ms)

## A stage's category for each milestone that starts it: the waterfall's colours and legend.
const STAGE_OF := {
	"heard": "hearing", "sent": "waiting", "card_busy": "waiting", "ask": "asking", "reply": "checking",
	"narration": "checking", "recalling": "checking", "place_laid_out": "building", "story_arrive": "building",
	"place_built": "riding to it", "place_attached": "riding to it", "reveal": "revealing",
}
## Stages in the order they happen (and the legend's order).
const STAGES := ["hearing", "waiting", "asking", "checking", "building", "riding to it", "revealing"]
## Most samples kept (at one every 2 s, about 40 minutes).
const MOST_SAMPLES := 1200

## Each narration: see _new_narration().
var narrations: Array = []
## Each shape the workshop wanted: {"word", "instead_of", "asked", "maker", "tries": [...], "status", "narration"}.
var shapes: Array = []
## {"at", "used_mb", "total_mb", "ours_mb", "parts"}
var card: Array = []
## {"at", "fps", "worst_ms"}
var frames: Array = []
## Models loaded and let go, and the card being too full: {"at", "event", "role", "model", "mb", "waited_ms"}.
var models: Array = []
## Startup: {"storyteller": {ok, ms, backend}, "speech": {...}}.
var startup := {}
## Push to talk that heard nothing (too short, silent): {"at", "why", "seconds"}.
var misses: Array = []
var events := 0
## What whisper heard last: {"text", "ms", "seconds", "at"}.
var last_heard := {}
var _heard := {}


func add(line: Dictionary) -> void:
	events += 1
	var kind := str(line.get("event", ""))
	var at := int(line.get("at_ms", 0))
	var now: Dictionary = narrations[-1] if not narrations.is_empty() else {}
	match kind:
		"warm_up":
			startup["storyteller"] = {"ok": line.get("ok", false), "ms": int(line.get("ms", 0)), "backend": str(line.get("backend", ""))}
		"speech_warm_up":
			startup["speech"] = {"ok": line.get("ok", false), "ms": int(line.get("ms", 0)), "backend": str(line.get("backend", ""))}
		"heard":
			if line.get("dropped", false) or line.get("silent", false) or not line.get("ok", true):
				misses.append({"at": at, "why": "dropped" if line.get("dropped", false) else ("silent" if line.get("silent", false) else str(line.get("error", ""))), "seconds": float(line.get("seconds", 0.0))})
			else:
				_heard = {"text": str(line.get("text", "")), "ms": int(line.get("ms", 0)), "seconds": float(line.get("seconds", 0.0)), "at": at}
				last_heard = _heard
		"queued":
			var queued := _new_narration(str(line.get("said", "")), at)
			queued["queued"] = true
			narrations.append(queued)
		"sent":
			var said := str(line.get("said", ""))
			var entry: Dictionary = {}
			for each in narrations:
				if each["said"] == said and each["sent_at"] < 0:
					entry = each
			if entry.is_empty():
				entry = _new_narration(said, at)
				narrations.append(entry)
			entry["sent_at"] = at
			entry["state"] = line.get("state", {})
			entry["scene"] = line.get("scene", false)
			if not _heard.is_empty() and _heard["text"].strip_edges().to_lower() == said.strip_edges().to_lower():
				entry["heard"] = _heard
				entry["marks"].append({"name": "heard", "at": maxi(0, int(_heard["at"]) - int(_heard["ms"]))})
			_heard = {}
			entry["marks"].append({"name": "sent", "at": at})
		"ask":
			if _open(now):
				now["attempts"].append({"attempt": int(line.get("attempt", 1)), "why": str(line.get("why", "")), "asked_at": at})
				now["marks"].append({"name": "ask", "at": at})
		"reply":
			if _open(now) and not now["attempts"].is_empty():
				var attempt: Dictionary = now["attempts"][-1]
				attempt.merge({"ms": int(line.get("ms", 0)), "ok": line.get("ok", false), "problems": line.get("problems", []), "repairs": line.get("repairs", []), "error": str(line.get("error", ""))}, true)
				now["marks"].append({"name": "reply", "at": at})
		"meaning":
			if _open(now):
				now["meanings"].append({"word": str(line.get("word", "")), "asset": str(line.get("asset", "")), "closeness": float(line.get("closeness", 0.0)), "next": str(line.get("next", "")), "sure": line.get("sure", false)})
		"keywords":
			if _open(now):
				now["fell_back"] = true
		"stand_in":
			if _open(now):
				now["stand_ins"].append({"id": str(line.get("id", "")), "asset": str(line.get("asset", ""))})
		"narration":
			if _open(now):
				var spec: Dictionary = line.get("spec", {}) if line.get("spec", {}) is Dictionary else {}
				now.merge({"spec": spec, "meant": str(spec.get("meant", "")), "kind": str(spec.get("kind", "")), "source": str(line.get("source", "")),
					"ok": line.get("ok", false), "error": str(line.get("error", "")), "ask_ms": int(line.get("ms", 0)), "raw": str(line.get("raw", "")),
					"substitutions": line.get("substitutions", []), "missing": line.get("missing", []),
					"problems": Array(line.get("schema_problems", [])) + Array(line.get("rule_problems", [])) + Array(line.get("coverage_problems", []))}, true)
				now["marks"].append({"name": "narration", "at": at})
		"card_busy":
			models.append({"at": at, "event": kind, "role": str(line.get("role", "")), "mb": int(line.get("need_mb", 0)), "free_mb": int(line.get("free_mb", 0))})
			if _open(now) and line.get("waits", true) and not now["marks"].any(func(m): return m["name"] == "card_busy"):
				now["marks"].append({"name": "card_busy", "at": at})
		"model_ready", "model_released", "card_spilled":
			models.append({"at": at, "event": kind, "role": str(line.get("role", "")), "model": str(line.get("model", "")), "mb": int(line.get("mb", 0)), "waited_ms": int(line.get("waited_ms", 0))})
		"recalling":
			if _open(now):
				now["marks"].append({"name": "recalling", "at": at})
		"going_back":
			if not now.is_empty():
				now["back_to"] = str(line.get("type", ""))
		"held":
			if not now.is_empty():
				now["held"] = true
		"story":
			var told := _by_said(str(line.get("said", "")))
			if not told.is_empty() and told["made"] == "":
				told["made"] = str(line.get("made", ""))
				told["story_kind"] = str(line.get("kind", ""))
				told["done_thinking_at"] = at
				told["marks"].append({"name": "story_arrive" if told["kind"] == "arrive" else "story", "at": at})
		"place_laid_out", "place_built", "place_attached", "reveal", "arrived":
			var arriving := _arriving()
			if not arriving.is_empty():
				arriving["marks"].append({"name": kind, "at": at})
				if kind == "place_laid_out":
					arriving["things"] = int(line.get("things", 0))
				if kind == "arrived":
					arriving["arrived_at"] = at
		"shape_wanted":
			shapes.append({"word": str(line.get("word", "")), "instead_of": str(line.get("instead_of", "")), "asked": "", "maker": "", "tries": [], "status": "queued",
				"narration": narrations.size(), "wanted_at": at})
		"shaping":
			var shape := _shape(str(line.get("word", "")))
			if not shape.is_empty():
				shape.merge({"asked": str(line.get("asked", "")), "maker": str(line.get("maker", "")), "status": "shaping", "started_at": at}, true)
		"shape_try":
			var trying := _shape(str(line.get("word", "")))
			if not trying.is_empty():
				trying["tries"].append({"try": int(line.get("try", 0)), "ms": int(line.get("ms", 0)), "faces": int(line.get("faces", 0)), "problems": line.get("problems", []),
					"error": str(line.get("error", "")), "reply": str(line.get("reply", "")), "passed": not line.has("error") and (line.get("problems", []) as Array).is_empty()})
		"shape_made", "shape_failed", "shape_stopped", "shape_waits":
			var done := _shape(str(line.get("word", "")))
			if not done.is_empty():
				done["status"] = {"shape_made": "made", "shape_failed": "failed", "shape_stopped": "stopped", "shape_waits": "waiting for room"}[kind]
				done["why"] = str(line.get("why", ""))
		"shape_used":
			if not now.is_empty():
				now["shapes_used"].append(str(line.get("id", "")))
		# The new game (scene_game.gd): one ask in the language, a second look by our own reader, the
		# things designed one at a time, then made from pictures.
		"language":
			if _open(now) and now.get("scene", false):  # the new game's (the old one logs its own reading too)
				var ms := int(line.get("ms", 0))
				var answer: Dictionary = line.get("answer", {}) if line.get("answer", {}) is Dictionary else {}
				var ok: bool = line.get("ok", false)
				var problems: Array = line.get("problems", []) if line.get("problems", []) is Array else []
				now["attempts"].append({"attempt": 1, "why": "", "asked_at": at - ms, "ms": ms, "ok": ok, "problems": problems, "repairs": [], "error": "" if ok else "no answer"})
				var place := str(line.get("place", ""))
				now.merge({"meant": str(answer.get("reading", "")), "kind": str(line.get("ends", "")), "ok": ok, "ask_ms": ms, "raw": JSON.stringify(answer, " "), "problems": problems,
					"made": "drawn, %s%s" % [str(line.get("ends", "")), " at " + place if place != "" else ""], "things": (answer.get("things", []) as Array).size() if answer.get("things", []) is Array else 0,
					"done_thinking_at": at}, true)
				now["marks"].append({"name": "ask", "at": at - ms})
				now["marks"].append({"name": "story", "at": at})
		"trained_look":
			var looked := _by_said(str(line.get("text", "")))
			if not looked.is_empty():
				looked["second_look"] = {"movement": str(line.get("movement", "")), "agree": line.get("agree", true), "ms": int(line.get("ms", 0))}
		"right":
			var righted := _by_said(str(line.get("text", "")))
			if not righted.is_empty():
				righted["put_right"] = "%s (%s)" % [str(line.get("by", "the bigger storyteller")), str(line.get("how", ""))]
		"design", "made":
			var ms := int(line.get("ms", 0))
			var ok: bool = line.get("ok", false)
			var problems: Array = line.get("problems", []) if line.get("problems", []) is Array else []
			var stopped := problems.has("stopped")
			shapes.append({"word": str(line.get("what", "")), "instead_of": "a block", "asked": "", "maker": "the designer" if kind == "design" else "a picture, then TripoSR",
				"tries": [{"try": 1, "ms": ms, "faces": int(line.get("parts", 0)), "problems": problems, "error": str(line.get("problem", "")) if not ok and kind == "made" else "", "reply": "", "passed": ok}],
				"status": ("designed" if kind == "design" else "made") if ok else ("stopped" if stopped else "failed"), "narration": narrations.size(), "wanted_at": at - ms})


## parts: the game's share by what it's for, {"models", "whisper", "drawing"} in MB; ours_mb is their sum.
func sample_card(used_mb: int, total_mb: int, parts: Dictionary, at := -1) -> void:
	var ours := 0
	for part in parts.values():
		ours += int(part)
	card.append({"at": at if at >= 0 else Time.get_ticks_msec(), "used_mb": used_mb, "total_mb": total_mb, "ours_mb": ours, "parts": parts})
	if card.size() > MOST_SAMPLES:
		card.pop_front()


func sample_frames(fps: float, worst_ms: float, at := -1) -> void:
	frames.append({"at": at if at >= 0 else Time.get_ticks_msec(), "fps": fps, "worst_ms": worst_ms})
	if frames.size() > MOST_SAMPLES:
		frames.pop_front()


## A narration's stages, in order: [{"stage", "start" (ms after it began), "ms"}]. The last
## milestone ends it (no stage after it).
static func stages(narration: Dictionary) -> Array:
	var marks: Array = narration["marks"].duplicate()
	marks.sort_custom(func(a, b): return int(a["at"]) < int(b["at"]))
	var out := []
	if marks.is_empty():
		return out
	var begun := int(marks[0]["at"])
	for i in range(marks.size() - 1):
		var stage := str(STAGE_OF.get(marks[i]["name"], ""))
		var ms := int(marks[i + 1]["at"]) - int(marks[i]["at"])
		if stage == "" or ms <= 0:
			continue
		if not out.is_empty() and out[-1]["stage"] == stage:
			out[-1]["ms"] += ms
		else:
			out.append({"stage": stage, "start": int(marks[i]["at"]) - begun, "ms": ms})
	return out


## How long the narration took to understand: from speaking (or sending) to the game knowing what
## to do with it, ms (-1 if it isn't done).
static func thinking_ms(narration: Dictionary) -> int:
	if int(narration["done_thinking_at"]) < 0 or narration["marks"].is_empty():
		return -1
	var first: int = narration["marks"].map(func(m): return int(m["at"])).min()
	return int(narration["done_thinking_at"]) - first


## From speaking (or sending) to arriving, ms (-1 if it hasn't arrived).
static func arriving_ms(narration: Dictionary) -> int:
	if int(narration.get("arrived_at", -1)) < 0:
		return -1
	var first: int = narration["marks"].map(func(m): return int(m["at"])).min()
	return int(narration["arrived_at"]) - first


## The headline numbers: counts, and the median and worst of the timings, ms.
func totals() -> Dictionary:
	var thinking := narrations.map(func(n): return thinking_ms(n)).filter(func(v): return v >= 0)
	var model := []
	for n in narrations:
		for attempt in n["attempts"]:
			if attempt.has("ms"):
				model.append(int(attempt["ms"]))
	var arriving := narrations.map(func(n): return arriving_ms(n)).filter(func(v): return v >= 0)
	var tries := []
	for shape in shapes:
		tries.append_array(shape["tries"])
	return {
		"narrations": narrations.size(),
		"retried": narrations.filter(func(n): return n["attempts"].size() > 1).size(),
		"fell_back": narrations.filter(func(n): return n["fell_back"]).size(),
		"not_understood": narrations.filter(func(n): return n["made"] != "" and not n["ok"]).size(),
		"thinking": _spread(thinking), "model": _spread(model), "arriving": _spread(arriving),
		"meanings": narrations.reduce(func(sum, n): return sum + n["meanings"].size(), 0),
		"stand_ins": narrations.reduce(func(sum, n): return sum + n["stand_ins"].size(), 0),
		"shapes_wanted": shapes.size(), "shapes_made": shapes.filter(func(s): return s["status"] == "made").size(),
		"shape_tries": tries.size(), "shape_tries_passed": tries.filter(func(t): return t["passed"]).size(),
		"shape_try": _spread(tries.map(func(t): return int(t["ms"]))),
		"misses": misses.size(),
	}


static func _spread(values: Array) -> Dictionary:
	if values.is_empty():
		return {"n": 0, "median": -1, "worst": -1}
	var sorted := values.duplicate()
	sorted.sort()
	return {"n": sorted.size(), "median": int(sorted[int(sorted.size() / 2.0)]), "worst": int(sorted[-1])}


func _new_narration(said: String, at: int) -> Dictionary:
	return {
		"n": narrations.size() + 1, "said": said, "created_at": at, "sent_at": -1, "state": {}, "heard": {}, "queued": false, "held": false,
		"attempts": [], "meanings": [], "stand_ins": [], "shapes_used": [], "substitutions": [], "missing": [], "problems": [],
		"spec": {}, "meant": "", "kind": "", "source": "", "ok": false, "error": "", "fell_back": false, "ask_ms": 0, "raw": "",
		"made": "", "story_kind": "", "back_to": "", "things": 0, "done_thinking_at": -1, "arrived_at": -1, "marks": [],
	}


## Whether the narration's still being understood (events about asking belong to it).
static func _open(narration: Dictionary) -> bool:
	return not narration.is_empty() and narration["sent_at"] >= 0 and narration["made"] == ""


func _by_said(said: String) -> Dictionary:
	for i in range(narrations.size() - 1, -1, -1):
		if narrations[i]["said"] == said:
			return narrations[i]
	return {}


## The narration whose place is on its way (the latest arrival not yet arrived).
func _arriving() -> Dictionary:
	for i in range(narrations.size() - 1, -1, -1):
		var n: Dictionary = narrations[i]
		if n["kind"] == "arrive" and int(n["arrived_at"]) < 0 and n["back_to"] == "":
			return n
	return {}


func _shape(word: String) -> Dictionary:
	for i in range(shapes.size() - 1, -1, -1):
		if shapes[i]["word"] == word:
			return shapes[i]
	return {}
