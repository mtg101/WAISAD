extends RefCounted
# gdlint: disable=max-line-length
## What's going on, step by step, in plain words: the F1 panel's trail (M8). Each run log event
## (run_log.gd) becomes a line or a few: heard, sent, asking the storyteller (and why again), its
## reply and its problems, what the code mended, the spec, what the game did with it (queued, held,
## built ahead, laid out, built, put in the road, revealed, arrived, going on). Read from the log as
## it's written, so the trail and the log never disagree. Later the game gets friendlier ways to
## show this; for now the steps and decisions are all here.

## Events not shown: said again by another event, or too many to read.
const SKIPPED := ["game_narration", "story_line"]
## Colours: a step's time, its detail, a problem, something mended, and road nobody narrated.
const TIME := "#8a8f99"
const DETAIL := "#b8c4d6"
const PROBLEM := "#ec7"
const MENDED := "#9be"
const QUIET := "#7d828a"


## The trail over the game (Shift+F1), hidden at first: tall, scrolling, following the newest line.
static func panel() -> RichTextLabel:
	var details := RichTextLabel.new()
	details.bbcode_enabled = true
	details.visible = false
	details.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	details.offset_left = -640
	details.offset_right = -16
	details.offset_top = 16
	details.offset_bottom = -290
	details.scroll_following = true
	details.add_theme_font_size_override("normal_font_size", 13)
	details.add_theme_font_size_override("bold_font_size", 13)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.05, 0.08, 0.7)
	back.content_margin_left = 12
	back.content_margin_top = 10
	details.add_theme_stylebox_override("normal", back)
	return details


## The lines (BBCode) for one event, [] if it isn't shown.
static func lines(event: Dictionary) -> Array:
	var kind := str(event.get("event", ""))
	if kind in SKIPPED:
		return []
	var at := str(event.get("t", "")).get_slice(" ", 1)
	var out := _describe(kind, event)
	if out.is_empty():
		return []
	out[0] = "[color=%s]%s[/color]  %s" % [TIME, at, out[0]]
	for i in range(1, out.size()):
		out[i] = "        " + out[i]
	return out


