extends SceneTree
# gdlint: disable=max-line-length
## Busy places told to the live storyteller, headless, as the game reads them (NarrationService.
## read_language, the reply's 3,072 tokens): for each, whether its reply ran out, and if it did, how
## much was kept (cut_reply.gd: the things kept, the characters kept and dropped) or whether it
## wasn't caught at all. The first is the playtest's busy village (23 Dec), not caught twice.
##
## After  --:  [--seed=1]  [--times=2]

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Bench = preload("res://scripts/bench/bench.gd")

const BUSY := [
	"we arrive at a village with two inns facing each other, two pubs and houses round the village square where there's a statue of the Mayor",
	"We come into a market town on market day: stalls of cloth, cheeses and pots crowd the square, a church and a guildhall face each other across it, and drovers drive sheep between the carts.",
	"We reach the harbour, where fishing boats are tied up along the quay, nets dry on frames, a lighthouse stands at the end of the pier and the fish market is busy with gulls.",
	"Our wagon rolls into the fairground: a carousel, striped tents, a juggler on a barrel, food stalls, a ring for horses and crowds everywhere.",
]
const START := {"where": "on the way", "time_of_day": "afternoon", "weather": "clear"}
const BEFORE := {"light": {"sun_height_deg": 30, "sky_colour": "#8fb8e0", "sun_going": "going down", "cloud": 0.3, "haze": 0.1},
	"weather": "clear and still", "heard": {"around": "wheels on the road", "music": ""}}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var times := int(args.get("times", 2))
	RunLog.folder = ProjectSettings.globalize_path("res://logs")
	RunLog.new_file()
	var backend: Node = OllamaBackend.new()
	backend.options = backend.options.merged({"seed": int(args.get("seed", 1))}, true)
	root.add_child(backend)
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"]:
		printerr("Ollama isn't ready: %s" % warm["error"])
		quit(1)
		return
	var service := NarrationService.new(backend)
	var tally := {"whole": 0, "kept": 0, "lost": 0}
	for text in BUSY:
		for i in times:
			var before_log := FileAccess.get_file_as_string(RunLog.path()).length() if FileAccess.file_exists(RunLog.path()) else 0
			var read: Dictionary = await service.read_language(text, START.duplicate(true), BEFORE)
			var answer: Dictionary = read["answer"]
			var how := "kept" if read.get("cut", false) else ("whole" if not answer.is_empty() else "lost")
			tally[how] += 1
			var cut_line := ""
			for line in FileAccess.get_file_as_string(RunLog.path()).substr(before_log).split("\n", false):
				if line.contains("\"event\":\"language_cut\""):
					var event = JSON.parse_string(line)
					cut_line = "  kept %d chars, dropped %d" % [int(event.get("kept_chars", 0)), str(event.get("dropped", "")).length()]
			print("%-6s %5.1f s  %2d things%s  | %s" % [how, int(read.get("ms", 0)) / 1000.0, (answer.get("things", []) as Array).size(), cut_line, text.left(60)])
	print("Whole %d, ran out and kept %d, not caught %d (of %d)" % [tally["whole"], tally["kept"], tally["lost"], BUSY.size() * times])
	quit(0)
