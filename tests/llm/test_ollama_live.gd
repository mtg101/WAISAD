extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## Against the real local models (llama3.1:8b and embeddinggemma through Ollama). Skipped unless
## WAISAD_LLM=1 (tools/run_tests.py --llm sets it), so they never run on GitHub.

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Vectors = preload("res://scripts/util/vectors.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const INN := "As night approached the carriage pulled into an inn, just as the rain started to fall. The innkeeper was a jolly old man, and his wife cooked the meals. A few other travellers were in the inn, and kept to themselves."
## The longest a spec may take once the model's loaded (M0: measured, then tightened in M1).
const SPEC_BUDGET_MS := 30000

var backend: Node


func before_test() -> void:
	backend = auto_free(OllamaBackend.new())
	add_child(backend)


@warning_ignore("unused_parameter")
func test_the_inn_narration_gives_a_schema_valid_spec(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var warm: Dictionary = await backend.warm_up()
	assert_bool(warm["ok"]).override_failure_message("Ollama not ready: %s" % warm["error"]).is_true()
	var service := NarrationService.new(backend)
	var result: Dictionary = await service.narrate(INN, {"time_of_day": "dusk", "weather": "clear", "travel_mode": "road"})
	RunLog.write("live_test", {"test": "inn", "warm_ms": warm["ms"], "ms": result["ms"], "attempts": result["attempts"], "rule_problems": result["rule_problems"]})
	print("Live inn spec: %d ms (%d attempt(s)), model load %d ms, rule problems: %s" % [result["ms"], result["attempts"], warm["ms"], result["rule_problems"]])
	assert_bool(result["ok"]).override_failure_message("%s %s\n%s" % [result["error"], result["schema_problems"], result["raw"]]).is_true()
	assert_str(result["spec"]["kind"]).is_equal("arrive")
	assert_int(result["ms"]).is_less(SPEC_BUDGET_MS)


@warning_ignore("unused_parameter")
func test_embeddings_find_the_nearest_asset(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var catalogue := Catalogue.load_from()
	var descriptions: Array = catalogue["assets"].map(func(a): return a["description"])
	var documents: Array = await backend.embed(descriptions, "document")
	assert_int(documents.size()).is_equal(descriptions.size())
	assert_int((documents[0] as PackedFloat32Array).size()).is_equal(768)
	# (a hovercraft comes out nearest the carriage, a fair match for a vehicle that carries people:
	# printed, not checked)
	var hovercraft: Array = await backend.embed(["a hovercraft"], "query")
	print("Nearest to 'a hovercraft': %s" % catalogue["assets"][Vectors.nearest(hovercraft[0], documents)]["id"])
	for pair in [["a tent", "market_stall"], ["a tavern", "building_inn"], ["a lamp", "lantern"]]:
		var query: Array = await backend.embed([pair[0]], "query")
		var nearest := Vectors.nearest(query[0], documents)
		print("Nearest to '%s': %s" % [pair[0], catalogue["assets"][nearest]["id"]])
		assert_str(catalogue["assets"][nearest]["id"]).override_failure_message("'%s' was nearest to %s" % [pair[0], catalogue["assets"][nearest]["id"]]).is_equal(pair[1])
