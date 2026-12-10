extends SceneTree
# gdlint: disable=max-line-length
## The narration benchmark (M1): every test narration in data/test_narrations.json, through the
## live model once per seed, each result scored against what it should contain. Writes
## reports/bench/<label>_<time>.json (every run, with its spec) and .md (the summary), and prints
## the summary. Run it with tools/bench.py, which imports first:
##
##   python tools/bench.py                     # seeds 1,2,3, every narration
##   python tools/bench.py --seeds 1 --only hovercraft,station_contact --label tents
##
## Its own logs (and substitutions) go in reports/bench/logs, not the game's.

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Lessons = preload("res://scripts/narration/lessons.gd")

const NARRATIONS := "res://data/test_narrations.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := _args()
	var seeds: Array = Array(str(args.get("seeds", "1,2,3")).split(",")).map(func(s): return int(s))
	var only: Array = Array(str(args.get("only", "")).split(",", false))
	var label := str(args.get("label", "bench"))
	var folder := ProjectSettings.globalize_path("res://reports/bench")
	DirAccess.make_dir_recursive_absolute(folder)
	RunLog.folder = folder.path_join("logs")
	RunLog.new_file()

	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string(NARRATIONS))["narrations"]
	if not only.is_empty():
		cases = cases.filter(func(c): return only.has(c["id"]))
	var backend: Node = OllamaBackend.new()
	root.add_child(backend)
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"]:
		printerr("Ollama isn't ready: %s" % warm["error"])
		quit(1)
		return
	var service := NarrationService.new(backend)
	# Lessons from retries to show, not add to (--lessons=<file>; the game keeps them without showing them): never one made from the bench's narrations.
	if args.has("lessons"):
		Lessons.open(str(args["lessons"]), false, true)
	print("Bench '%s': %d narrations x %d seeds with %s (model loaded in %d ms)" % [label, cases.size(), seeds.size(), backend.describe(), warm["ms"]])
	if args.has("lessons"):
		print("Using %d lessons from %s" % [Lessons.kept.size(), args["lessons"]])

	var runs := []
	for case in cases:
		for s in seeds:
			backend.options = {"temperature": 0.7, "seed": s}
			var result: Dictionary = await service.narrate(case["narration"], case["state"])
			var checks := score(case.get("expect", {}), result)
			runs.append({"id": case["id"], "seed": s, "checks": checks, "result": result})
			var failed: Array = checks.keys().filter(func(k): return not checks[k])
			print("  %-22s seed %d  %5d ms  %d try  %-8s %s" % [case["id"], s, result["ms"], result["attempts"], result["source"], "all met" if failed.is_empty() else "missed: " + ", ".join(PackedStringArray(failed))])

	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var base := folder.path_join("%s_%s" % [label, stamp])
	var summary := summarise(label, backend.describe(), runs)
	FileAccess.open(base + ".json", FileAccess.WRITE).store_string(JSON.stringify({"label": label, "runs": runs}, "  ", false))
	FileAccess.open(base + ".md", FileAccess.WRITE).store_string(summary)
	print("")
	print(summary)
	print("Report: %s.md (every run: .json)" % base)
	quit(0)


## Whether a journey's segments have each expected way, in order: [["fork", "right"], ...], the
## first a feature (or several, "turn|crossroads") and the second its side ("": any).
static func ways_met(ways: Array, spec: Dictionary) -> bool:
	var travel = spec.get("travel", null)
	if not (travel is Dictionary):
		return false
	var segments: Array = travel.get("segments", [])
	var next := 0
	for way in ways:
		var kinds := str(way[0]).split("|")
		var found := false
		for i in range(next, segments.size()):
			if kinds.has(str(segments[i].get("feature", ""))) and (str(way[1]) == "" or str(segments[i].get("side", "")) == str(way[1])):
				next = i + 1
				found = true
				break
		if not found:
			return false
	return true


