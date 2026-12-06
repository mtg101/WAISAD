extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Things a place's narration named that the kit has nothing for (M9) get a stand-in of about the
## right size, so they're laid out and built, and their made shapes have somewhere to go: a tower
## a building's size, a gallows a structure's, a lantern-sized thing a prop's. Journeys are left
## alone, and the stand-in's size never comes from the nearest piece in meaning. The storyteller
## designs each stood-in thing (M11), once, and the place builds it from its design, inside the
## stand-in's footprint.

const StandIns = preload("res://scripts/spec/stand_ins.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const Layout = preload("res://scripts/layout/layout.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const StandInDesigns = preload("res://scripts/make/stand_in_designs.gd")
const MadeShapes = preload("res://scripts/mesh/made_shapes.gd")
const PlaceBuilder = preload("res://scripts/build/place_builder.gd")
const Footprint = preload("res://scripts/layout/footprint.gd")


## A world that keeps what it's given, and counts its saves.
class Kept:
	extends RefCounted
	var data := {}
	var saves := 0

	func save() -> void:
		saves += 1


func after_test() -> void:
	FakeBackend.scripted = []
	MadeShapes.designs = {}


func test_the_size_of_a_thing_from_its_words() -> void:
	assert_str(StandIns.size_of("ruined tower")).is_equal("building")
	assert_str(StandIns.size_of("lighthouse")).is_equal("building")
	assert_str(StandIns.size_of("farmhouse")).is_equal("building")
	assert_str(StandIns.size_of("gallows")).is_equal("structure")
	assert_str(StandIns.size_of("standing stone")).is_equal("structure")
	assert_str(StandIns.size_of("scarecrow")).is_equal("prop")
	assert_str(StandIns.size_of("beehive")).is_equal("prop")


func test_things_built_as_nothing_get_a_stand_in_in_a_place() -> void:
	var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [{"id": "chapel", "asset": "building_chapel", "implied": false, "relations": []}]}}
	var subs := [
		{"asked": "ruined tower", "used": "nothing", "how": "detected", "nearest": "building_chapel", "closeness": 0.45},
		{"asked": "lighthouse", "used": "nothing", "how": "detected", "nearest": "lantern", "closeness": 0.508},
		{"asked": "scarecrow", "used": "nothing", "how": "detected"},
		{"asked": "dull grey", "used": "nothing", "how": "detected"},
		{"asked": "tents", "used": "market_stall", "how": "declared"},
	]
	var added := StandIns.add(spec, subs)
	assert_array(added.map(func(f): return [f["id"], f["asset"]])).is_equal([["ruined_tower", "building_hut"], ["lighthouse", "building_hut"], ["scarecrow", "crate"]])
	assert_int(spec["place"]["features"].size()).is_equal(4)
	# Marked as stood in for; colours and kit pieces left alone.
	assert_str(subs[0]["used"]).is_equal("building_hut")
	assert_bool(subs[0]["stand_in"]).is_true()
	assert_str(subs[3]["used"]).is_equal("nothing")
	assert_str(subs[4]["used"]).is_equal("market_stall")
	# Not twice.
	assert_array(StandIns.add(spec, [{"asked": "ruined tower", "used": "nothing"}])).is_empty()


func test_a_journey_gets_no_stand_ins() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": []}}
	assert_array(StandIns.add(spec, [{"asked": "ruined tower", "used": "nothing"}])).is_empty()


func test_a_narrated_place_with_a_ruined_tower_lays_it_out() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var service := NarrationService.new(backend)
	var said := "By noon the road dropped into a little hamlet with a chapel and a well on the green, and a ruined tower above it."
	# The hamlet fixture's reply, with this narration as what was meant (its own doesn't name the tower).
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/canned/hamlet_green.json"))["spec"]
	spec["meant"] = said
	FakeBackend.scripted = [JSON.stringify(spec, "", false)]
	var result: Dictionary = await service.narrate(said, {"time_of_day": "dusk", "weather": "clear"})
	assert_bool(result["ok"]).is_true()
	var features: Array = result["spec"]["place"]["features"]
	assert_array(features.map(func(f): return f["id"])).contains(["ruined_tower"])
	var plan := Layout.plan(result["spec"]["place"], Catalogue.load_from(), 1)
	assert_array(plan["placements"].map(func(p): return p["id"])).contains(["ruined_tower"])


