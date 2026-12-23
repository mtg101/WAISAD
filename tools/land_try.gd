extends SceneTree
# gdlint: disable=max-line-length
## The land's shape as the live storyteller says it, headless, as the game reads it (NarrationService.
## read_language): narrations of hills, valleys and brows, and each ground's lie and rise_m, the
## numbers SceneLand draws. A count at the end: how many grounds rise or fall at all (the words are
## read by eye).
##
## After  --:  [--seed=1]  [--times=1]

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Bench = preload("res://scripts/bench/bench.gd")

const HILLY := [
	"The lane climbs steeply up the side of a long green hill, with sheep grazing the slope above us.",
	"We drop down into a deep wooded valley, the hillsides rising high on either hand.",
	"The road runs along the top of a ridge, the land falling away to fields far below on the left.",
	"We ride through gently rolling farmland, low swells of pasture and hedges rising and dipping round us.",
	"Ahead the road climbs to a brow, and beyond it nothing but sky.",
	"We walk across a flat marsh, reeds and pools stretching level to the horizon.",
]
const START := {"where": "on the way", "time_of_day": "afternoon", "weather": "clear"}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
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
	var grounds := 0
	var shaped := 0
	for text in HILLY:
		for i in int(args.get("times", 1)):
			var answer: Dictionary = (await service.read_language(text, START.duplicate(true)))["answer"]
			print(text.left(70))
			for g in answer.get("ground", []):
				grounds += 1
				var rise := float(g.get("rise_m", 0.0))
				var lie := str(g.get("lie", ""))
				shaped += 1 if absf(rise) >= 0.5 else 0
				print("    %-18s %-30s %6.1f m  (%s)" % [str(g.get("where", "")), lie.left(30), rise, str(g.get("surface", {}).get("what", "")).left(30)])
	print("Grounds %d: rising or falling %d" % [grounds, shaped])
	quit(0)
