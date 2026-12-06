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
	# Built in its own footprint, measured when it was designed.
	var design: Dictionary = world.data["designs"]["ruined tower"]
	assert_array(design["foot_m"]).has_size(3)
	var foot := MadeShapes.foot_for(design, Footprint.of(Catalogue.find(Catalogue.load_from(), str(chosen["asset"])), int(chosen["variant"])))
	var box := Footprint.bounds(tower)
	assert_float(box.size.x).is_less_equal(float(foot["size"][0]) + 0.01)
	assert_float(box.size.z).is_less_equal(float(foot["size"][1]) + 0.01)
	assert_float(box.size.y).is_greater(1.0)


func test_a_new_thing_visited_is_designed_people_too() -> void:
	# Autoplay: visiting "the woman" added the shrine, "the figure" a hut: the kit has no people.
	var backend: Node = auto_free(FakeBackend.new())
	add_child(backend)
	var subs := []
	var visit := {"kind": "visit", "to": {"id": "woman", "new": true, "asset": "shrine", "relations": []}}
	assert_bool(StandIns.visit_swapped(visit, Catalogue.load_from(), subs)).is_true()
	assert_str(visit["to"]["asset"]).is_equal("crate")
	assert_array(subs.map(func(s): return s["asked"])).is_equal(["woman"])
	var world := Kept.new()
	assert_int(await StandInDesigns.make(backend, world, subs, "A woman with silver hair beckons us closer.")).is_equal(1)
	assert_bool(MadeShapes.design_for("woman").is_empty()).is_false()
	# The kit's own (a hut visited is a hut), and somewhere already there, are left.
	var hut := {"kind": "visit", "to": {"id": "hut", "new": true, "asset": "building_hut", "relations": []}}
	assert_bool(StandIns.visit_swapped(hut, Catalogue.load_from(), [])).is_false()
	var there := {"kind": "visit", "to": {"id": "figure", "new": false, "asset": "shrine", "relations": []}}
	assert_bool(StandIns.visit_swapped(there, Catalogue.load_from(), [])).is_false()


func test_a_design_loses_parts_that_are_the_places_other_things() -> void:
	# Live: the monastery came with its bell tower, cloister and garden as parts, each a feature too.
	var monastery := {"family": "building", "params": {"width": 10.0, "depth": 8.0}, "usual_size_m": 20.0,
		"parts": [{"name": "bell tower", "shape": "cylinder", "on": "walls", "size": [2, 12, 2]}, {"name": "cloister", "shape": "box", "on": "walls", "size": [12, 1, 12]},
			{"name": "arched door", "shape": "box", "on": "walls", "size": [0.2, 2, 1]}]}
	monastery["foot_m"] = [0.0, 0.0, 0.0]
	MadeShapes.designs = {"monastery": monastery}
	var place := {"features": [{"id": "monastery"}, {"id": "bell_tower"}, {"id": "cloister"}]}
	StandInDesigns._not_others(place)
	assert_array(monastery["parts"].map(func(p): return p["name"])).is_equal(["arched door"])
	assert_float(monastery["foot_m"].max()).is_equal_approx(20.0, 0.05)


func test_a_designed_thing_takes_its_own_room_in_a_place() -> void:
	# A castle stood in for by a hut was laid out and built hut-sized (5.5 m).
	var castle := {"family": "building", "params": {"width": 30.0, "depth": 24.0, "storeys": 3}, "usual_size_m": 40.0}
	castle["foot_m"] = MadeShapes.measure_design(castle, 40.0)
	assert_float(maxf(castle["foot_m"][0], castle["foot_m"][1])).is_equal_approx(40.0, 0.5)
	MadeShapes.designs = {"castle": castle}
	var place := {"type": "hamlet", "features": [{"id": "castle", "asset": "building_hut", "implied": false, "relations": [{"rel": "near", "target": "road"}]},
		{"id": "well", "asset": "well", "implied": true, "relations": [{"rel": "near", "target": "castle"}]}], "props": []}
	var plan := Layout.plan(place, Catalogue.load_from(), 1)
	assert_array(plan["placements"].map(func(p): return p["id"])).contains(["castle", "well"])
	var built: Node3D = auto_free(PlaceBuilder.build(plan, Catalogue.load_from()))
	var box := Footprint.bounds(built.find_child("castle", false, false))
	assert_float(maxf(box.size.x, box.size.z)).is_greater(MadeShapes.WIDEST - 1.0)
	assert_float(maxf(box.size.x, box.size.z)).is_less_equal(MadeShapes.WIDEST + 0.05)
	# Designs from before foot_m keep the stand-in's room.
	assert_array(MadeShapes.foot_for({"family": "building"}, {"size": [5.0, 5.0], "height": 6.0})["size"]).is_equal([5.0, 5.0])
	# Giant, huge and little, said just before it.
	assert_float(StandInDesigns._said_size("A giant tortoise dozed on the bank", "tortoise")).is_equal(4.0)
	assert_float(StandInDesigns._said_size("a huge old oak", "oak")).is_equal(2.0)
	assert_float(StandInDesigns._said_size("a little chapel, and a giant beside it", "chapel")).is_equal(0.67)
	assert_float(StandInDesigns._said_size("A tortoise dozed by a giant", "tortoise")).is_equal(1.0)


