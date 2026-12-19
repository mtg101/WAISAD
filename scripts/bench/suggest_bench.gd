extends SceneTree
# gdlint: disable=max-line-length
## The suggestions bench: for each situation in data/suggest_situations.json, once per seed, the
## live storyteller suggests what could happen next (suggestions.gd); the set is checked, and each
## suggestion is then narrated from that situation and checked for what it was meant to be:
## understood by the model (no fallback), the journey going on (not arriving), the arrival
## arriving, the change changing the time or weather, and the odd thing being something the kit
## hasn't got (stood in for, or built as nothing). Writes reports/bench/suggest_<label>_<time>.json
## and .md, and prints the summary. Run it with tools/bench.py --suggestions, which imports first.

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Suggestions = preload("res://scripts/narration/suggestions.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Bench = preload("res://scripts/bench/bench.gd")

const SITUATIONS := "res://data/suggest_situations.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var seeds: Array = Array(str(args.get("seeds", "1,2")).split(",")).map(func(s): return int(s))
	var only: Array = Array(str(args.get("only", "")).split(",", false))
	var label := str(args.get("label", "suggest"))
	var folder := ProjectSettings.globalize_path("res://reports/bench")
	DirAccess.make_dir_recursive_absolute(folder)
	RunLog.folder = folder.path_join("logs")
	RunLog.new_file()
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string(SITUATIONS))["situations"]
	if not only.is_empty():
		cases = cases.filter(func(c): return only.has(c["id"]))
	var backend: Node = OllamaBackend.new()
	if str(args.get("model", "")) != "":
		backend.model = str(args["model"])
	root.add_child(backend)
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"]:
		printerr("Ollama isn't ready: %s" % warm["error"])
		quit(1)
		return
	var service := NarrationService.new(backend)
	print("Bench '%s': suggestions for %d situations x %d seeds with %s" % [label, cases.size(), seeds.size(), backend.describe()])
	var runs := []
	for case in cases:
		var context: Dictionary = case["context"]
		for s in seeds:
			backend.options = {"temperature": 0.7, "seed": s}
			var here := Suggestions.at_place(context)
			var reply: Dictionary = await backend.ask_json(Suggestions.messages(context), Suggestions.schema(here))
			var got := Suggestions.parse(str(reply.get("text", "")), here) if reply["ok"] else []
			var run := {"id": case["id"], "seed": s, "ms": reply["ms"], "problems": Suggestions.problems(got, context), "suggestions": []}
			print("  %-14s seed %d  %5d ms  %s" % [case["id"], s, reply["ms"], "no problems" if run["problems"].is_empty() else "; ".join(PackedStringArray(run["problems"]))])
			for option in got:
				var state := {"time_of_day": context.get("time_of_day", "day"), "weather": context.get("weather", "clear"), "travel_mode": context.get("travel_mode", ""), "where": context.get("where", ""), "place": case.get("here", {})}
				var result: Dictionary = await service.narrate(option["text"], state)
				var checks := check(option["kind"], result, state)
				run["suggestions"].append({"kind": option["kind"], "text": option["text"], "checks": checks, "ms": result["ms"], "spec_kind": str(result["spec"].get("kind", ""))})
				var missed: Array = checks.keys().filter(func(k): return not checks[k])
				print("      %-8s %-6s %s" % [option["kind"], "ok" if missed.is_empty() else "MISSED", option["text"] + ("" if missed.is_empty() else "  (" + ", ".join(PackedStringArray(missed)) + ")")])
			runs.append(run)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var base := folder.path_join("suggest_%s_%s" % [label, stamp])
	var summary := summarise(label, backend.describe(), runs)
	FileAccess.open(base + ".json", FileAccess.WRITE).store_string(JSON.stringify({"label": label, "runs": runs}, "  ", false))
	FileAccess.open(base + ".md", FileAccess.WRITE).store_string(summary)
	print("")
	print(summary)
	print("Report: %s.md (every run: .json)" % base)
	quit(0)


## A suggestion, narrated: was it what it was meant to be?
static func check(kind: String, result: Dictionary, state: Dictionary) -> Dictionary:
	var spec: Dictionary = result["spec"]
	var checks := {"understood": result["ok"] and result["source"] == "llm"}
	var arrives := str(spec.get("kind", "")) == "arrive"
	match kind:
		"journey":
			checks["goes_on"] = not arrives
		"arrive":
			checks["arrives"] = arrives
		"change":
			checks["changes"] = str(spec.get("time_of_day", {}).get("to", state["time_of_day"])) != str(state["time_of_day"]) or str(spec.get("weather", {}).get("to", state["weather"])) != str(state["weather"])
		"visit_1", "visit_2", "visit_3":
			checks["goes_to_a_thing_there"] = str(spec.get("kind", "")) == "visit" and not bool(spec.get("to", {}).get("new", true))
		"visit_new":
			checks["goes_to_a_new_thing"] = str(spec.get("kind", "")) == "visit" and bool(spec.get("to", {}).get("new", false))
		"odd":
			checks["not_in_kit"] = (result.get("substitutions", []) as Array).any(func(sub): return sub.get("stand_in", false) or str(sub.get("used", "")) == "nothing")
	return checks


static func summarise(label: String, model: String, runs: Array) -> String:
	var lines := ["# Suggestions bench: %s" % label, "", "%s, %s, %d sets." % [model, Time.get_datetime_string_from_system(false, true), runs.size()], ""]
	var times: Array = runs.map(func(r): return int(r["ms"]))
	times.sort()
	var by_check := {}
	var sets_clean := 0
	for run in runs:
		sets_clean += 1 if run["problems"].is_empty() else 0
		for each in run["suggestions"]:
			for k in each["checks"]:
				if not by_check.has(k):
					by_check[k] = [0, 0]
				by_check[k][0] += 1 if each["checks"][k] else 0
				by_check[k][1] += 1
	lines.append("- **Sets with no problems:** %d of %d" % [sets_clean, runs.size()])
	if not times.is_empty():
		lines.append("- **Suggesting took:** median %.1f s, worst %.1f s" % [times[int(times.size() / 2.0)] / 1000.0, times[-1] / 1000.0])
	lines.append("")
	lines.append("| Check | Met |")
	lines.append("|---|---|")
	for k in by_check:
		lines.append("| %s | %d / %d |" % [k, by_check[k][0], by_check[k][1]])
	lines.append("")
	lines.append("| Situation | Seed | ms | Problems | Missed |")
	lines.append("|---|---|---|---|---|")
	for run in runs:
		var missed := []
		for each in run["suggestions"]:
			for k in each["checks"]:
				if not each["checks"][k]:
					missed.append("%s %s" % [each["kind"], k])
		lines.append("| %s | %d | %d | %s | %s |" % [run["id"], run["seed"], run["ms"], "; ".join(PackedStringArray(run["problems"])), ", ".join(PackedStringArray(missed))])
	lines.append("")
	lines.append("## The suggestions")
	for run in runs:
		lines.append("")
		lines.append("**%s, seed %d**" % [run["id"], run["seed"]])
		for each in run["suggestions"]:
			lines.append("- %s: %s" % [each["kind"], each["text"]])
	return "\n".join(PackedStringArray(lines)) + "\n"
