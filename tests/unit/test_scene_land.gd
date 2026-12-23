extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The land's shape (scene_land.gd): each ground rises from the way to its far side by its rise_m,
## level along the verge, smoothly, falling where it's negative, water flat; and what's drawn on it
## (the ground strip, things) stands on the slope, the way as it runs.

const SceneLand = preload("res://scripts/scene/scene_land.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")

const RISING := {"where": "right", "stretch": -1, "surface": {"what": "a hillside", "colour": "#50a040", "water": false}, "lie": "climbing", "rise_m": 40, "scatter": []}
const LEVEL := {"where": "left", "stretch": -1, "surface": {"what": "a meadow", "colour": "#50a040", "water": false}, "lie": "level", "rise_m": 0, "scatter": []}


func _way() -> Dictionary:
	return SceneDrawer.way_points([{"length_m": 200, "turn_deg": 0, "climb_m": 0, "way_width_m": 4}])


func test_a_ground_rises_from_the_way_to_its_far_side() -> void:
	var way := _way()
	assert_float(SceneLand.rise(Vector3(100, 0, 3), RISING, way)).is_equal(0.0)  # the verge: level
	assert_float(SceneLand.rise(Vector3(100, 0, SceneLand.ACROSS), RISING, way)).is_equal_approx(40.0, 0.01)
	var half := SceneLand.rise(Vector3(100, 0, (SceneLand.ACROSS + SceneLand.VERGE) * 0.5), RISING, way)
	assert_float(half).is_equal_approx(20.0, 0.01)  # smooth, halfway up halfway out
	assert_float(SceneLand.rise(Vector3(100, 0, 400), RISING, way)).is_equal_approx(40.0, 0.01)  # past it: the brow
	var falling := RISING.duplicate(true)
	falling["rise_m"] = -25
	assert_float(SceneLand.rise(Vector3(100, 0, SceneLand.ACROSS), falling, way)).is_equal_approx(-25.0, 0.01)
	var water := RISING.duplicate(true)
	water["surface"]["water"] = true
	assert_float(SceneLand.rise(Vector3(100, 0, SceneLand.ACROSS), water, way)).is_equal(0.0)
	assert_float(SceneLand.rise(Vector3(100, 0, 80), LEVEL, way)).is_equal(0.0)
	assert_float(SceneLand.rise(Vector3(100, 0, 80), {}, way)).is_equal(0.0)


func test_round_where_the_traveller_ends_the_land_rises_over_its_own_reach() -> void:
	var round_place := RISING.duplicate(true)
	round_place["where"] = "around the place"
	assert_float(SceneLand.rise(Vector3(200, 0, SceneLand.PLACE_ACROSS), round_place, _way())).is_equal_approx(40.0, 0.01)


func test_the_ground_and_things_on_it_stand_on_the_slope() -> void:
	var thing := {"what": "a cottage", "count": 1, "size_m": [6, 6, 5], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "colour": "#c0b090"}
	var answer := {"stretches": [{"length_m": 200, "turn_deg": 0, "climb_m": 0, "way_width_m": 4}], "ground": [RISING, LEVEL], "things": [
		thing.merged({"id": "up", "at": {"stretch": 0, "along_m": 100, "bearing_deg": 90, "distance_m": 100, "height_m": 0}}),
		thing.merged({"id": "flat", "at": {"stretch": 0, "along_m": 100, "bearing_deg": -90, "distance_m": 100, "height_m": 0}})]}
	var scene: Node3D = auto_free(SceneDrawer.draw(answer, {}))
	var up: Node3D = scene.find_child("up", true, false)
	var on_it := SceneLand.rise(up.get_child(0).position, RISING, _way())
	assert_float(on_it).is_greater(15.0)
	assert_float(up.get_child(0).position.y).is_equal_approx(on_it, 0.5)  # on the hillside, not in it
	assert_float(Vector3(up.get_meta("centre")).y).is_equal_approx(on_it, 0.5)  # its own patch too
	assert_float(scene.find_child("flat", true, false).get_child(0).position.y).is_equal_approx(0.0, 0.01)
	var along: MeshInstance3D = scene.find_child("Along", true, false)
	var top := -INF
	var bottom := INF
	for v in (along.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		top = maxf(top, v.y)
		bottom = minf(bottom, v.y)
	assert_float(top).is_equal_approx(40.0, 0.5)  # the right side climbs to its brow
	assert_float(bottom).is_equal_approx(0.0, 0.01)  # the left stays level
	var way: MeshInstance3D = scene.find_child("Way", true, false)
	if way != null:
		for v in (way.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			assert_float(v.y).is_less(1.0)  # the way runs as it did


func test_a_scene_eases_on_from_the_land_the_last_one_left() -> void:
	var from := SceneLand.from_before({"ground": [RISING, LEVEL]}, {"ground": [LEVEL.merged({"where": "everywhere"}, true)]})
	assert_dict(from["land_from"]).is_equal({"left": 0.0, "right": 40.0, "swells": 0.0})
	var way := _way()
	way["land_from"] = from["land_from"]
	var level_now := LEVEL.merged({"where": "right"}, true)
	assert_float(SceneLand.rise(Vector3(0, 0, SceneLand.ACROSS), level_now, way)).is_equal_approx(40.0, 0.01)  # where it begins: the hill it came from
	assert_float(SceneLand.rise(Vector3(SceneLand.BLEND * 0.5, 0, SceneLand.ACROSS), level_now, way)).is_equal_approx(20.0, 1.0)
	assert_float(SceneLand.rise(Vector3(SceneLand.BLEND + 10.0, 0, SceneLand.ACROSS), level_now, way)).is_equal(0.0)  # then its own
	assert_float(SceneLand.rise(Vector3(0, 0, -SceneLand.ACROSS), LEVEL, way)).is_equal(0.0)  # the left was level


func test_rolling_land_swells_past_the_verge_and_runs_on_between_scenes() -> void:
	var way := _way()
	way["swells"] = 10.0
	var heights := []
	for x in range(0, 200, 10):
		heights.append(SceneLand.rise(Vector3(x, 0, 120), LEVEL.merged({"where": "right"}, true), way))
	assert_float(heights.max() - heights.min()).is_greater(3.0)  # it rolls
	assert_float(heights.max()).is_less_equal(10.0)
	assert_float(SceneLand.rise(Vector3(100, 0, 3), LEVEL, way)).is_equal(0.0)  # not on the verge
	way["swells"] = 0.0
	assert_float(SceneLand.rise(Vector3(100, 0, 120), LEVEL, way)).is_equal(0.0)  # level land is level
	# The same spot in the world, seen from two scenes placed and turned differently: the same swell.
	var first := {"at": [0.0, 0.0], "heading": 0.0}
	var second := {"at": [100.0, 50.0], "heading": 90.0}
	var spot := Vector3(130.0, 0.0, 80.0)  # in the world, and in the first scene's frame
	var in_second := Vector3(30.0, 0.0, -30.0)  # 100 m on and 50 m right, turned a quarter right
	assert_float(SceneLand._swell(in_second, second)).is_equal_approx(SceneLand._swell(spot, first), 0.001)
