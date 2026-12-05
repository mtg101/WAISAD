extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The road ahead as data: pieces join end to end, bends never turn it back on itself, a passed
## bridge means a stream to cross, a river beside the road carries on from piece to piece, the
## ground is level where pieces meet, and the same seed gives the same road.

const Route = preload("res://scripts/journey/route.gd")


func _road(segments: Array, world_seed := 1) -> Array:
	var out := []
	var last := {}
	for i in segments.size():
		last = Route.next_piece(last, segments[i], world_seed, i)
		out.append(last)
	return out


func test_pieces_join_end_to_end() -> void:
	var road := _road([{}, {"feature": "bend", "scenery": ["woods"], "passing": []}, {"feature": "hill_crest", "scenery": ["hills"], "passing": []}, {}, {}])
	for i in range(1, road.size()):
		assert_array(road[i]["points"][0]).is_equal(road[i - 1]["end"])
		assert_float(float(road[i]["headings"][0])).is_equal_approx(float(road[i - 1]["end_heading"]), 0.01)
		assert_float(float(road[i]["heights"][0])).is_equal_approx(0.0, 0.01)


func test_the_road_never_turns_back() -> void:
	var road := _road(range(40).map(func(_i): return {"feature": "bend", "scenery": [], "passing": []}), 7)
	for piece in road:
		for heading in piece["headings"]:
			assert_float(absf(float(heading))).is_less_equal(Route.MAX_HEADING + 0.01)


func test_the_spec_says_what_each_piece_is() -> void:
	var road := _road([{"feature": "crossroads", "scenery": ["fields"], "passing": []}, {"feature": "tunnel", "scenery": [], "passing": []}, {"feature": "straight", "scenery": [], "passing": ["bridge_stone"]}])
	assert_str(road[0]["feature"]).is_equal("crossroads")
	assert_float(float(road[0]["cross"])).is_greater(0.0)
	assert_str(road[1]["feature"]).is_equal("bend")
	assert_array(road[1]["scenery"]).is_equal(["fields"])
	assert_str(road[2]["feature"]).is_equal("bridge")
	assert_float(float(road[2]["stream"])).is_greater(0.0)


func test_a_hill_crest_rises_and_comes_down_again() -> void:
	var crest: Dictionary = _road([{"feature": "hill_crest", "scenery": ["hills"], "passing": []}])[0]
	assert_float(float(crest["heights"][crest["heights"].size() / 2])).is_greater(4.0)
	assert_float(float(crest["heights"][-1])).is_equal_approx(0.0, 0.01)
	assert_bool(crest["conceals"]).is_true()


func test_a_river_beside_the_road_carries_on_then_runs_out() -> void:
	var road := _road([{"feature": "straight", "scenery": ["river_bank"], "passing": []}, {"feature": "bend", "scenery": ["river_bank"], "passing": []}, {"feature": "straight", "scenery": ["meadow"], "passing": []}, {}])
	assert_bool(road[0]["river"]["comes_in"]).is_true()
	assert_float(float(road[1]["river"]["side"])).is_equal(float(road[0]["river"]["side"]))
	assert_bool(road[1]["river"]["comes_in"]).is_false()
	assert_bool(road[2]["river"]["tail"]).is_true()
	assert_bool(road[3]["river"].is_empty()).is_true()
	# Water where it flows, level ground where it doesn't.
	var side := float(road[1]["river"]["side"])
	assert_float(Route.height(road[1], 40.0, side * float(road[1]["river"]["middle"]))).is_less(Route.WATER_LEVEL)
	assert_float(Route.height(road[2], float(road[2]["length"]) - 1.0, side * float(road[1]["river"]["middle"]))).is_greater(Route.WATER_LEVEL)


func test_the_ground_is_level_where_pieces_meet() -> void:
	var road := _road([{"feature": "straight", "scenery": ["hills"], "passing": []}, {"feature": "straight", "scenery": ["moor"], "passing": []}])
	for lat in [-60.0, -20.0, 20.0, 60.0]:
		assert_float(Route.height(road[0], float(road[0]["length"]), lat)).is_equal_approx(0.0, 0.01)
		assert_float(Route.height(road[1], 0.0, lat)).is_equal_approx(0.0, 0.01)
	assert_float(Route.height(road[0], 35.0, 60.0)).is_greater(2.0)


func test_what_hides_a_place_suits_the_weather() -> void:
	var last := Route.next_piece({}, {}, 1, 0)
	assert_str(Route.concealing(last, "fog", 1, 1)["feature"]).is_equal("fog_bank")
	for i in 6:
		var cover := Route.concealing(last, "clear", 1, i + 1)
		assert_bool(cover["conceals"]).is_true()
		assert_bool(["bend", "hill_crest"].has(cover["feature"])).is_true()


func test_the_same_seed_gives_the_same_road() -> void:
	var segments := [{}, {"feature": "bend", "scenery": ["woods"], "passing": ["shrine"]}, {}]
	assert_array(_road(segments, 3)).is_equal(_road(segments, 3))
	assert_array(_road(segments, 3)).is_not_equal(_road(segments, 4))
