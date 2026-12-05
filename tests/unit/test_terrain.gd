extends GdUnitTestSuite
## The ground: the road runs right through, a river crosses it (and the road stops at the bank if
## there's no bridge), the ground is level by the road and dips for the river, and the same seed
## gives the same ground.

const Terrain = preload("res://scripts/layout/terrain.gd")
const SeededRng = preload("res://scripts/util/seeded_rng.gd")


func _make(river: bool, bridged: bool, world_seed := 1) -> Dictionary:
	return Terrain.make("river_crossing" if river else "inn", river, bridged, SeededRng.make(world_seed, "test"))


func test_the_road_runs_right_through_without_a_river() -> void:
	var terrain := _make(false, false)
	var road: Array = terrain["road"]["points"]
	assert_float(road[0][0]).is_equal(-Terrain.HALF)
	assert_float(road[-1][0]).is_equal(Terrain.HALF)
	assert_bool(terrain["river"].is_empty()).is_true()


func test_the_road_stops_at_a_river_with_no_bridge() -> void:
	var terrain := _make(true, false)
	var road: Array = terrain["road"]["points"]
	var end := Vector2(road[-1][0], road[-1][1])
	assert_float(end.x).is_less(Terrain.HALF - 20.0)
	assert_float(Terrain.river_distance(terrain, end)).is_less(float(terrain["river"]["bank"]))


func test_a_bridged_road_crosses_and_its_river_is_narrower() -> void:
	var bridged := _make(true, true)
	var open := _make(true, false)
	assert_float(bridged["road"]["points"][-1][0]).is_equal(Terrain.HALF)
	assert_float(bridged["river"]["water"]).is_less(open["river"]["water"])


func test_the_ground_is_level_by_the_road_and_dips_for_the_river() -> void:
	var terrain := _make(true, true)
	assert_float(Terrain.height(terrain, Terrain.road_point(terrain, -20.0))).is_equal_approx(0.0, 0.01)
	var middle: Array = terrain["river"]["points"][14]
	assert_float(Terrain.height(terrain, Vector2(middle[0], middle[1]))).is_less(Terrain.WATER_LEVEL)


func test_the_same_seed_gives_the_same_ground() -> void:
	assert_dict(_make(true, false, 5)).is_equal(_make(true, false, 5))
	assert_dict(_make(true, false, 5)).is_not_equal(_make(true, false, 6))


func test_the_camera_stands_on_the_road_before_the_place() -> void:
	var terrain := _make(false, false)
	var camera := Vector2(terrain["camera"][0], terrain["camera"][1])
	assert_float(Terrain.road_gap(terrain, camera)).is_less(0.0)
	assert_float(camera.x).is_less(Terrain.CENTRE.x - 15.0)
