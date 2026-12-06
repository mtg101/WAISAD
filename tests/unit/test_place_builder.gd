extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Building a place from its plan: the ground, road and water, every placement where the plan
## says, lanterns lit (in the lamps group) and chimneys smoking; a feature with a made shape (M9)
## built as that shape, inside its stand-in's footprint.

const Layout = preload("res://scripts/layout/layout.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const KitTest = preload("res://tests/data/test_kit.gd")
const LayoutTest = preload("res://tests/unit/test_layout.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const FakeShapeMaker = preload("res://scripts/mesh/fake_shape_maker.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")


func after_test() -> void:
	MadeShapes.use({})


func _plan(fixture_name: String) -> Dictionary:
	for fixture in FakeBackend.load_fixtures(FakeBackend.FOLDER):
		if fixture["file"] == fixture_name + ".json":
			return Layout.plan(fixture["spec"]["place"], Catalogue.load_from(), 1, LayoutTest.footprint)
	return {}


func test_every_placement_is_built_where_the_plan_says() -> void:
	var plan := _plan("ferry_at_the_river")
	var place: Node3D = auto_free(PlaceBuilder.build(plan, Catalogue.load_from()))
	for part in ["Ground", "Beyond", "Road", "Water"]:
		assert_object(place.find_child(part, false, false)).is_not_null()
	for placement in plan["placements"]:
		var node := place.find_child(placement["id"], false, false) as Node3D
		assert_object(node).override_failure_message("%s wasn't built" % placement["id"]).is_not_null()
		assert_vector(node.position).is_equal_approx(Vector3(placement["at"][0], placement["at"][1], placement["at"][2]), Vector3.ONE * 0.001)
		var turn := deg_to_rad(float(placement["turn"]))
		assert_vector(Vector2(node.basis.z.x, node.basis.z.z)).is_equal_approx(Vector2(sin(turn), cos(turn)), Vector2.ONE * 0.001)


func test_lanterns_are_lamps_and_chimneys_smoke() -> void:
	var plan := _plan("inn_at_nightfall")
	var place: Node3D = auto_free(PlaceBuilder.build(plan, Catalogue.load_from()))
	var lamps := place.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.is_in_group("lamps"))
	assert_int(lamps.size()).is_equal(3)
	if KitTest.have_models():
		assert_object(place.find_child("inn", false, false).find_child("Smoke", false, false)).is_not_null()


func test_a_place_with_no_river_has_no_water() -> void:
	var place: Node3D = auto_free(PlaceBuilder.build(_plan("inn_at_nightfall"), Catalogue.load_from()))
	assert_object(place.find_child("Water", false, false)).is_null()


func test_ground_named_for_water_is_water() -> void:
	# The stilt village's "black water", laid out as a yard, was a brown yard.
	var place := {"type": "hamlet", "features": [{"id": "huts", "asset": "building_hut", "implied": false, "relations": [{"rel": "near", "target": "road"}]},
		{"id": "black_water", "asset": "ground_yard", "implied": true, "relations": [{"rel": "beside", "target": "huts"}]},
		{"id": "yard", "asset": "ground_yard", "implied": false, "relations": [{"rel": "near", "target": "huts"}]}], "props": []}
	var built: Node3D = auto_free(PlaceBuilder.build(Layout.plan(place, Catalogue.load_from(), 1, LayoutTest.footprint), Catalogue.load_from()))
	assert_object(built.find_child("black_water", false, false).find_child("Pond", true, false)).is_not_null()
	assert_object(built.find_child("yard", false, false).find_child("Pond", true, false)).is_null()
	assert_bool(PlaceBuilder.named_water("duck_ponds_2")).is_true()
	assert_bool(PlaceBuilder.named_water("watermill")).is_false()


func test_a_feature_with_a_made_shape_is_built_as_it_inside_its_footprint() -> void:
	var plan := _plan("market_of_tents")
	var features: Array = plan["placements"].filter(func(p): return p["from"] == "feature" and Workshop.worth(str(p["id"]).replace("_", " ")) != "" and p.get("mount", "") == "")
	var chosen: Dictionary = features[0]
	var word := Workshop.worth(str(chosen["id"]).replace("_", " "))
	MadeShapes.use({word: {"obj": FakeShapeMaker.box()}})
	var place: Node3D = auto_free(PlaceBuilder.build(plan, Catalogue.load_from()))
	var made: Array = place.get_children().filter(func(n): return n.has_meta("made_shape"))
	assert_array(made.map(func(n): return str(n.name))).contains([str(chosen["id"])])
	var node: Node3D = place.find_child(str(chosen["id"]), false, false)
	assert_bool(node.has_meta("made_shape")).is_true()
	# Inside the stand-in's footprint: no wider or deeper, and not too tall.
	var foot := Footprint.of(Catalogue.find(Catalogue.load_from(), str(chosen["asset"])), int(chosen["variant"]))
	var box := Footprint.bounds(node)
	assert_float(box.size.x).is_less_equal(float(foot["size"][0]) + 0.01)
	assert_float(box.size.z).is_less_equal(float(foot["size"][1]) + 0.01)
	assert_float(box.size.y).is_less_equal(float(foot["height"]) * MadeShapes.TALLER + 0.01)
	assert_float(maxf(box.size.x, box.size.z)).is_greater(0.1)
	# Things it doesn't name keep their kit models; nothing at all without shapes.
	MadeShapes.use({})
	var plain: Node3D = auto_free(PlaceBuilder.build(plan, Catalogue.load_from()))
	assert_array(plain.get_children().filter(func(n): return n.has_meta("made_shape"))).is_empty()
