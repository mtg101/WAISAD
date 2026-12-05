extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Canon: what's saved comes back the same, a place rebuilt from it is laid out the same, each new
## place has a seed of its own, and the way back is the road since, in reverse.

const WorldStore = preload("res://scripts/world/world_store.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

const PATH := "user://test_world_store/world.json"

var catalogue := {}


func before() -> void:
	catalogue = Catalogue.load_from()


func after_test() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func _spec(fixture_name: String) -> Dictionary:
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		if fixture["file"] == fixture_name + ".json":
			return fixture["spec"]
	return {}


func _segment(feature: String, passing: Array = []) -> Dictionary:
	return {"feature": feature, "scenery": ["meadow"], "passing": passing}


func test_what_is_saved_comes_back() -> void:
	var store: WorldStore = WorldStore.open(PATH, 7)
	store.set_state({"time_of_day": "night", "weather": "rain", "travel_mode": ""})
	store.add_road([_segment("bridge", ["bridge_stone"])])
	var inn: Dictionary = store.add_place(_spec("inn_at_nightfall"), "an inn", store.next_seed())
	store.visit(inn["id"])
	store.set_embedding(inn["id"], PackedFloat32Array([0.5, -0.25]))
	var again: WorldStore = WorldStore.open(PATH, 99)
	assert_int(again.world_seed()).is_equal(7)
	assert_dict(again.data["state"]).is_equal({"time_of_day": "night", "weather": "rain", "travel_mode": ""})
	assert_array(again.places().map(func(p): return p["id"])).is_equal([inn["id"]])
	assert_array(again.place(inn["id"])["embedding"]).is_equal([0.5, -0.25])
	assert_str(again.data["visits"][0]["route"][0]["feature"]).is_equal("bridge")
	assert_bool(again.is_new()).is_false()
	assert_bool(WorldStore.open(PATH + ".none", 3).is_new()).is_true()


func test_a_place_from_canon_is_laid_out_the_same() -> void:
	var store: WorldStore = WorldStore.open(PATH, 4)
	for fixture_name in ["inn_at_nightfall", "hamlet_green", "woodcutters_clearing"]:
		var spec := _spec(fixture_name)
		var made: Dictionary = store.add_place(spec, fixture_name, store.next_seed())
		var first := Layout.plan(spec["place"], catalogue, int(made["seed"]))
		var kept: Dictionary = WorldStore.open(PATH, 0).place(made["id"])
		var again := Layout.plan(kept["spec"], catalogue, int(kept["seed"]))
		assert_array(again["placements"]).override_failure_message(fixture_name).is_equal(first["placements"])
		assert_dict(again["terrain"]).is_equal(first["terrain"])


func test_each_new_place_has_a_seed_of_its_own() -> void:
	var store: WorldStore = WorldStore.open("", 4)
	var spec := _spec("inn_at_nightfall")
	var one: Dictionary = store.add_place(spec, "", store.next_seed())
	var two: Dictionary = store.add_place(spec, "", store.next_seed())
	assert_int(int(one["seed"])).is_not_equal(int(two["seed"]))
	var a := Layout.plan(spec["place"], catalogue, int(one["seed"]))
	var b := Layout.plan(spec["place"], catalogue, int(two["seed"]))
	assert_array(a["placements"]).is_not_equal(b["placements"])


func test_the_way_back_is_the_road_since_in_reverse() -> void:
	var store: WorldStore = WorldStore.open("", 1)
	var inn: Dictionary = store.add_place(_spec("inn_at_nightfall"), "", 1)
	store.visit(inn["id"])
	store.add_road([_segment("crossroads"), _segment("bridge", ["bridge_stone"])])
	var hamlet: Dictionary = store.add_place(_spec("hamlet_green"), "", 2)
	store.visit(hamlet["id"])
	store.add_road([_segment("hill_crest", ["shrine"])])
	var back := store.route_back(inn["id"])
	assert_array(back.map(func(s): return s["feature"])).is_equal(["hill_crest", "bridge", "crossroads"])
	assert_array(store.route_back(hamlet["id"]).map(func(s): return s["feature"])).is_equal(["hill_crest"])
	assert_array(store.route_back("place_99")).is_empty()
	for i in 12:
		store.add_road([_segment("straight")])
	assert_int(store.route_back(inn["id"]).size()).is_equal(WorldStore.ROUTE_MOST)
	assert_str(store.route_back(inn["id"])[-1]["feature"]).is_equal("crossroads")


func test_the_way_back_keeps_how_each_stretch_was_travelled() -> void:
	var store: WorldStore = WorldStore.open("", 1)
	var inn: Dictionary = store.add_place(_spec("inn_at_nightfall"), "", 1)
	store.visit(inn["id"])
	store.add_road([_segment("straight")], "river")
	store.add_road([{"feature": "tunnel", "scenery": [], "passing": [], "mode": "rail"}])
	var back := store.route_back(inn["id"])
	assert_array(back.map(func(s): return s["mode"])).is_equal(["rail", "river"])