## Each expectation met or not: {"valid": bool, "kind": bool, ...}. Always "valid" (the model's
## own spec fit the schema: no fallback) and, for an arrival, "implied" and "twist".
static func score(expect: Dictionary, result: Dictionary) -> Dictionary:
	var spec: Dictionary = result["spec"]
	var checks := {"valid": result["ok"] and result["source"] == "llm"}
	if expect.has("kind"):
		checks["kind"] = str(spec.get("kind", "")) == expect["kind"]
	if expect.has("place"):
		checks["place"] = spec.get("place", {}) is Dictionary and str(spec.get("place", {}).get("type", "")) == expect["place"]
	if expect.has("mode"):
		checks["mode"] = spec.get("travel", {}) is Dictionary and str(spec.get("travel", {}).get("mode", "")) == expect["mode"]
	if expect.has("time"):
		checks["time"] = str(spec.get("time_of_day", {}).get("to", "")) == expect["time"]
	if expect.has("weather"):
		checks["weather"] = str(expect["weather"]).split("|").has(str(spec.get("weather", {}).get("to", "")))
	if expect.has("build"):
		var built := Coverage.built(spec)
		# "made:tent": a stand-in designed for what was said counts (M11: the tents a market stall stood for are designed as tents).
		for sub in result["substitutions"]:
			if sub.get("stand_in", false):
				for w in Coverage.words(str(sub["asked"])):
					built["made:" + w] = true
		checks["build"] = (expect["build"] as Array).all(func(group): return (group as Array).any(func(a): return built.has(a)))
	if expect.has("not_built"):
		var made := Coverage.built(spec)
		checks["not_built"] = not (expect["not_built"] as Array).any(func(a): return made.has(a))
	if expect.has("visit"):
		var to = spec.get("to", {})
		checks["visit"] = to is Dictionary and bool(to.get("new", false)) == bool(expect["visit"]["new"]) and (expect["visit"]["asset"] as Array).has(str(to.get("asset", "")))
	if expect.has("ways"):
		checks["ways"] = ways_met(expect["ways"], spec)
	if expect.has("asked"):
		var asked: Array = []
		for sub in result["substitutions"]:
			asked.append_array(Coverage.words(str(sub["asked"])))
		checks["asked"] = (expect["asked"] as Array).all(func(w): return asked.has(Coverage.stem(str(w))))
	if str(spec.get("kind", "")) == "arrive" and result["source"] == "llm":
		checks["implied"] = (spec.get("place", {}).get("features", []) as Array).any(func(f): return f.get("implied", false))
		checks["twist"] = str(spec.get("twist", "")).strip_edges() != ""
	checks["clean"] = result["rule_problems"].is_empty() and result["coverage_problems"].is_empty()
	return checks


static func summarise(label: String, model: String, runs: Array) -> String:
	var lines := ["# Bench: %s" % label, "", "%s, %s, %d runs." % [model, Time.get_datetime_string_from_system(false, true), runs.size()], ""]
	var times: Array = runs.map(func(r): return int(r["result"]["ms"]))
	times.sort()
	var met := 0
	var total := 0
	var by_check := {}
	for run in runs:
		for k in run["checks"]:
			total += 1
			met += 1 if run["checks"][k] else 0
			if not by_check.has(k):
				by_check[k] = [0, 0]
			by_check[k][0] += 1 if run["checks"][k] else 0
			by_check[k][1] += 1
	var retried := runs.filter(func(r): return r["result"]["attempts"] > 1).size()
	var fallbacks := runs.filter(func(r): return r["result"]["source"] == "fallback").size()
	lines.append("- **Expectations met:** %d of %d (%d%%)" % [met, total, roundi(100.0 * met / max(total, 1))])
	lines.append("- **Latency:** median %.1f s, worst %.1f s (all attempts)" % [times[int(times.size() / 2.0)] / 1000.0, times[-1] / 1000.0])
	lines.append("- **Retried:** %d of %d; **fell back to keywords:** %d" % [retried, runs.size(), fallbacks])
	lines.append("")
	lines.append("| Check | Met |")
	lines.append("|---|---|")
	for k in by_check:
		lines.append("| %s | %d / %d |" % [k, by_check[k][0], by_check[k][1]])
	lines.append("")
	lines.append("| Narration | Seed | ms | Tries | Source | Missed |")
	lines.append("|---|---|---|---|---|---|")
	for run in runs:
		var missed: Array = run["checks"].keys().filter(func(k): return not run["checks"][k])
		lines.append("| %s | %d | %d | %d | %s | %s |" % [run["id"], run["seed"], run["result"]["ms"], run["result"]["attempts"], run["result"]["source"], ", ".join(PackedStringArray(missed))])
	return "\n".join(PackedStringArray(lines)) + "\n"


static func _args() -> Dictionary:
	var out := {}
	var user := OS.get_cmdline_user_args()
	var i := 0
	while i < user.size():
		var arg := user[i].trim_prefix("--")
		if "=" in arg:
			out[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
		elif i + 1 < user.size() and not user[i + 1].begins_with("--"):
			out[arg] = user[i + 1]
			i += 1
		else:
			out[arg] = true
		i += 1
	return out
