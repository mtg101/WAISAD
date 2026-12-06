extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What stands along the road: nothing on it, nothing in the water, what's passed stands by the
## road facing it, a bridge carries the road over its stream, woods are thicker than meadow, a
## bend that hides a place is thick with trees on its inside, and the same seed gives the same.

const Route = preload("res://scripts/journey/route.gd")
const Scenery = preload("res://scripts/journey/scenery.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")

var catalogue := {}


func before() -> void:
	catalogue = Catalogue.load_from()


func _piece(segment: Dictionary, world_seed := 1) -> Dictionary:
	return Route.next_piece({}, segment, world_seed, 0)


func test_nothing_stands_on_the_road() -> void:
	for scenery in Scenery.KINDS:
		var piece := _piece({"feature": "bend", "scenery": [scenery], "passing": ["shrine"]})
		for item in Scenery.plan(piece, catalogue):
			if item["kind"] != "bridge":
				assert_float(absf(float(item["lat"]))).override_failure_message("%s: %s on the road" % [scenery, item]).is_greater(Route.ROAD_WIDTH / 2.0)


func test_what_is_passed_stands_by_the_road_facing_it() -> void:
	var piece := _piece({"feature": "straight", "scenery": ["meadow"], "passing": ["shrine", "signpost"]})
	var passed: Array = Scenery.plan(piece, catalogue).filter(func(i): return i["kind"] == "passing")
	assert_array(passed.map(func(i): return i["asset"])).is_equal(["shrine", "signpost"])
	for item in passed:
		assert_float(absf(float(item["lat"]))).is_less(8.0)
		var at := Vector2(item["at"][0], item["at"][2])
		var road: Vector2 = Route.along(piece, float(item["s"]))["at"]
		var front := Vector2(sin(deg_to_rad(item["turn"])), cos(deg_to_rad(item["turn"])))
		assert_float(front.dot((road - at).normalized())).is_greater(0.95)


func test_a_bridge_carries_the_road_over_its_stream() -> void:
	var piece := _piece({"feature": "bridge", "scenery": ["meadow"], "passing": ["bridge_wooden"]})
	var items := Scenery.plan(piece, catalogue)
	var bridges: Array = items.filter(func(i): return i["kind"] == "bridge")
	assert_int(bridges.size()).is_equal(1)
	assert_str(bridges[0]["asset"]).is_equal("bridge_wooden")
	assert_float(float(bridges[0]["s"])).is_equal(float(piece["stream"]))
	for item in items:
		if item["kind"] != "bridge":
			assert_float(absf(float(item["s"]) - float(piece["stream"]))).is_greater(Route.STREAM["water"])


func test_nothing_stands_in_the_river() -> void:
	var piece := _piece({"feature": "straight", "scenery": ["river_bank"], "passing": []})
	var river: Dictionary = piece["river"]
	for item in Scenery.plan(piece, catalogue):
		if signf(float(item["lat"])) == float(river["side"]) and Route.river_flow(piece, float(item["s"])) > 0.05:
			assert_float(absf(absf(float(item["lat"])) - float(river["middle"]))).is_greater(float(river["water"]))


func test_woods_are_thicker_than_meadow() -> void:
	var trees := func(scenery: String) -> int:
		return Scenery.plan(_piece({"feature": "straight", "scenery": [scenery], "passing": []}), catalogue).filter(func(i): return i["kind"] == "tree").size()
	assert_int(trees.call("woods")).is_greater(trees.call("meadow") * 4)



## An eerie wood has dead trees among its leafy ones; a plain one has none.
func test_an_eerie_wood_has_dead_trees() -> void:
	var dead := func(mood: String) -> int:
		var items := Scenery.plan(_piece({"feature": "straight", "scenery": ["woods"], "passing": [], "mood": mood}), catalogue)
		return items.filter(func(i): return Scenery.DEAD.has(str(i.get("model", "")))).size()
	assert_int(dead.call("")).is_equal(0)
	assert_int(dead.call("eerie")).is_greater(10)


func test_a_hiding_bend_is_thick_with_trees_on_its_inside() -> void:
	var piece := Route.concealing(Route.next_piece({}, {}, 2, 0), "clear", 2, 1)
	while piece["feature"] != "bend":
		piece = Route.concealing(Route.next_piece({}, {}, 2, 0), "clear", 2, piece["index"] + 1)
	var inside := signf(float(piece["turn"]))
	var items := Scenery.plan(piece, catalogue)
	var near_inside: Array = items.filter(func(i): return i["kind"] == "tree" and signf(float(i["lat"])) == inside and absf(float(i["lat"])) < 25.0)
	assert_int(near_inside.size()).is_greater(25)


func test_the_same_seed_gives_the_same_scenery() -> void:
	var segment := {"feature": "bend", "scenery": ["woods", "village_edge"], "passing": ["shrine"]}
	assert_array(Scenery.plan(_piece(segment, 5), catalogue)).is_equal(Scenery.plan(_piece(segment, 5), catalogue))
	assert_array(Scenery.plan(_piece(segment, 5), catalogue)).is_not_equal(Scenery.plan(_piece(segment, 6), catalogue))


func test_a_piece_builds_its_ground_road_and_water() -> void:
	var piece := _piece({"feature": "bridge", "scenery": ["river_bank"], "passing": []})
	var node: Node3D = auto_free(Scenery.build_ground(piece))
	for part in ["Ground", "Road", "Stream", "River"]:
		assert_object(node.find_child(part, false, false)).override_failure_message("no %s" % part).is_not_null()


