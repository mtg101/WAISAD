extends SceneTree
# gdlint: disable=max-line-length
## Telling a place with things the kit hasn't got, as the game does (M11), headless: each place
## narration in data/make_tests.json's "places" is told to the live storyteller, what it stands in
## for is designed (StandInDesigns), and the place is laid out and built. Says, for each, what was
## stood in for, designed (family, parts, problems, seconds) and built from its design, and writes
## <out>/<id>.json: the narration, the spec, the designs, and a "made" in compose_try's form, so
## compose.tscn can show each design (python tools/compose_try.py --shots-only).
##
## After  --:  --out=<folder>  [--only=<id,id>]  [--seed=1]

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const StandInDesigns = preload("res://scripts/make/stand_in_designs.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Bench = preload("res://scripts/bench/bench.gd")

const START := {"time_of_day": "day", "weather": "clear", "travel_mode": "road"}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Bench._args()
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/make_tests.json"))["places"]
	var only := str(args.get("only", "")).split(",", false)
	var folder := str(args.get("out", "reports/play_try"))
	DirAccess.make_dir_recursive_absolute(folder)
	var backend: Node = OllamaBackend.new()
	root.add_child(backend)
	var warm: Dictionary = await backend.warm_up()
	if not warm["ok"]:
		printerr("Ollama isn't ready: %s" % warm["error"])
		quit(1)
		return
	var service := NarrationService.new(backend)
	var catalogue := Catalogue.load_from()
	for id in places:
		if not only.is_empty() and not only.has(id):
			continue
		var text := str(places[id])
		print("%s: %s" % [id, text])
		MadeShapes.designs = {}
		var started := Time.get_ticks_msec()
		var result: Dictionary = await service.narrate(text, START)
		var told := (Time.get_ticks_msec() - started) / 1000.0
		var spec: Dictionary = result.get("spec", {})
		var stood: Array = result.get("substitutions", []).filter(func(s): return s.get("stand_in", false)).map(func(s): return str(s["asked"]))
		var missed: Array = result.get("substitutions", []).filter(func(s): return str(s.get("used", "")) == "nothing" and not s.get("stand_in", false)).map(func(s): return str(s["asked"]))
		print("    told in %.1f s: %s; stood in for: %s; built as nothing: %s" % [told, spec.get("kind", "?"), ", ".join(PackedStringArray(stood)), ", ".join(PackedStringArray(missed))])
		started = Time.get_ticks_msec()
		await StandInDesigns.make(backend, null, result.get("substitutions", []), text, func(what, words): print("    %s: %s" % [what, words]))
		var designing := (Time.get_ticks_msec() - started) / 1000.0
		for words in MadeShapes.designs:
			var design: Dictionary = MadeShapes.designs[words]
			print("      %-20s %-10s %2d parts of its own" % [words, design.get("family", "none"), design.get("parts", []).size()])
		var built := []
		if spec.get("kind", "") == "arrive":
			var plan := Layout.plan(spec["place"], catalogue, 1)
			var place: Node3D = PlaceBuilder.build(plan, catalogue)
			built = place.get_children().filter(func(n): return n.has_meta("made_shape")).map(func(n): return str(n.name))
			place.free()
		print("    designed in %.1f s; built from designs: %s" % [designing, ", ".join(PackedStringArray(built))])
		var things := {}
		for words in MadeShapes.designs:
			things[words] = MadeShapes.designs[words]
		var made := {"narration": text, "scene": {"ground": "grass", "ground_colour": "#5a7a3a", "water": 0, "water_colour": "#304050", "time_of_day": "day", "weather": "clear",
			"things": things.keys().map(func(w): return {"name": w, "looks_like": w, "count": 1, "arrangement": "one", "size_m": StandInDesigns.SIZES[StandInDesigns.StandIns.size_of(w)]})},
			"things": things}
		FileAccess.open(folder.path_join(id + ".json"), FileAccess.WRITE).store_string(JSON.stringify({"narration": text, "spec": spec, "told_s": told, "designing_s": designing,
			"stood_in": stood, "nothing": missed, "built": built, "made": made}, "  ", false))
	quit(0)
