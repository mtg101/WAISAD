extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Does the world match the words: things named but not built, features built from the wrong
## asset, and substitutions the model didn't own up to. The cases are from the first play (5 Dec).

const Coverage = preload("res://scripts/spec/coverage.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

var catalogue: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()


func _arrival(features: Array, props: Array = [], substitutions: Array = []) -> Dictionary:
	return {"kind": "arrive", "place": {"type": "inn", "features": features, "props": props, "people_hints": []}, "substitutions": substitutions}


func _feature(id: String, asset: String) -> Dictionary:
	return {"id": id, "asset": asset, "implied": false, "relations": []}


func test_words_are_stemmed_and_as_well_isnt_a_well() -> void:
	assert_array(Coverage.words("The Stables, ponies and churches")).is_equal(["the", "stable", "pony", "and", "church"])
	assert_array(Coverage.words("we ate as well")).is_equal(["we", "ate"])


func test_a_named_thing_that_isnt_built_is_missing() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("lantern", "lantern")])
	var found := Coverage.check("The carriage pulled into an inn.", spec, catalogue)
	assert_array(found["missing"]).is_equal(["carriage"])
	assert_str(Coverage.problems(found)[0]).contains("carriage")


func test_a_named_thing_built_as_a_prop_isnt_missing() -> void:
	var spec := _arrival([_feature("inn", "building_inn")], [{"asset": "carriage", "count": 1, "near": "inn"}])
	assert_array(Coverage.check("The carriage pulled into an inn.", spec, catalogue)["missing"]).is_empty()


func test_either_bridge_will_do() -> void:
	var spec := _arrival([_feature("bridge", "bridge_wooden")])
	assert_array(Coverage.check("a bridge over the river", spec, catalogue)["missing"]).is_empty()


func test_a_feature_named_for_a_thing_not_in_the_catalogue_is_a_spotted_substitution() -> void:
	var spec := _arrival([_feature("station", "building_stable"), _feature("inn", "building_inn")])
	var found := Coverage.check("The train pulls into a station.", spec, catalogue)
	assert_array(found["substitutions"]).is_equal([{"asked": "station", "used": "building_stable", "how": "detected"}])
	assert_array(found["mismatched"]).is_empty()


func test_a_feature_named_for_another_asset_is_mismatched() -> void:
	var spec := _arrival([_feature("stables", "building_inn")])
	var found := Coverage.check("an inn", spec, catalogue)
	assert_int(found["mismatched"].size()).is_equal(1)
	assert_str(found["mismatched"][0]).contains("'stables' is built from building_inn")


func test_names_with_place_words_and_numbers_are_fine() -> void:
	var spec := _arrival([_feature("main_inn", "building_inn"), _feature("cottage_2", "building_cottage"), _feature("inn_yard", "ground_yard")])
	var found := Coverage.check("an inn", spec, catalogue)
	assert_array(found["mismatched"]).is_empty()
	assert_array(found["substitutions"]).is_empty()


func test_declared_substitutions_are_kept_and_not_doubled() -> void:
	var spec := _arrival([_feature("tent", "market_stall")], [], [{"asked": "tents", "used": "market_stall"}])
	var found := Coverage.check("a green full of tents", spec, catalogue)
	assert_array(found["substitutions"]).is_equal([{"asked": "tents", "used": "market_stall", "how": "declared"}])


func test_substitutions_of_things_in_the_catalogue_are_dropped() -> void:
	var spec := _arrival([_feature("inn", "building_inn")], [], [{"asked": "inn", "used": "building_inn"}])
	var found := Coverage.check("an inn", spec, catalogue)
	assert_array(found["substitutions"]).is_empty()
	assert_int(found["dropped"].size()).is_equal(1)


