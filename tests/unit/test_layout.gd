extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The layout, with fixed footprints (so no models are needed): every fixture's features are
## placed with nothing overlapping and nothing on the road, relations are met, buildings face the
## road, river things go to the river, lanterns hang on the front wall, scatter keeps the view clear,
## and the same seed gives the same plan.

const Layout = preload("res://scripts/layout/layout.gd")
const Terrain = preload("res://scripts/layout/terrain.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")

const SIZES := {"building": [8.0, 9.0], "ground": [8.0, 8.0], "structure": [3.0, 3.0], "prop": [1.2, 1.2], "foliage": [2.0, 2.0]}

var catalogue := {}


func before() -> void:
	catalogue = Catalogue.load_from()


## Fixed footprints by kind; houses have walls (and the inn a chimney).
static func footprint(entry: Dictionary, _variant: int) -> Dictionary:
	var kind := str(entry.get("kind", "prop"))
	var out := {"size": SIZES[kind], "centre": [0.0, 0.0], "height": 3.0}
	if kind == "building":
		out["walls"] = [3.0, 4.0]
		out["chimney"] = entry["id"] == "building_inn"
	if str(entry["id"]).begins_with("bridge"):
		out["size"] = [2.4, 8.0]
	return out


func _plan(fixture_name: String, world_seed := 1) -> Dictionary:
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		if fixture["file"] == fixture_name + ".json":
			return Layout.plan(fixture["spec"]["place"], catalogue, world_seed, footprint)
	return {}


func _placed(plan: Dictionary, id: String) -> Dictionary:
	for placement in plan["placements"]:
		if placement["id"] == id:
			return placement
	return {}


func _arrivals() -> Array:
	return FakeBackend.load_fixtures(FakeBackend.FOLDER).filter(func(f): return f["spec"].get("kind", "") == "arrive")


func test_every_feature_is_placed() -> void:
	for fixture in _arrivals():
		var plan := Layout.plan(fixture["spec"]["place"], catalogue, 1, footprint)
		for feature in fixture["spec"]["place"]["features"]:
			var placed := not _placed(plan, feature["id"]).is_empty()
			var explained: bool = plan["problems"].any(func(p): return str(p).begins_with(feature["id"] + ": couldn't"))
			assert_bool(placed or explained).override_failure_message("%s: %s isn't placed" % [fixture["file"], feature["id"]]).is_true()


func test_nothing_solid_stands_on_the_road() -> void:
	for fixture in _arrivals():
		var plan := Layout.plan(fixture["spec"]["place"], catalogue, 1, footprint)
		for placement in plan["placements"]:
			var kind := str(Catalogue.find(catalogue, placement["asset"]).get("kind", ""))
			if kind == "ground" or placement.get("mount", "") == "wall" or Layout.RIVER_THINGS.has(placement["asset"]):
				continue
			var at := Vector2(placement["at"][0], placement["at"][2])
			assert_float(Terrain.road_gap(plan["terrain"], at)).override_failure_message("%s: %s is on the road" % [fixture["file"], placement["id"]]).is_greater(0.0)


func test_buildings_do_not_overlap() -> void:
	for fixture in _arrivals():
		var plan := Layout.plan(fixture["spec"]["place"], catalogue, 1, footprint)
		var buildings: Array = plan["placements"].filter(func(p): return str(p["asset"]).begins_with("building_"))
		for i in buildings.size():
			for j in range(i + 1, buildings.size()):
				var a := Vector2(buildings[i]["at"][0], buildings[i]["at"][2])
				var b := Vector2(buildings[j]["at"][0], buildings[j]["at"][2])
				assert_float(a.distance_to(b)).override_failure_message("%s: %s and %s overlap" % [fixture["file"], buildings[i]["id"], buildings[j]["id"]]).is_greater(8.0)