func test_nothing_stands_on_the_way_not_taken() -> void:
	for feature in ["fork", "turn"]:
		var piece := _piece({"feature": feature, "side": "right", "scenery": ["woods"], "passing": []})
		for item in Scenery.plan(piece, catalogue):
			var at := Vector2(item["at"][0], item["at"][2])
			for point in piece["branches"][0]:
				assert_float(at.distance_to(Vector2(point[2], point[3]))).override_failure_message("%s: %s on the way not taken" % [feature, item]).is_greater(2.0)
		var node: Node3D = auto_free(Scenery.build_ground(piece))
		assert_object(node.find_child("Branch", false, false)).is_not_null()


func test_a_stream_up_high_is_just_below_the_way() -> void:
	var up := Route.next_piece({}, {"feature": "uphill", "scenery": [], "passing": []}, 1, 0)
	var piece := Route.next_piece(up, {"feature": "bridge", "scenery": [], "passing": []}, 1, 1)
	var node: Node3D = auto_free(Scenery.build_ground(piece))
	var stream: MeshInstance3D = node.find_child("Stream", false, false)
	assert_float(stream.get_aabb().position.y).is_equal_approx(float(piece["end_level"]) + Route.WATER_LEVEL, 0.05)


func test_the_ground_has_a_carpet_off_the_way() -> void:
	Scenery.GroundCover.prepare()
	var piece := _piece({"feature": "bridge", "scenery": ["meadow"], "passing": []})
	var planned := Scenery.GroundCover.plan(piece, func(s: float, lat: float) -> bool: return Scenery._open(piece, s, lat, "small"))
	var count := 0
	for model in planned:
		for place in planned[model]:
			count += 1
			var at: Vector3 = place.origin
			# Nothing on the road, nothing in the stream.
			var nearest := INF
			for point in piece["points"]:
				nearest = minf(nearest, Vector2(at.x, at.z).distance_to(Vector2(point[0], point[1])))
			assert_float(nearest).is_greater(Route.ROAD_WIDTH / 2.0)
	assert_int(count).is_greater(500)
	var node: Node3D = auto_free(Scenery.build_ground(piece))
	var carpet := node.find_child("Carpet", false, false)
	assert_object(carpet).is_not_null()
	assert_int(carpet.get_child_count()).is_greater(3)
	# The same piece, the same carpet; and none at sea.
	assert_dict(Scenery.GroundCover.plan(piece, func(_s: float, _lat: float) -> bool: return true)).is_equal(Scenery.GroundCover.plan(piece, func(_s: float, _lat: float) -> bool: return true))
	assert_dict(Scenery.GroundCover.plan(_piece({"feature": "straight", "scenery": [], "passing": [], "mode": "sea"}), func(_s: float, _lat: float) -> bool: return true)).is_empty()


func test_the_ground_is_painted_by_its_scenery() -> void:
	var piece := _piece({"feature": "straight", "scenery": ["moor", "woods"], "passing": []})
	assert_bool(Scenery.ground_kinds(piece["scenery"]).is_equal_approx(Color(0.5, 0, 0.5, 0))).is_true()
	var node: Node3D = auto_free(Scenery.build_ground(piece))
	var ground: MeshInstance3D = node.find_child("Ground", false, false)
	assert_object(ground.material_override).is_equal(PlaceBuilder.ground_material())
	var custom: PackedFloat32Array = ground.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	assert_float(custom[0]).is_equal_approx(0.5, 0.001)
	assert_float(custom[2]).is_equal_approx(0.5, 0.001)


func test_the_road_is_painted_and_the_ground_beside_it_worn() -> void:
	var piece := _piece({"feature": "straight", "scenery": ["meadow"], "passing": []})
	var node: Node3D = auto_free(Scenery.build_ground(piece))
	var road: MeshInstance3D = node.find_child("Road", false, false)
	assert_object(road.material_override).is_equal(PlaceBuilder.road_material())
	# UV.x runs across the road, edge to edge.
	var across: PackedVector2Array = road.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var widest := 0.0
	for uv in across:
		widest = maxf(widest, absf(uv.x))
	assert_float(widest).is_equal_approx(1.0, 0.001)
	# The ground knows how far each point is from the road (its verge), on a road but not a river.
	var ground: MeshInstance3D = node.find_child("Ground", false, false)
	var verge: PackedFloat32Array = ground.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM1]
	assert_float(verge[1]).is_equal(1.0)
	var river := _piece({"feature": "straight", "scenery": ["meadow"], "passing": [], "mode": "river"})
	var wet: Node3D = auto_free(Scenery.build_ground(river))
	var bank: MeshInstance3D = wet.find_child("Ground", false, false)
	assert_float((bank.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM1] as PackedFloat32Array)[1]).is_equal(0.0)


func test_a_dale_floor_is_grass_not_mud() -> void:
	var down := Route.next_piece({}, {"feature": "downhill", "scenery": ["meadow"], "passing": []}, 1, 0)
	var piece := Route.next_piece(down, {"feature": "straight", "scenery": ["meadow"], "passing": []}, 1, 1)
	assert_float(Route.height(piece, 40.0, 10.0)).is_less(-1.0)
	var node: Node3D = auto_free(Scenery.build_ground(piece))
	var ground: MeshInstance3D = node.find_child("Ground", false, false)
	var mud := PlaceBuilder.MUD.srgb_to_linear()
	for colour in ground.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		assert_float((colour as Color).g - mud.g).is_greater(0.0)