func test_a_journey_isnt_expected_to_build_where_it_left() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [{"feature": "bend", "scenery": ["woods"], "passing": []}]}, "substitutions": []}
	var found := Coverage.check("We left the inn and passed a shrine.", spec, catalogue)
	assert_array(found["missing"]).is_equal(["shrine"])


func test_a_feature_named_for_a_landmark_isnt_a_substitution() -> void:
	var spec := _arrival([_feature("jetty", "jetty"), _feature("river", "ground_yard")])
	assert_array(Coverage.check("We came ashore at a jetty by the river.", spec, catalogue)["substitutions"]).is_empty()


func test_on_a_journey_the_vehicle_and_a_tree_of_either_kind_count() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "river", "segments": [{"feature": "bend", "scenery": ["woods"], "passing": ["tree_pine"]}]}, "substitutions": []}
	var found := Coverage.check("We took a boat down the river under the trees.", spec, catalogue)
	assert_array(found["missing"]).is_empty()


func test_a_person_built_as_a_feature_is_sent_back() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("innkeeper", "building_inn")])
	var found := Coverage.check("We stopped at an inn.", spec, catalogue)
	assert_array(found["substitutions"]).is_empty()
	assert_str(found["mismatched"][0]).contains("people_hints")


func test_a_bridge_segment_builds_the_bridge() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [{"feature": "bridge", "scenery": [], "passing": []}]}, "substitutions": []}
	assert_array(Coverage.check("We crossed a bridge.", spec, catalogue)["missing"]).is_empty()


func test_a_part_of_a_building_is_sent_back_not_logged() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("porch", "building_inn"), _feature("kitchen", "building_hut")])
	var found := Coverage.check("We stopped at an inn.", spec, catalogue)
	assert_array(found["substitutions"]).is_empty()
	assert_array(found["mismatched"]).has_size(2)
	assert_str(found["mismatched"][0]).contains("part of a building")


func test_named_things_are_the_words_after_a_or_an() -> void:
	assert_array(Coverage.named("We passed a ruined tower, as dusk fell, and an old mill.")).is_equal([["ruined", "tower"], ["mill"]])
	assert_array(Coverage.named("a woodcutter's hut and a fire still smoking")).is_equal([["woodcutter", "hut"], ["fire"]])


func test_a_thing_passed_that_the_kit_hasnt_got_is_spotted() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "river", "segments": [{"feature": "bend", "scenery": ["fields"], "passing": []}]}, "substitutions": []}
	var found := Coverage.check("We took a boat down the river, past fields and a ruined tower, as dusk fell.", spec, catalogue)
	assert_array(found["substitutions"]).is_equal([{"asked": "ruined tower", "used": "nothing", "how": "detected"}])


func test_a_vehicle_the_kit_hasnt_got_is_spotted_at_an_arrival() -> void:
	var spec := {"kind": "arrive", "place": {"type": "river_crossing", "features": [_feature("jetty", "jetty")], "props": [], "people_hints": []}, "substitutions": []}
	var found := Coverage.check("We crossed the river on a hovercraft and came ashore at a jetty.", spec, catalogue)
	assert_array(found["substitutions"].map(func(s): return s["asked"])).is_equal(["hovercraft"])


func test_scenery_places_people_and_known_things_are_not_spotted() -> void:
	for narration in [
		"By noon the road dropped into a little hamlet with a chapel and a well on the green, and an old woman feeding hens.",
		"Deep in the pines we came to a clearing with a woodcutter's hut and a fire still smoking.",
		"We set off along the road through the woods and over a hill, as the fog came down.",
		"A few other travellers were in the inn, and the innkeeper was a jolly old man.",
		"Further on, the road passes a wayside shrine and a broken cart, and we rest a while at a crossroads.",
	]:
		var found := Coverage.check(narration, {"kind": "travel", "travel": {"mode": "road", "segments": []}, "substitutions": []}, catalogue)
		assert_array(found["substitutions"]).override_failure_message("%s: %s" % [narration, found["substitutions"]]).is_empty()