func test_the_inn_faces_the_road_with_its_lanterns_on_the_front() -> void:
	var plan := _plan("inn_at_nightfall")
	var inn := _placed(plan, "inn")
	var at := Vector2(inn["at"][0], inn["at"][2])
	var front := Vector2(sin(deg_to_rad(inn["turn"])), cos(deg_to_rad(inn["turn"])))
	var road: Vector2 = Terrain.nearest(plan["terrain"]["road"]["points"], at)["point"]
	assert_float(front.dot((road - at).normalized())).is_greater(0.8)
	var lanterns: Array = plan["placements"].filter(func(p): return p["asset"] == "lantern")
	assert_int(lanterns.size()).is_equal(3)
	for lantern in lanterns:
		assert_str(lantern["mount"]).is_equal("wall")
		assert_float((Vector2(lantern["at"][0], lantern["at"][2]) - at).dot(front)).is_equal_approx(4.12, 0.01)
	assert_bool(plan["problems"].is_empty()).override_failure_message(str(plan["problems"])).is_true()
	assert_bool(inn["chimney"]).is_true()


func test_river_things_go_to_the_river() -> void:
	var plan := _plan("ferry_at_the_river")
	assert_bool(plan["terrain"]["river"].is_empty()).is_false()
	for id in ["jetty", "boat"]:
		var thing := _placed(plan, id)
		assert_float(Terrain.river_distance(plan["terrain"], Vector2(thing["at"][0], thing["at"][2]))).is_less(float(plan["terrain"]["river"]["water"]) + 1.5)
	assert_float(_placed(plan, "boat")["at"][1]).is_less(Terrain.WATER_LEVEL)


func test_a_clearing_is_ringed_with_trees() -> void:
	var plan := _plan("woodcutters_clearing")
	var trees: Array = plan["placements"].filter(func(p): return p["from"] == "scatter" and str(p["asset"]).begins_with("tree_"))
	assert_int(trees.size()).is_greater(20)
	for tree in trees:
		assert_float(Vector2(tree["at"][0], tree["at"][2]).distance_to(Terrain.CENTRE)).is_greater(14.0)


func test_the_same_seed_gives_the_same_plan() -> void:
	assert_dict(_plan("hamlet_green", 3)).is_equal(_plan("hamlet_green", 3))
	assert_dict(_plan("hamlet_green", 3)).is_not_equal(_plan("hamlet_green", 4))


func test_features_come_after_what_they_relate_to() -> void:
	var order := Layout.in_order([
		{"id": "carriage", "relations": [{"rel": "on", "target": "yard"}]},
		{"id": "yard", "relations": [{"rel": "beside", "target": "inn"}]},
		{"id": "inn", "relations": [{"rel": "faces", "target": "road"}]},
	]).map(func(f): return f["id"])
	assert_array(order).is_equal(["inn", "yard", "carriage"])


func test_an_unknown_asset_is_a_problem_not_a_crash() -> void:
	var plan := Layout.plan({"type": "inn", "features": [{"id": "ghost", "asset": "no_such_thing", "implied": false, "relations": []}], "props": []}, catalogue, 1, footprint)
	assert_bool(plan["problems"].any(func(p): return str(p).begins_with("ghost:"))).is_true()


func test_a_bridge_or_boat_listed_as_a_prop_still_goes_to_the_river() -> void:
	var place := {"type": "river_crossing", "features": [
		{"id": "jetty", "asset": "jetty", "implied": false, "relations": [{"rel": "on", "target": "river"}]},
	], "props": [{"asset": "bridge_wooden", "count": 1, "near": "road"}, {"asset": "rowing_boat", "count": 2, "near": "jetty"}]}
	var plan := Layout.plan(place, catalogue, 1, footprint)
	assert_bool(plan["terrain"]["bridged"]).is_true()
	var bridges: Array = plan["placements"].filter(func(p): return p["asset"] == "bridge_wooden")
	assert_int(bridges.size()).is_equal(1)
	assert_float(bridges[0]["at"][1]).is_less(0.0)
	var boats: Array = plan["placements"].filter(func(p): return p["asset"] == "rowing_boat")
	assert_int(boats.size()).is_equal(2)
	assert_vector(Vector3(boats[0]["at"][0], 0, boats[0]["at"][2])).is_not_equal(Vector3(boats[1]["at"][0], 0, boats[1]["at"][2]))
	for boat in boats:
		assert_float(boat["at"][1]).is_less(Terrain.WATER_LEVEL)
