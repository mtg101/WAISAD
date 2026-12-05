extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## M4's "done when", live: one narration for each of the four place types, told to the real model,
## comes back as an arrival of that type and is laid out and built with every feature placed (or
## a reason it couldn't be). Skipped unless WAISAD_LLM=1 (tools/run_tests.py --llm).

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const START := {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"}
## One narration per place type, from data/test_narrations.json.
const IDS := {"inn": "inn_at_nightfall", "hamlet": "hamlet_green", "river_crossing": "hovercraft", "forest_clearing": "woodcutters_clearing"}

var backend: Node


func before_test() -> void:
	backend = auto_free(OllamaBackend.new())
	add_child(backend)


@warning_ignore("unused_parameter")
func test_each_place_type_builds_from_live_narration(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var warm: Dictionary = await backend.warm_up()
	assert_bool(warm["ok"]).override_failure_message("Ollama not ready: %s" % warm["error"]).is_true()
	var service := NarrationService.new(backend)
	var narrations := {}
	for each in JSON.parse_string(FileAccess.get_file_as_string("res://data/test_narrations.json"))["narrations"]:
		narrations[each["id"]] = each["narration"]
	for type in IDS:
		var result: Dictionary = await service.narrate(narrations[IDS[type]], START)
		var spec: Dictionary = result["spec"]
		assert_str(str(spec.get("kind", ""))).override_failure_message("%s came back as %s" % [IDS[type], spec.get("kind", "nothing")]).is_equal("arrive")
		if spec.get("kind", "") != "arrive":
			continue
		assert_str(str(spec["place"]["type"])).is_equal(type)
		var made := PlaceBuilder.lay_out_and_build(spec["place"], service.catalogue, 1)
		var plan: Dictionary = made["plan"]
		var node: Node3D = auto_free(made["node"])
		for feature in spec["place"]["features"]:
			var placed: bool = plan["placements"].any(func(p): return p["id"] == feature["id"])
			var explained: bool = plan["problems"].any(func(p): return str(p).begins_with(str(feature["id"]) + ":"))
			assert_bool(placed or explained).override_failure_message("%s: %s neither placed nor explained" % [type, feature["id"]]).is_true()
		assert_int(node.get_child_count()).is_greater(4)
		RunLog.write("live_test", {"test": "place_" + type, "ms": result["ms"], "placements": plan["placements"].size(), "problems": plan["problems"]})
		print("Live %s: %d placements, problems: %s" % [type, plan["placements"].size(), plan["problems"]])