func test_things_quietly_built_as_something_else_are_stood_in_for() -> void:
	var feature := func(id: String, asset: String) -> Dictionary: return {"id": id, "asset": asset, "implied": false, "relations": []}
	var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("green", "ground_square"), feature.call("statue", "shrine"),
		feature.call("gallows", "rock"), feature.call("yew", "tree_oak"), feature.call("sleeping_dragon", "campfire"), feature.call("mill_2", "building_mill"),
		feature.call("windmill", "building_mill"), feature.call("ring", "crate"), feature.call("tortoise", "rock")]}}
	var subs := []
	var changed := StandIns.swapped(spec, Catalogue.load_from(), subs)
	# The kit's own words (a statue is a shrine, a mill a mill), ground, plants and "ring" are left.
	assert_array(changed.map(func(f): return f["id"])).is_equal(["gallows", "sleeping_dragon", "windmill", "tortoise"])
	assert_array(subs.map(func(s): return [s["asked"], s["was"], s["stand_in"]])).is_equal(
		[["gallows", "rock", true], ["sleeping dragon", "campfire", true], ["windmill", "building_mill", true], ["tortoise", "rock", true]])
	# At most five stand-ins: with five already, the tortoise waits.
	var full := spec.duplicate(true)
	full["place"]["features"][8]["asset"] = "rock"
	var five := [1, 2, 3, 4, 5].map(func(n): return {"asked": "thing %d" % n, "used": "crate", "stand_in": true})
	StandIns.swapped(full, Catalogue.load_from(), five)
	assert_str(full["place"]["features"][8]["asset"]).is_equal("rock")
	# A fountain built as the well (the structures' stand-in) is designed; a cottage built as the hut is the kit's mismatch, not a swap.
	var square := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("fountain", "well"), feature.call("cottage", "building_hut")]}}
	assert_array(StandIns.swapped(square, Catalogue.load_from(), []).map(func(f): return f["id"])).is_equal(["fountain"])
	# The setting isn't a thing to design (autoplay: a feature "river" built as the bridge became a lump).
	var river := {"kind": "arrive", "place": {"type": "forest_clearing", "features": [feature.call("river", "bridge_wooden"), feature.call("stream", "jetty")]}}
	assert_array(StandIns.swapped(river, Catalogue.load_from(), [])).is_empty()
	# A word matched by meaning is the kit's (bench: the wharf as the jetty was swapped for a crate);
	# a swap replaces the substitution spotted before it (the tents a market stall stood for).
	var wharf := {"kind": "arrive", "place": {"type": "river_crossing", "features": [feature.call("wharf", "jetty"), feature.call("tents", "market_stall")]}}
	var spotted := [{"asked": "tent", "used": "market_stall", "how": "detected"}]
	StandIns.swapped(wharf, Catalogue.load_from(), spotted, "", {"wharf": {"asset": "jetty", "closeness": 0.6, "sure": true}})
	assert_str(wharf["place"]["features"][0]["asset"]).is_equal("jetty")
	assert_array(spotted.map(func(s): return [s["asked"], s["how"]])).is_equal([["tent", "swapped"]])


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


func test_a_kit_thing_said_to_be_made_of_something_else_is_designed_as_said() -> void:
	# The stilt village: "huts on stilts" were the kit's hut on the ground.
	var feature := func(id: String, asset: String) -> Dictionary: return {"id": id, "asset": asset, "implied": false, "relations": []}
	var cases := {
		"In the swamp we found a village of huts on stilts.": ["huts", "building_hut", "stilt hut"],
		"A cottage made entirely of gingerbread stood in the glade.": ["cottage", "building_cottage", "gingerbread cottage"],
		"We passed a chapel of glass on the hill.": ["chapel", "building_chapel", "glass chapel"],
	}
	for said in cases:
		var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call(cases[said][0], cases[said][1])]}}
		var subs := []
		StandIns.narrowed(said, spec, Catalogue.load_from(), subs)
		assert_array(subs.map(func(s): return s["asked"])).override_failure_message(said).is_equal([cases[said][2]])
	# What the kit's are made of, a bare "of" that isn't stuff, and plain huts stay the kit's.
	for said in ["A cottage made of stone.", "The cottage of the miller.", "An inn of good repute.", "A hut by the water.", "The woodcutter's hut."]:
		var spec := {"kind": "arrive", "place": {"type": "hamlet", "features": [feature.call("cottage", "building_cottage"), feature.call("inn", "building_inn"), feature.call("hut", "building_hut")]}}
		var subs := []
		StandIns.narrowed(said, spec, Catalogue.load_from(), subs)
		assert_array(subs).override_failure_message(said).is_empty()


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