func test_a_stood_in_thing_is_designed_once_and_built_from_its_design() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var service := NarrationService.new(backend)
	var said := "By noon the road dropped into a little hamlet with a chapel and a well on the green, and a ruined tower above it."
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/canned/hamlet_green.json"))["spec"]
	spec["meant"] = said
	FakeBackend.scripted = [JSON.stringify(spec, "", false)]
	var result: Dictionary = await service.narrate(said, {"time_of_day": "dusk", "weather": "clear"})
	var world := Kept.new()
	var stages := []
	assert_int(await StandInDesigns.make(backend, world, result["substitutions"], said, func(what, w): stages.append("%s %s" % [what, w]))).is_equal(1)
	assert_array(stages).is_equal(["designing ruined tower"])
	assert_array(world.data["designs"]["ruined tower"]["parts"]).has_size(3)
	assert_int(world.saves).is_equal(1)
	# Not designed again.
	assert_int(await StandInDesigns.make(backend, world, result["substitutions"], said)).is_equal(0)
	var plan := Layout.plan(result["spec"]["place"], Catalogue.load_from(), 1)
	var place: Node3D = auto_free(PlaceBuilder.build(plan, Catalogue.load_from()))
	var tower: Node3D = place.find_child("ruined_tower", false, false)
	assert_bool(tower.has_meta("made_shape")).is_true()
	var chosen: Dictionary = plan["placements"].filter(func(p): return p["id"] == "ruined_tower")[0]
	var foot := Footprint.of(Catalogue.find(Catalogue.load_from(), str(chosen["asset"])), int(chosen["variant"]))
	var box := Footprint.bounds(tower)
	assert_float(box.size.x).is_less_equal(float(foot["size"][0]) + 0.01)
	assert_float(box.size.z).is_less_equal(float(foot["size"][1]) + 0.01)
	assert_float(box.size.y).is_greater(1.0)


func test_things_quietly_built_as_something_else_are_stood_in_for() -> void:
	var feature := func(id: String, asset: String) -> Dictionary: return {"id": id, "asset": asset, "implied": false, "relations": []}
	var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("green", "ground_square"), feature.call("statue", "shrine"),
		feature.call("gallows", "rock"), feature.call("yew", "tree_oak"), feature.call("sleeping_dragon", "campfire"), feature.call("mill_2", "building_mill"),
		feature.call("windmill", "building_mill"), feature.call("ring", "crate"), feature.call("tortoise", "rock")]}}
	var subs := []
	var changed := StandIns.swapped(spec, Catalogue.load_from(), subs)
	# The kit's own words (a statue is a shrine, a mill a mill), ground, plants and "ring" are left.
	assert_array(changed.map(func(f): return [f["id"], f["asset"]])).is_equal([["gallows", "well"], ["sleeping_dragon", "crate"], ["windmill", "building_hut"]])
	assert_array(subs.map(func(s): return [s["asked"], s["was"], s["stand_in"]])).is_equal([["gallows", "rock", true], ["sleeping dragon", "campfire", true], ["windmill", "building_mill", true]])
	# At most three stand-ins: the tortoise waits.
	assert_str(spec["place"]["features"][8]["asset"]).is_equal("rock")


