extends SceneTree
# gdlint: disable=max-line-length
## The suggestions' questions and checks, as the game asks and checks them (suggestions.gd), for
## tools/suggest_data.py: the question for each context, so Claude can answer it word for word as
## the game would ask, and the checks on each answer, so only good ones are learned. Headless.
##
##   godot --headless --path . -s tools/suggest_prompts.gd -- --contexts=<json> --out=<json>
##
## <contexts>: [{"id", "context", "answer"?}]. Writes [{"id", "here", "kinds", "messages", "schema",
## "problems"?}]: problems only where an answer was given.

const Suggestions = preload("res://scripts/narration/suggestions.gd")
const Bench = preload("res://scripts/bench/bench.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("contexts", ""))))
	var out := []
	for item in items:
		var context: Dictionary = item["context"]
		var here := Suggestions.at_place(context)
		var row := {"id": item["id"], "here": here, "kinds": Suggestions.kinds_for(here), "messages": Suggestions.messages(context), "schema": Suggestions.schema(here)}
		if item.has("answer"):
			var got := Suggestions.parse(JSON.stringify(item["answer"]), here)
			row["problems"] = Suggestions.problems(got, context)
		out.append(row)
	var file := FileAccess.open(str(args.get("out", "")), FileAccess.WRITE)
	file.store_string(JSON.stringify(out, " "))
	file.close()
	quit(0)
