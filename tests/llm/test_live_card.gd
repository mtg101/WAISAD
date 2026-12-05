extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## M9, live: the game reads the real graphics card (nvidia-smi) and what Ollama has loaded, and
## gets the embedding model ready through the models' manager: loaded, all of it on the card.
## Skipped unless WAISAD_LLM=1 (tools/run_tests.py --llm).

const Card = preload("res://scripts/llm/card.gd")
const Models = preload("res://scripts/llm/models.gd")
const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")

var card: Card
var models: Models
var backend: Node


func before_test() -> void:
	card = auto_free(Card.new())
	add_child(card)
	models = auto_free(Models.new())
	add_child(models)
	models.card = card
	backend = auto_free(OllamaBackend.new())
	add_child(backend)


@warning_ignore("unused_parameter")
func test_the_card_and_ollama_are_read_and_a_model_made_ready(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var mem := card.memory()
	assert_bool(mem["ok"]).override_failure_message(str(mem["error"])).is_true()
	assert_int(mem["total_mb"]).is_greater(4000)
	assert_int(mem["used_mb"]).is_between(1, mem["total_mb"])
	var warm := func() -> Dictionary:
		var vectors: Array = await backend.embed(["a lantern"], "query")
		return {"ok": not vectors.is_empty(), "error": "" if not vectors.is_empty() else "no embedding"}
	var result: Dictionary = await models.ready_for("embedder", warm)
	assert_bool(result["ok"]).override_failure_message(str(result["error"])).is_true()
	var there: Dictionary = await card.loaded()
	assert_bool(there["ok"]).is_true()
	var entry := Card.find(there["models"], "embeddinggemma")
	assert_dict(entry).is_not_empty()
	assert_int(entry["card_mb"]).is_equal(entry["mb"])
