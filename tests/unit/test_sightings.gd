extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What's seen on a journey (M11): "we go over a hill and then we see birds" keeps both. The
## storyteller's sightings go in the part of the way they're seen in: a kit thing (a ruined chapel)
## in its "passing", anything else designed and in its "made", as many as were seen; scenery puts
## them beside the way, in the air or far off, and builds them from their designs. What the
## narration doesn't say is left out.

const Sightings = preload("res://scripts/make/sightings.gd")
const StandInDesigns = preload("res://scripts/make/stand_in_designs.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Route = preload("res://scripts/journey/route.gd")
const Scenery = preload("res://scripts/journey/scenery.gd")


## A world that keeps what it's given, and counts its saves.
class Kept:
	extends RefCounted
	var data := {}
	var saves := 0

	func save() -> void:
		saves += 1


func after_test() -> void:
	FakeBackend.sighted = []
	MadeShapes.designs = {}


func test_both_parts_of_a_journey_keep_what_is_seen_in_them() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.sighted = [{"name": "ruined chapel", "count": 1, "where": "beside_the_road", "size_m": 9.0, "part": 1},
		{"name": "birds", "count": 12, "where": "in_the_air", "size_m": 0.5, "part": 2},
		{"name": "hill", "count": 1, "where": "far_off", "size_m": 50.0, "part": 1},
		{"name": "fish", "count": 5, "where": "on_the_water", "size_m": 0.5, "part": 2}]
	var result := {"spec": {"kind": "travel", "travel": {"mode": "road", "segments": [
		{"feature": "hill_crest", "side": "either", "scenery": ["hills"], "passing": []},
		{"feature": "straight", "side": "either", "scenery": ["meadow"], "passing": []}]}}, "substitutions": []}
	var world := Kept.new()
	var said := "We go over a hill past a ruined chapel, and then we see birds."
	var stages := []
	var made: Array = await StandInDesigns.after(backend, world, Catalogue.load_from(), result, said, func(what, w): stages.append("%s %s" % [what, w]))
	var segments: Array = result["spec"]["travel"]["segments"]
	# The chapel's the kit's, in the first part; the birds designed, a dozen, in the second; a hill's land,
	# not a thing; and fish weren't said.
	assert_array(segments[0]["passing"]).is_equal(["building_chapel"])
	assert_bool(segments[0].has("made")).is_false()
	assert_array(segments[1]["made"]).is_equal([{"words": "bird", "count": 12, "where": "in_the_air", "size_m": 0.5}])
	assert_array(stages).is_equal(["seeing ", "designing bird"])
	assert_array(made).is_equal(["the kit's ruined chapel", "bird ×12 overhead"])
	assert_bool(world.data["designs"].has("bird")).is_true()
	assert_int(world.saves).is_greater(0)


func test_scenery_builds_what_was_designed_in_the_air_and_by_the_way() -> void:
	MadeShapes.designs = {"bird": FakeBackend.new().designed("thing"), "deer": FakeBackend.new().designed("thing")}
	var segment := {"feature": "straight", "scenery": ["meadow"], "passing": [],
		"made": [{"words": "bird", "count": 12, "where": "in_the_air", "size_m": 0.5}, {"words": "deer", "count": 3, "where": "beside_the_road", "size_m": 1.8}]}
	var piece := Route.next_piece({}, segment, 1, 0)
	var catalogue := Catalogue.load_from()
	var made: Array = Scenery.plan(piece, catalogue).filter(func(i): return i["kind"] == "made")
	var birds: Array = made.filter(func(i): return i["design"] == "bird")
	var deer: Array = made.filter(func(i): return i["design"] == "deer")
	assert_int(birds.size()).is_equal(12)
	assert_int(deer.size()).is_equal(3)
	for bird in birds:
		assert_float(float(bird["at"][1]) - Route.height(piece, float(bird["s"]), float(bird["lat"]))).is_greater_equal(10.0)
	for each in deer:
		# Off the road, on the ground.
		assert_float(absf(float(each["lat"]))).is_greater(Route.HALF["road"] + 1.0)
		assert_float(float(each["at"][1])).is_equal_approx(Route.height(piece, float(each["s"]), float(each["lat"])), 0.05)
	var node: Node3D = auto_free(Scenery.build_item(deer[0], catalogue, 1))
	assert_bool(node.has_meta("made_shape")).is_true()
	assert_int(node.get_child(0).get_child_count()).is_equal(3)
	# The same seed, the same places.
	assert_array(Scenery.plan(piece, catalogue).filter(func(i): return i["kind"] == "made")).is_equal(made)


func test_nothing_is_in_the_air_unless_the_narration_says_so() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.sighted = [{"name": "deer", "count": 4, "where": "in_the_air", "size_m": 1.5, "part": 1}]
	var segments := [{"feature": "valley", "side": "either", "scenery": ["meadow"], "passing": []}]
	var grazing := await Sightings.find(backend, "Down into a valley where deer grazed.", segments)
	assert_str(grazing[0]["where"]).is_equal("beside_the_road")
	var leaping := await Sightings.find(backend, "Down into a valley where deer leapt high into the air.", segments)
	assert_str(leaping[0]["where"]).is_equal("in_the_air")


func test_what_the_place_has_stays_at_the_place() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	FakeBackend.sighted = [{"name": "gallows", "count": 1, "where": "beside_the_road", "size_m": 4.0, "part": 1},
		{"name": "crows", "count": 6, "where": "in_the_air", "size_m": 0.5, "part": 1}]
	var result := {"spec": {"kind": "arrive", "travel": {"mode": "road", "segments": [{"feature": "straight", "side": "either", "scenery": ["fields"], "passing": []}]},
		"place": {"type": "inn", "features": [{"id": "old_gallows", "asset": "well", "implied": false, "relations": []}]}}, "substitutions": []}
	await StandInDesigns.after(backend, null, Catalogue.load_from(), result, "Crows wheeled over the fields as we came to an inn with a gallows.")
	var segment: Dictionary = result["spec"]["travel"]["segments"][0]
	assert_array(segment["made"].map(func(m): return m["words"])).is_equal(["crow"])
