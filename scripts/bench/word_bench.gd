extends SceneTree
# gdlint: disable=max-line-length
## The word book bench: for each narration in data/word_book_words.json, once per seed, the live
## storyteller is asked what its words are (WordBook.learn, the book empty each time), and each
## answer is scored against what the word is there. Two mistakes matter most: something to build
## called not a thing (it would never be built), and a word that only describes or does called a
## thing, a person, part of the way or a place (the checks would want it built or gone to). Writes
## reports/bench/words_<label>_<time>.json and .md, and prints the summary. Run it with
## tools/bench.py --words, which imports first.

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const WordBook = preload("res://scripts/spec/word_book.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Bench = preload("res://scripts/bench/bench.gd")

const WORDS := "res://data/word_book_words.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var seeds: Array = Array(str(args.get("seeds", "1,2,3")).split(",")).map(func(s): return int(s))
	var only: Array = Array(str(args.get("only", "")).split(",", false))
	var label := str(args.get("label", "words"))
	var folder := ProjectSettings.globalize_path("res://reports/bench")
	DirAccess.make_dir_recursive_absolute(folder)
	RunLog.folder = folder.path_join("logs")
	RunLog.new_file()
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string(WORDS))["cases"]
	if not only.is_empty():
		cases = cases.filter(func(c): return only.has(c["id"]))
	var backend: Node = OllamaBackend.new()
	root.add_child(backend)
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"]:
		printerr("Ollama isn't ready: %s" % warm["error"])
		quit(1)
		return
	print("Bench '%s': the word book on %d narrations x %d seeds with %s" % [label, cases.size(), seeds.size(), backend.describe()])
	var runs := []
	for case in cases:
		var want: Dictionary = case["words"]
		for s in seeds:
			backend.options = {"temperature": 0.7, "seed": s}
			WordBook.open("")
			var started := Time.get_ticks_msec()
			var got: Dictionary = await WordBook.learn(backend, str(case["narration"]), want.keys())
			var answers := {}
			for word in want:
				answers[word] = str(got.get(word, "none"))
			var wrong: Array = want.keys().filter(func(w): return answers[w] != want[w])
			runs.append({"id": case["id"], "seed": s, "ms": Time.get_ticks_msec() - started, "want": want, "got": answers})
			print("  %-16s seed %d  %d of %d  %s" % [case["id"], s, want.size() - wrong.size(), want.size(), ", ".join(PackedStringArray(wrong.map(func(w): return "%s %s (not %s)" % [w, answers[w], want[w]])))])
	WordBook.open("")
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var base := folder.path_join("words_%s_%s" % [label, stamp])
	var summary := summarise(label, backend.describe(), runs)
	FileAccess.open(base + ".json", FileAccess.WRITE).store_string(JSON.stringify({"label": label, "runs": runs}, "  ", false))
	FileAccess.open(base + ".md", FileAccess.WRITE).store_string(summary)
	print("")
	print(summary)
	print("Report: %s.md (every run: .json)" % base)
	quit(0)


## What the answers came to: right overall and by kind, the two mistakes that matter, and each
## word that was ever wrong.
static func summarise(label: String, model: String, runs: Array) -> String:
	var right := 0
	var total := 0
	var by_kind := {}
	var lost := 0
	var builds := 0
	var describers := 0
	var describers_wrong := 0
	var wrong_words := {}
	for run in runs:
		for word in run["want"]:
			var want := str(run["want"][word])
			var got := str(run["got"][word])
			total += 1
			if not by_kind.has(want):
				by_kind[want] = [0, 0]
			by_kind[want][1] += 1
			if got == want:
				right += 1
				by_kind[want][0] += 1
			else:
				var key := "%s (%s)" % [word, want.replace("_", " ")]
				if not wrong_words.has(key):
					wrong_words[key] = []
				wrong_words[key].append(got.replace("_", " "))
			if want == "not_thing":
				describers += 1
				describers_wrong += 1 if got != "not_thing" and got != "none" else 0
			else:
				builds += 1
				lost += 1 if got == "not_thing" else 0
	var lines := ["# Word book bench: %s" % label, "", "%s, %s, %d askings." % [model, Time.get_datetime_string_from_system(false, true), runs.size()], ""]
	lines.append("- **Right:** %d of %d (%d%%)" % [right, total, roundi(100.0 * right / max(total, 1))])
	lines.append("- **Something to build or go to, called not a thing:** %d of %d" % [lost, builds])
	lines.append("- **A word that only describes or does, called something to build or go to:** %d of %d" % [describers_wrong, describers])
	lines.append("")
	lines.append("| Is | Right |")
	lines.append("|---|---|")
	for kind in by_kind:
		lines.append("| %s | %d / %d |" % [str(kind).replace("_", " "), by_kind[kind][0], by_kind[kind][1]])
	lines.append("")
	lines.append("## Words it got wrong (what it said, each time)")
	lines.append("")
	var keys := wrong_words.keys()
	keys.sort()
	for key in keys:
		lines.append("- %s: %s" % [key, ", ".join(PackedStringArray(wrong_words[key]))])
	return "\n".join(PackedStringArray(lines)) + "\n"
