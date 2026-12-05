extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Going back: only narration that says it's a return goes back, only to a place it names, and of
## those, the nearest in meaning; never to where the traveller already is.

const Recall = preload("res://scripts/world/recall.gd")
const WorldStore = preload("res://scripts/world/world_store.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

var catalogue := {}
var backend: Node
var store: WorldStore


func before() -> void:
	catalogue = Catalogue.load_from()


func before_test() -> void:
	backend = auto_free(FakeBackend.new())
	add_child(backend)
	store = WorldStore.open("", 1)
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		if fixture["file"] in ["inn_at_nightfall.json", "hamlet_green.json", "woodcutters_clearing.json"]:
			store.add_place(fixture["spec"], fixture["narration"], store.next_seed())


func _id_of(type: String) -> String:
	return store.places().filter(func(p): return p["type"] == type)[0]["id"]


func test_only_a_return_goes_back() -> void:
	assert_bool(Recall.wants_return("We went back to the inn")).is_true()
	assert_bool(Recall.wants_return("Once more we came to the hamlet")).is_true()
	assert_bool(Recall.wants_return("We returned to the clearing")).is_true()
	assert_bool(Recall.wants_return("At dusk we came to an inn by the river")).is_false()
	assert_bool(Recall.wants_return("Before nightfall we reached a backwater hamlet")).is_false()


func test_it_goes_back_only_to_a_place_it_names() -> void:
	var names := func(text: String) -> Array:
		return Recall.candidates(text, store.places(), catalogue).map(func(p): return p["type"])
	assert_array(names.call("We headed back to the inn")).is_equal(["inn"])
	assert_array(names.call("Back to the chapel on the green")).is_equal(["hamlet"])
	assert_array(names.call("We set off back on the road")).is_empty()


func test_the_nearest_in_meaning_is_chosen() -> void:
	var cases := {
		"We rode back to the inn where the innkeeper was so jolly": "inn",
		"We went back to the hamlet with the chapel and the well": "hamlet",
		"Once more we came to the woodcutter's hut in the clearing": "forest_clearing",
	}
	for text in cases:
		var found: Dictionary = await Recall.find(text, store, backend, catalogue)
		assert_str(str(found.get("place", {}).get("type", ""))).override_failure_message(text).is_equal(cases[text])
	assert_dict(await Recall.find("We came to an inn", store, backend, catalogue)).is_empty()


func test_never_back_to_where_you_are() -> void:
	var found: Dictionary = await Recall.find("We went back to the inn", store, backend, catalogue, _id_of("inn"))
	assert_dict(found).is_empty()


func test_places_are_embedded_when_first_looked_for() -> void:
	assert_bool(store.places().all(func(p): return p["embedding"].is_empty())).is_true()
	await Recall.find("Back to the hamlet", store, backend, catalogue)
	assert_int(store.place(_id_of("hamlet"))["embedding"].size()).is_equal(FakeBackend.EMBED_SIZE)
