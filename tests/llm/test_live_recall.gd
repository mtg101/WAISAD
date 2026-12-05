extends GdUnitTestSuite
# gdlint: disable=max-line-length
# (gdUnit4 reads do_skip and skip_reason by name, so they keep those names)
# gdlint: disable=unused-argument
## M6, live: with the real embedding model, narration going back finds the right place, even
## between two inns told apart only by what was said about them. Skipped unless WAISAD_LLM=1
## (tools/run_tests.py --llm).

const OllamaBackend = preload("res://scripts/llm/ollama_backend.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Recall = preload("res://scripts/world/recall.gd")
const WorldStore = preload("res://scripts/world/world_store.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

## Places: [fixture whose spec is built, what was said when it was made].
const PLACES := {
	"river_inn": ["inn_at_nightfall", "At nightfall we reached an inn on the river bank, its lamps shining on the water."],
	"hill_inn": ["inn_at_nightfall", "High on the bare hills we found a lonely inn with a stable, wind howling round it."],
	"hamlet": ["hamlet_green", "We came down into a hamlet with a chapel and a well on its green."],
	"clearing": ["woodcutters_clearing", "In the dark pines was a clearing where a woodcutter had his hut."],
}
## Narration going back: the place it should find.
const RETURNS := {
	"We went back to the inn by the water.": "river_inn",
	"We rode back up onto the windy hills to that lonely inn.": "hill_inn",
	"Once more we came to the little hamlet and its chapel.": "hamlet",
	"We returned to the woodcutter's hut among the pines.": "clearing",
}

var backend: Node


func before_test() -> void:
	backend = auto_free(OllamaBackend.new())
	add_child(backend)


@warning_ignore("unused_parameter")
func test_going_back_finds_the_right_place(do_skip = OS.get_environment("WAISAD_LLM") != "1", skip_reason = "live LLM tests: run with --llm") -> void:
	var catalogue := Catalogue.load_from()
	var specs := {}
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		specs[str(fixture["file"]).trim_suffix(".json")] = fixture["spec"]
	var store: WorldStore = WorldStore.open("", 1)
	var names := {}
	for key in PLACES:
		var made: Dictionary = store.add_place(specs[PLACES[key][0]], PLACES[key][1], store.next_seed())
		names[made["id"]] = key
	for text in RETURNS:
		var found: Dictionary = await Recall.find(text, store, backend, catalogue)
		var got: String = names.get(found.get("place", {}).get("id", ""), "nothing")
		prints("  Back:", text, "->", got, "(%.3f of %d)" % [found.get("score", 0.0), found.get("candidates", 0)])
		assert_str(got).override_failure_message("'%s' found %s" % [text, got]).is_equal(RETURNS[text])