static func _describe(kind: String, e: Dictionary) -> Array:
	match kind:
		"world":
			return ["World: seed %d, %d places so far%s" % [int(e.get("seed", 0)), int(e.get("places", 0)), ", a new one" if e.get("new", false) else ""]]
		"warm_up":
			var ready := ["Storyteller %s: %s (%.1f s)" % ["ready" if e.get("ok", false) else "not answering", e.get("backend", "?"), int(e.get("ms", 0)) / 1000.0]]
			if str(e.get("error", "")) != "":
				ready.append(_detail(str(e["error"])))
			return ready
		"speech_warm_up":
			return ["Ear %s: %s (%.1f s)" % ["ready" if e.get("ok", false) else "not working", e.get("backend", "?"), int(e.get("ms", 0)) / 1000.0]]
		"settings":
			return ["Voice narration: %s" % e.get("voice", "?")]
		"heard":
			if e.get("dropped", false):
				return ["Not sent: push to talk let go with another key"]
			if e.get("silent", false):
				return [_problem("The microphone gave nothing")]
			if not e.get("ok", false):
				return [_problem("Couldn't hear it: %s" % e.get("error", "?"))]
			return ["Heard in %.1f s (%.1f s of speech): \"%s\"" % [int(e.get("ms", 0)) / 1000.0, float(e.get("seconds", 0.0)), e.get("text", "")]]
		"sent":
			return ["[b]Sent to the storyteller:[/b] \"%s\"" % e.get("said", "")]
		"queued":
			return ["Waiting its turn (the storyteller's busy): \"%s\"" % e.get("said", "")]
		"ask":
			if int(e.get("attempt", 1)) == 1:
				return ["Asking %s" % e.get("backend", "the storyteller")]
			return ["Asking again, try %d: %s" % [int(e["attempt"]), e.get("why", "")]]
		"reply":
			if not e.get("ok", false):
				return [_problem("No answer in %.1f s: %s" % [int(e.get("ms", 0)) / 1000.0, e.get("error", "?")])]
			var problems: Array = e.get("problems", [])
			var out := ["Answer in %.1f s: %s" % [int(e.get("ms", 0)) / 1000.0, "fits" if problems.is_empty() else "%d problem%s" % [problems.size(), "" if problems.size() == 1 else "s"]]]
			for problem in problems:
				out.append(_problem(str(problem)))
			for repair in e.get("repairs", []):
				out.append("[color=%s]Mended:[/color] %s" % [MENDED, repair])
			return out
		"card_busy":
			return [_problem("The graphics card's busy: %s needs %.1f GB, %.1f GB free. %s" % [e.get("role", "?"), int(e.get("need_mb", 0)) / 1024.0, int(e.get("free_mb", 0)) / 1024.0, "Waiting." if e.get("waits", true) else "Not now."])]
		"card_spilled":
			return [_problem("%s didn't all fit on the graphics card (%.1f of %.1f GB)%s" % [e.get("model", "?"), int(e.get("card_mb", 0)) / 1024.0, int(e.get("mb", 0)) / 1024.0, ": let go, waiting for room" if e.get("ours", false) else ": another program's, left alone"])]
		"card_unreadable":
			return ["Can't read the graphics card (%s): loading %s without checking" % [e.get("error", "?"), e.get("role", "?")]]
		"model_ready":
			return ["%s loaded (%.1f GB)%s" % [e.get("model", "?"), int(e.get("mb", 0)) / 1024.0, " after waiting %.0f s" % (int(e.get("waited_ms", 0)) / 1000.0) if int(e.get("waited_ms", 0)) > 1000 else ""]]
		"model_released":
			return ["Let go of %s" % e.get("model", "?")]
		"shape_wanted":
			return ["A shape wanted for \"%s\" (built as %s for now)" % [e.get("word", "?"), e.get("instead_of", "?")]]
		"shaping":
			return ["Shaping a %s while it's quiet" % e.get("word", "?")]
		"shape_try":
			if e.has("error"):
				return [_problem("Shape try %d for %s: %s" % [int(e.get("try", 0)), e.get("word", "?"), e.get("error", "?")])]
			var faults: Array = e.get("problems", [])
			return ["Shape try %d for %s: %d faces in %.0f s, %s" % [int(e.get("try", 0)), e.get("word", "?"), int(e.get("faces", 0)), int(e.get("ms", 0)) / 1000.0,
				"passes the checks" if faults.is_empty() else ", ".join(PackedStringArray(faults))]]
		"shape_made":
			return ["[color=%s]Shaped:[/color] a %s (%d faces, try %d), kept in the world" % [MENDED, e.get("word", "?"), int(e.get("faces", 0)), int(e.get("tries", 0))]]
		"shape_failed":
			return [_problem("No shape for %s: %s" % [e.get("word", "?"), e.get("why", "?")])]
		"stand_in":
			return ["%s isn't in the kit: a %s stands in for it until its shape's made" % [e.get("id", "?"), e.get("asset", "?")]]
		"shape_used":
			return ["%s built as its made shape, in the %s's place" % [e.get("id", "?"), e.get("instead_of", "?")]]
		"suggested":
			if not e.get("ok", false):
				return ["No suggestions this time (%.1f s): %s" % [int(e.get("ms", 0)) / 1000.0, e.get("error", "?")]]
			var said: Array = e.get("options", [])
			var out := ["Suggested (%.1f s)%s:" % [int(e.get("ms", 0)) / 1000.0, ", with problems: " + "; ".join(PackedStringArray(e.get("problems", []))) if not e.get("problems", []).is_empty() else ""]]
			for i in said.size():
				out.append("  %d. %s" % [i + 1, said[i]])
			return out
		"suggestion_picked":
			return ["Picked suggestion %d (%s): \"%s\"" % [int(e.get("n", 0)), e.get("kind", "?"), e.get("text", "")]]
		"shape_waits":
			return ["No room on the graphics card to shape the %s: trying again in %d s" % [e.get("word", "?"), int(e.get("seconds", 0))]]
		"shape_stopped":
			return ["Shaping the %s stopped for a narration (it's tried again later)" % e.get("word", "?")]
		"meaning":
			if e.get("sure", false):
				return ["\"%s\" means the kit's %s (%.2f close)" % [e.get("word", "?"), e.get("asset", "?"), float(e.get("closeness", 0.0))]]
			return ["\"%s\" isn't in the kit (nearest: %s, %.2f)" % [e.get("word", "?"), e.get("asset", "?"), float(e.get("closeness", 0.0))]]
		"keywords":
			return [_problem("The storyteller failed (%s): building it from the narration's keywords" % e.get("error", "?"))]
		"narration":
			return _spec(e)
		"recalling":
			return ["Looking for somewhere you've been that it means"]
		"going_back":
			return ["Going back to %s (%s): nearest in meaning of %d, %.2f; %d stretches of road narrated before" % [e.get("place", "?"), e.get("type", "?"), int(e.get("candidates", 0)), float(e.get("score", 0.0)), (e.get("route", []) as Array).size()]]
		"story":
			return ["[b]Made of it:[/b] %s" % e.get("made", "")]
		"held":
			return ["Held until after the %s: \"%s\"" % [e.get("after", "place"), e.get("said", "")]]
		"going_on":
			return ["Going on, after the look round%s" % ((": " + str(e["what"])) if str(e.get("what", "")) != "" else "")]
		"road":
			var said := int(e.get("said", -1))
			var passing: Array = e.get("passing", [])
			var text := "Road built ahead: %s %s through %s%s" % [e.get("mode", "road"), str(e.get("feature", "?")).replace("_", " "), ", ".join(PackedStringArray(e.get("scenery", []))), (", passing " + ", ".join(PackedStringArray(passing))) if not passing.is_empty() else ""]
			if said < 0:
				return ["[color=%s]%s (nobody narrated it: it carries on by itself)[/color]" % [QUIET, text]]
			return [text + " (narrated)"]
		"place_laid_out":
			return ["%s laid out, hidden: %d things (%.1f s)" % [str(e.get("type", "place")).capitalize(), int(e.get("things", 0)), int(e.get("ms", 0)) / 1000.0]]
		"place_built":
			return ["%s built, hidden (%.1f s); %s" % [str(e.get("type", "place")).capitalize(), int(e.get("ms", 0)) / 1000.0, "it waits for the road narrated before it" if e.get("after_road", false) else "hurrying on to it"]]
		"place_attached":
			return ["%s put in the road, hidden behind a %s; it comes into view in %d m" % [str(e.get("type", "place")).capitalize(), str(e.get("hidden_by", "bend")).replace("_", " "), int(e.get("in_view_in", 0))]]
		"reveal":
			return ["%s rising into view (%d things)" % [str(e.get("type", "place")).capitalize(), int(e.get("things", 0))]]
		"arrived":
			return ["[b]Arrived[/b] at the %s, %.0f s after the storyteller's answer" % [str(e.get("type", "place")).replace("_", " "), int(e.get("ms_since_narrated", 0)) / 1000.0]]
		"place":
			return []
	return ["%s %s" % [kind, _detail(JSON.stringify(e).left(160))]]


