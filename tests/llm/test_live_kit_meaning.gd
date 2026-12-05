extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## M9, live: with the real embedding model, words the catalogue's lists don't know are matched to
## the kit by meaning as the game asks (the bare word): close ones as their entry, things the kit
## hasn't got not at all. Skipped unless WAISAD_LLM=1 (tools/run_tests.py --llm).

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const KitMeaning = preload("res://scripts/spec/kit_meaning.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

## Words that should count as an entry.
const SURE := {"hovel": "building_hut", "wharf": "jetty", "woodshed": "building_hut", "waymarker": "signpost", "spruce": "tree_pine"}
## Words for things the kit hasn't got: none may count as an entry.
const NOTHING := ["dragon", "castle", "robot", "piano", "elephant", "submarine", "volcano", "lighthouse", "horse", "beehive"]

var backend: Node


func before_test() -> void:
	backend = auto_free(OllamaBackend.new())
	add_child(backend)


@warning_ignore("unused_parameter")
func test_close_words_count_and_strange_things_dont(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var meaning := KitMeaning.new(backend, Catalogue.load_from())
	var found: Dictionary = await meaning.meanings(SURE.keys() + NOTHING)
	var report := []
	for word in found:
		report.append("%s -> %s %.3f%s" % [word, found[word]["asset"], found[word]["closeness"], " SURE" if found[word]["sure"] else ""])
	print("\n".join(PackedStringArray(report)))
	var right := 0
	for word in SURE:
		right += int(found[word]["sure"] and found[word]["asset"] == SURE[word])
	assert_int(right).override_failure_message("sure: %s" % [report]).is_greater_equal(4)
	for word in NOTHING:
		assert_bool(found[word]["sure"]).override_failure_message("%s counted as %s (%.3f)" % [word, found[word]["asset"], found[word]["closeness"]]).is_false()
