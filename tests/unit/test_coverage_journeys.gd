extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Coverage on journeys: what a journey builds (what it passes, its bridges, what its scenery
## plants) and what it needn't (where it left from, the vehicle). Places are in test_coverage.gd.

const Coverage = preload("res://scripts/spec/coverage.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")

var catalogue: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()


func test_a_journey_isnt_expected_to_build_where_it_left() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [{"feature": "bend", "scenery": ["woods"], "passing": []}]}, "substitutions": []}
	var found := Coverage.check("We left the inn and passed a shrine.", spec, catalogue)
	assert_array(found["missing"]).is_equal(["shrine"])


func test_on_a_journey_the_vehicle_and_a_tree_of_either_kind_count() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "river", "segments": [{"feature": "bend", "scenery": ["woods"], "passing": ["tree_pine"]}]}, "substitutions": []}
	var found := Coverage.check("We took a boat down the river under the trees.", spec, catalogue)
	assert_array(found["missing"]).is_empty()


func test_trees_named_on_a_journey_through_woods_are_the_woods() -> void:
	# The bench's rain_clears: the model rode on through woods, and was told the trees were missing.
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [{"feature": "hill_crest", "scenery": ["woods"], "passing": []}]}, "substitutions": []}
	assert_array(Coverage.check("We wait out the storm under the trees until the rain clears.", spec, catalogue)["missing"]).is_empty()
	# Woods don't plant boulders; hills do.
	assert_array(Coverage.check("We rode on past a boulder.", spec, catalogue)["missing"]).is_equal(["boulder"])
	spec["travel"]["segments"][0]["scenery"] = ["hills"]
	assert_array(Coverage.check("We rode on past a boulder.", spec, catalogue)["missing"]).is_empty()


func test_a_bridge_segment_builds_the_bridge() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [{"feature": "bridge", "scenery": [], "passing": []}]}, "substitutions": []}
	assert_array(Coverage.check("We crossed a bridge.", spec, catalogue)["missing"]).is_empty()


func test_a_thing_passed_that_the_kit_hasnt_got_is_spotted() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "river", "segments": [{"feature": "bend", "scenery": ["fields"], "passing": []}]}, "substitutions": []}
	var found := Coverage.check("We took a boat down the river, past fields and a ruined tower, as dusk fell.", spec, catalogue)
	assert_array(found["substitutions"]).is_equal([{"asked": "ruined tower", "used": "nothing", "how": "detected"}])
