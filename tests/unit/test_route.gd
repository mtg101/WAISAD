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
	assert_str(road[1]["feature"]).is_equal("tunnel")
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


func test_a_bend_goes_the_way_it_is_told() -> void:
	for world_seed in range(1, 9):
		assert_float(float(_road([{"feature": "bend", "side": "right", "scenery": [], "passing": []}], world_seed)[0]["turn"])).is_greater(0.0)
		assert_float(float(_road([{"feature": "bend", "side": "left", "scenery": [], "passing": []}], world_seed)[0]["turn"])).is_less(0.0)


func test_a_fork_curves_off_after_its_junction_and_the_other_way_runs_off_to_the_other_side() -> void:
	var fork: Dictionary = _road([{"feature": "fork", "side": "left", "scenery": ["fields"], "passing": []}])[0]
	assert_str(fork["feature"]).is_equal("fork")
	assert_float(float(fork["turn"])).is_less(-Route.FORKS[0] + 0.01)
	assert_float(float(fork["junction"])).is_equal(Route.JUNCTION)
	# Straight up to the junction.
	assert_float(float(fork["headings"][int(Route.JUNCTION / Route.STEP)])).is_equal_approx(0.0, 0.01)
	assert_int(fork["branches"].size()).is_equal(1)
	var other: Array = fork["branches"][0]
	assert_int(other.size()).is_greater(20)
	# The other way goes off to the right, out towards the ground's edge, and its points are where
	# the piece's own (s, lat) put them.
	assert_float(float(other[-1][1])).is_greater(40.0)
	for point in other:
		assert_float(Route.spot(fork, point[0], point[1]).distance_to(Vector2(point[2], point[3]))).is_less(0.5)


func test_a_turn_leaves_the_way_running_straight_on() -> void:
	var turn: Dictionary = _road([{"feature": "turn", "side": "right", "scenery": [], "passing": []}])[0]
	assert_float(float(turn["turn"])).is_between(Route.TURNS[0] - 0.01, Route.TURNS[1] + 0.01)
	var on: Array = turn["branches"][0]
	for point in on:
		assert_float(float(point[3])).is_equal_approx(0.0, 0.05)
		assert_float(Route.spot(turn, point[0], point[1]).distance_to(Vector2(point[2], point[3]))).is_less(0.5)
	# Turning at a crossroads leaves the lane to the other side as well.
	var crossroads: Dictionary = _road([{"feature": "crossroads", "side": "left", "scenery": [], "passing": []}])[0]
	assert_str(crossroads["feature"]).is_equal("turn")
	assert_float(float(crossroads["turn"])).is_less(0.0)
	assert_int(crossroads["branches"].size()).is_equal(2)
	assert_float(float(crossroads["branches"][1][-1][1])).is_greater(40.0)


func test_turning_the_same_way_again_never_turns_back() -> void:
	var road := _road(range(6).map(func(_i): return {"feature": "turn", "side": "left", "scenery": [], "passing": []}))
	for piece in road:
		for heading in piece["headings"]:
			assert_float(absf(float(heading))).is_less_equal(Route.SAID_HEADING + 0.01)


func test_by_water_and_rail_a_fork_or_turn_is_a_bend_that_way() -> void:
	for mode in ["river", "rail", "sea"]:
		var piece: Dictionary = _road([{"feature": "turn", "side": "right", "scenery": [], "passing": [], "mode": mode}])[0]
		assert_str(piece["feature"]).is_equal("bend")
		assert_float(float(piece["turn"])).is_greater(0.0)
		assert_array(piece["branches"]).is_empty()


func test_uphill_and_downhill_change_the_level_and_it_stays() -> void:
	var road := _road([{"feature": "uphill", "side": "either", "scenery": [], "passing": []}, {"feature": "bend", "side": "left", "scenery": [], "passing": []},
		{"feature": "downhill", "side": "either", "scenery": [], "passing": []}, {"feature": "downhill", "side": "either", "scenery": [], "passing": []}])
	var up := float(road[0]["end_level"])
	assert_float(up).is_between(Route.CLIMBS["road"][0], Route.CLIMBS["road"][1])
	assert_float(float(road[1]["end_level"])).is_equal(up)
	assert_float(float(road[3]["end_level"])).is_less(-1.0)
	for i in range(1, road.size()):
		assert_float(float(road[i]["heights"][0])).is_equal_approx(float(road[i - 1]["heights"][-1]), 0.01)
	# Up high, the ground slopes back down to the land away from the way: a ridge.
	var high: Dictionary = road[1]
	assert_float(Route.height(high, 40.0, 0.0)).is_equal_approx(up, 0.5)
	assert_float(Route.height(high, 40.0, Route.SIDE - 2.0)).is_less(2.0)


func test_filler_brings_the_level_back_to_the_land() -> void:
	var road := _road([{"feature": "uphill", "side": "either", "scenery": [], "passing": []}, {}, {}, {}, {}])
	assert_float(absf(float(road[-1]["end_level"]))).is_less(0.01)


func test_a_valley_dips_and_comes_up_the_other_side() -> void:
	var valley: Dictionary = _road([{"feature": "valley", "side": "either", "scenery": [], "passing": []}])[0]
	var middle := int(valley["heights"].size() / 2.0)
	assert_float(float(valley["heights"][middle])).is_less(-Route.VALLEY_DIP[0] + 0.1)
	assert_float(float(valley["end_level"])).is_equal_approx(0.0, 0.01)
	# Its sides rise back to the land.
	assert_float(Route.height(valley, valley["length"] / 2.0, Route.SIDE - 2.0)).is_greater(-2.0)


func test_water_and_a_change_of_way_start_at_the_lands_level() -> void:
	var up: Dictionary = _road([{"feature": "uphill", "side": "either", "scenery": [], "passing": []}])[0]
	assert_bool(Route.needs_level(up, {"feature": "bend", "mode": "river"})).is_true()
	assert_bool(Route.needs_level(up, {"feature": "bend", "mode": "road"})).is_false()
	assert_bool(Route.needs_level(up, {"feature": "bend", "mode": "rail"})).is_true()
	var level := Route.levelling(up, 1, 1)
	assert_float(float(level["end_level"])).is_equal_approx(0.0, 0.01)
	assert_str(level["mode"]).is_equal("road")
	# What hides a place ends at the land's level too.
	assert_float(float(Route.concealing(up, "clear", 1, 1)["end_level"])).is_equal_approx(0.0, 0.01)


func test_a_road_can_go_through_a_tunnel() -> void:
	assert_str(_road([{"feature": "tunnel", "side": "either", "scenery": [], "passing": []}])[0]["feature"]).is_equal("tunnel")