## The spec the narration became: its kind, time and weather, a place's features or a journey's
## stretches, the twist, what stands in for what, and what the narration named that isn't built.
static func _spec(e: Dictionary) -> Array:
	var out := []
	var spec: Dictionary = e.get("spec", {}) if e.get("spec", {}) is Dictionary else {}
	out.append("[b]Spec[/b] from %s, %s, %d tr%s, %.1f s%s" % [e.get("backend", "?"), "the model" if e.get("source", "") == "llm" else "keywords", int(e.get("attempts", 1)), "y" if int(e.get("attempts", 1)) == 1 else "ies", int(e.get("ms", 0)) / 1000.0, "" if e.get("ok", false) else ": none"])
	if spec.is_empty():
		return out
	var changes := []
	for key in ["time_of_day", "weather"]:
		var change = spec.get(key, null)
		if change is Dictionary and str(change.get("from", "")) != str(change.get("to", "")):
			changes.append("%s %s to %s" % [key.replace("_", " "), change["from"], change["to"]])
	out.append(_detail("%s%s" % [spec.get("kind", "?"), (": " + ", ".join(PackedStringArray(changes))) if not changes.is_empty() else ""]))
	if str(spec.get("meant", "")) != "":
		out.append(_detail("meant: \"%s\"" % spec["meant"]))
	if spec.get("place", null) is Dictionary:
		var place: Dictionary = spec["place"]
		var features := []
		for feature in place.get("features", []):
			features.append("%s = %s%s" % [feature.get("id", "?"), feature.get("asset", "?"), " (implied)" if feature.get("implied", false) else ""])
		out.append(_detail("place: %s; %s" % [place.get("type", "?"), ", ".join(PackedStringArray(features))]))
	if spec.get("travel", null) is Dictionary:
		var stretches := []
		for segment in spec["travel"].get("segments", []):
			var passing: Array = segment.get("passing", [])
			stretches.append("%s%s%s" % [segment.get("feature", "?"), (" " + str(segment["side"])) if str(segment.get("side", "")) not in ["", "either"] else "", (" past " + ", ".join(PackedStringArray(passing))) if not passing.is_empty() else ""])
		out.append(_detail("by %s: %s" % [spec["travel"].get("mode", "?"), ", ".join(PackedStringArray(stretches))]))
	if str(spec.get("twist", "")) != "":
		out.append(_detail("twist: " + str(spec["twist"])))
	if str(spec.get("ends", "")) != "":
		out.append(_detail("ends: " + str(spec["ends"])))
	for sub in e.get("substitutions", []):
		out.append(_detail("instead: asked for %s, used %s" % [sub.get("asked", "?"), sub.get("used", "?")]))
	if not (e.get("missing", []) as Array).is_empty():
		out.append(_problem("named but not built: " + ", ".join(PackedStringArray(e["missing"]))))
	return out


static func _detail(text: String) -> String:
	return "[color=%s]%s[/color]" % [DETAIL, text]


static func _problem(text: String) -> String:
	return "[color=%s]%s[/color]" % [PROBLEM, text]
