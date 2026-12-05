extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Things a place's narration named that the kit has nothing for (M9) get a stand-in of about the
## right size, so they're laid out and built, and their made shapes have somewhere to go: a tower
## a building's size, a gallows a structure's, a lantern-sized thing a prop's. Journeys are left
## alone, and the stand-in's size never comes from the nearest piece in meaning.

const StandIns = preload("res://scripts/spec/stand_ins.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")


func after_test() -> void:
	FakeBackend.scripted = []


func test_the_size_of_a_thing_from_its_words() -> void:
	assert_str(StandIns.size_of("ruined tower")).is_equal("building")
	assert_str(StandIns.size_of("lighthouse")).is_equal("building")
	assert_str(StandIns.size_of("farmhouse")).is_equal("building")
	assert_str(StandIns.size_of("gallows")).is_equal("structure")
	assert_str(StandIns.size_of("standing stone")).is_equal("structure")
	assert_str(StandIns.size_of("scarecrow")).is_equal("prop")
	assert_str(StandIns.size_of("beehive")).is_equal("prop")


func test_things_built_as_nothing_get_a_stand_in_in_a_place() -> void:
	var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [{"id": "chapel", "asset": "building_chapel", "implied": false, "relations": []}]}}
	var subs := [
		{"asked": "ruined tower", "used": "nothing", "how": "detected", "nearest": "building_chapel", "closeness": 0.45},
		{"asked": "lighthouse", "used": "nothing", "how": "detected", "nearest": "lantern", "closeness": 0.508},
		{"asked": "scarecrow", "used": "nothing", "how": "detected"},
		{"asked": "dull grey", "used": "nothing", "how": "detected"},
		{"asked": "tents", "used": "market_stall", "how": "declared"},
	]
	var added := StandIns.add(spec, subs)
	assert_array(added.map(func(f): return [f["id"], f["asset"]])).is_equal([["ruined_tower", "building_hut"], ["lighthouse", "building_hut"], ["scarecrow", "crate"]])
	assert_int(spec["place"]["features"].size()).is_equal(4)
	# Marked as stood in for; colours and kit pieces left alone.
	assert_str(subs[0]["used"]).is_equal("building_hut")
	assert_bool(subs[0]["stand_in"]).is_true()
	assert_str(subs[3]["used"]).is_equal("nothing")
	assert_str(subs[4]["used"]).is_equal("market_stall")
	# Not twice.
	assert_array(StandIns.add(spec, [{"asked": "ruined tower", "used": "nothing"}])).is_empty()


func test_a_journey_gets_no_stand_ins() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": []}}
	assert_array(StandIns.add(spec, [{"asked": "ruined tower", "used": "nothing"}])).is_empty()


func test_a_narrated_place_with_a_ruined_tower_lays_it_out() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var service := NarrationService.new(backend)
	var said := "By noon the road dropped into a little hamlet with a chapel and a well on the green, and a ruined tower above it."
	# The hamlet fixture's reply, with this narration as what was meant (its own doesn't name the tower).
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/canned/hamlet_green.json"))["spec"]
	spec["meant"] = said
	FakeBackend.scripted = [JSON.stringify(spec, "", false)]
	var result: Dictionary = await service.narrate(said, {"time_of_day": "dusk", "weather": "clear"})
	assert_bool(result["ok"]).is_true()
	var features: Array = result["spec"]["place"]["features"]
	assert_array(features.map(func(f): return f["id"])).contains(["ruined_tower"])
	var plan := Layout.plan(result["spec"]["place"], Catalogue.load_from(), 1)
	assert_array(plan["placements"].map(func(p): return p["id"])).contains(["ruined_tower"])
