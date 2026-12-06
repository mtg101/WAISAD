extends SceneTree
# gdlint: disable=max-line-length
## The "make anything" try-out's designing (tools/compose_try.py runs it headless): each test
## narration designed by the live storyteller (Designer), written to <out>/<id>.json.
##
## After  --:  --tests=<tests.json: {id: narration}>  --out=<folder>  [--seed=1]

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const Designer = preload("res://scripts/make/designer.gd")
const Bench = preload("res://scripts/bench/bench.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var tests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("tests", ""))))
	var folder := str(args.get("out", ""))
	var backend: Node = OllamaBackend.new()
	root.add_child(backend)
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"]:
		printerr("Ollama isn't ready: %s" % warm["error"])
		quit(1)
		return
	backend.options = {"temperature": 0.4, "seed": int(args.get("seed", 1))}
	for id in tests:
		print("%s: %s" % [id, tests[id]])
		var made: Dictionary = await Designer.design(backend, str(tests[id]))
		for name in made["things"]:
			var wrong: Array = made["problems"][name]
			print("    %-24s %2d parts  %4.1f s  %d tries  %s" % [name.left(24), made["things"][name].get("parts", []).size(), made["seconds"][name], made["tries"][name], "ok" if wrong.is_empty() else "; ".join(PackedStringArray(wrong))])
		FileAccess.open(folder.path_join(id + ".json"), FileAccess.WRITE).store_string(JSON.stringify(made, "  ", false))
	quit(0)