func test_a_feature_named_for_part_of_what_was_said_is_stood_in_for() -> void:
	# Seen in play: "a windmill" became a feature "mill" (the kit's watermill), "a stone gryphon
	# statue" a "statue" (the kit's shrine). What it's like (stone, old, thatched) and names don't count.
	var feature := func(id: String, asset: String) -> Dictionary: return {"id": id, "asset": asset, "implied": false, "relations": []}
	var said := "At dusk we came to the Black Swan Inn on a green, with a windmill turning on the hill above it, a stone gryphon statue by the old well and a thatched cottage."
	var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("green", "ground_square"), feature.call("inn", "building_inn"),
		feature.call("mill", "building_mill"), feature.call("statue", "shrine"), feature.call("well", "well"), feature.call("cottage", "building_cottage")]}}
	var subs := []
	var changed := StandIns.narrowed(said, spec, Catalogue.load_from(), subs)
	# Renamed to what was said, so the design's found by its name.
	assert_array(changed.map(func(f): return [f["id"], f["asset"]])).is_equal([["windmill", "building_hut"], ["gryphon_statue", "well"]])
	assert_array(subs.map(func(s): return [s["asked"], s["was"], s["how"]])).is_equal([["windmill", "building_mill", "narrowed"], ["gryphon statue", "shrine", "narrowed"]])
	# Shaped like something: a teapot cottage; and its spout is part of it, not a thing of its own.
	var teapot_said := "The lane ended at a hamlet where one cottage was shaped like a giant teapot, steam curling from its spout."
	# Live, the storyteller split it in two, a cottage and a teapot: one teapot cottage is designed.
	var teapot := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("cottage", "building_cottage"), feature.call("spout", "lantern"),
		{"id": "teapot", "asset": "rock", "implied": true, "relations": [{"rel": "near", "target": "cottage"}]}, {"id": "path", "asset": "ground_yard", "implied": false, "relations": [{"rel": "near", "target": "teapot"}]}]}}
	var teapot_subs := []
	StandIns.swapped(teapot, Catalogue.load_from(), teapot_subs, teapot_said)
	StandIns.narrowed(teapot_said, teapot, Catalogue.load_from(), teapot_subs)
	assert_array(teapot_subs.map(func(s): return s["asked"])).is_equal(["teapot cottage"])
	assert_array(teapot["place"]["features"].map(func(f): return f["id"])).is_equal(["teapot_cottage", "spout", "path"])
	assert_str(teapot["place"]["features"][2]["relations"][0]["target"]).is_equal("teapot_cottage")
	assert_bool(StandIns.part_of_something("Steam curls from its spout.", "spout")).is_true()
	assert_bool(StandIns.part_of_something("A spout stands by the road; its spout drips.", "spout")).is_false()
	# A watermill is the kit's mill.
	var water := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("mill", "building_mill")]}}
	assert_array(StandIns.narrowed("We came to a watermill by the ford.", water, Catalogue.load_from(), [])).is_empty()


func test_words_that_name_nothing_solid_lose_their_stand_in_and_are_not_asked_again() -> void:
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var result := {"spec": {"kind": "arrive", "place": {"type": "inn", "features": [{"id": "inn", "asset": "building_inn", "implied": false, "relations": []},
		{"id": "fine_supper", "asset": "building_hut", "implied": false, "relations": []}]}}, "substitutions": [{"asked": "fine supper", "used": "building_hut", "how": "detected", "stand_in": true}]}
	FakeBackend.scripted = [JSON.stringify({"sketch": "a hot meal on a plate", "family": "not_a_thing"})]
	var world := Kept.new()
	var stages := []
	var made: Array = await StandInDesigns.after(backend, world, Catalogue.load_from(), result, "We were promised a fine supper at the inn.", func(what, w): stages.append("%s %s" % [what, w]))
	assert_array(made).is_empty()
	assert_array(result["spec"]["place"]["features"].map(func(f): return f["id"])).is_equal(["inn"])
	assert_bool(result["substitutions"][0]["stand_in"]).is_false()
	assert_dict(MadeShapes.design_for("fine_supper")).is_empty()
	# Remembered: the next time it's dropped without asking.
	stages.clear()
	result["spec"]["place"]["features"].append({"id": "fine_supper", "asset": "building_hut", "implied": false, "relations": []})
	result["substitutions"][0]["stand_in"] = true
	await StandInDesigns.after(backend, world, Catalogue.load_from(), result, "Another fine supper.", func(what, w): stages.append("%s %s" % [what, w]))
	assert_array(stages).is_empty()
	assert_int(result["spec"]["place"]["features"].size()).is_equal(1)
