extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Mending the mechanical slips before the checks: people and parts of buildings taken out of the
## features, and an unmarked implied feature marked. Cases from the M1 bench.

const SpecRepair = preload("res://scripts/spec/spec_repair.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Coverage = preload("res://scripts/spec/coverage.gd")
const Layout = preload("res://scripts/layout/layout.gd")

const INN := "As night approached the carriage pulled into an inn, just as the rain started to fall."

var catalogue: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()


func _feature(id: String, asset: String, target: String = "road") -> Dictionary:
	return {"id": id, "asset": asset, "implied": false, "relations": [{"rel": "near", "target": target}]}


func _arrival(features: Array) -> Dictionary:
	return {"kind": "arrive", "place": {"type": "inn", "features": features, "props": [{"asset": "lantern", "count": 1, "near": "innkeeper"}], "people_hints": []}, "twist": "x", "substitutions": []}


func test_people_and_parts_are_taken_out_and_what_pointed_at_them_moves() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("innkeeper", "building_inn"), _feature("porch", "building_inn"), _feature("carriage", "carriage", "innkeeper")])
	var notes := SpecRepair.repair(INN, spec, catalogue)
	var ids: Array = spec["place"]["features"].map(func(f): return f["id"])
	assert_array(ids).is_equal(["inn", "carriage"])
	assert_str(spec["place"]["features"][1]["relations"][0]["target"]).is_equal("inn")
	assert_str(spec["place"]["props"][0]["near"]).is_equal("inn")
	assert_int(notes.size()).is_greater_equal(2)


## A feature by itself is by nothing: the relation's dropped, not sent back (the third night's long
## stretches: "'road' is related to itself").
func test_a_feature_by_itself_loses_that_relation() -> void:
	var spec := _arrival([_feature("inn", "building_inn", "inn"), _feature("stables", "building_stable", "inn")])
	var notes := SpecRepair.repair(INN, spec, catalogue)
	assert_array(spec["place"]["features"][0]["relations"]).is_empty()
	assert_str(spec["place"]["features"][1]["relations"][0]["target"]).is_equal("inn")
	assert_str(" ".join(PackedStringArray(notes))).contains("'inn' was related to itself")
	assert_array(SpecRules.problems(spec).filter(func(p): return str(p).contains("itself"))).is_empty()


## A feature built from the wrong piece, when its name has only one, is built from that one, not
## sent back (the fourth night: a fire from a lantern, a dock or a harbour, matched by meaning,
## from a yard). A word with two pieces (a bridge, stone or wooden) is left for the model, as is a
## name that fits its piece, even by a setting word (a market square as the square).
func test_the_wrong_piece_for_a_name_with_one_is_swapped() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("fire", "lantern"), _feature("dock", "ground_yard"), _feature("harbour", "ground_yard"), _feature("bridge", "building_hut"), _feature("market_square", "ground_square")])
	var meanings := {"harbour": {"asset": "jetty", "closeness": 0.9, "sure": true}}
	var notes := SpecRepair.repair(INN, spec, catalogue, "", meanings)
	var assets: Array = spec["place"]["features"].map(func(f): return f["asset"])
	assert_array(assets).is_equal(["building_inn", "campfire", "jetty", "jetty", "building_hut", "ground_square"])
	assert_str(" ".join(PackedStringArray(notes))).contains("'fire' was built from lantern: a fire is campfire")
	var mismatched: Array = Coverage.check(INN, spec, catalogue, meanings)["mismatched"]
	assert_array(mismatched).has_size(1)
	assert_str(str(mismatched[0])).contains("'bridge'")


func test_the_first_unnamed_feature_is_marked_implied() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("carriage", "carriage"), _feature("stables", "building_stable"), _feature("yard", "ground_yard")])
	spec["place"]["props"] = []
	SpecRepair.repair(INN, spec, catalogue)
	var implied: Array = spec["place"]["features"].filter(func(f): return f["implied"]).map(func(f): return f["id"])
	assert_array(implied).is_equal(["stables"])
	assert_array(SpecRules.problems(spec)).is_empty()


func test_a_spec_that_needs_nothing_is_left_alone() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("stables", "building_stable")])
	spec["place"]["features"][1]["implied"] = true
	spec["place"]["props"] = []
	var unchanged := spec.duplicate(true)
	assert_array(SpecRepair.repair(INN, spec, catalogue)).is_empty()
	assert_dict(spec).is_equal(unchanged)


func test_the_time_and_weather_stay_put_unless_the_narration_changes_them() -> void:
	var journey := func(time_to: String, weather_to: String) -> Dictionary:
		return {"kind": "travel", "time_of_day": {"from": "dusk", "to": time_to}, "weather": {"from": "clear", "to": weather_to}, "travel": {"mode": "road", "segments": [{"feature": "straight", "scenery": [], "passing": []}]}}
	# Only the weather's said: the time stays at dusk.
	var spec: Dictionary = journey.call("night", "rain")
	var notes := SpecRepair.repair("Then the heavens opened and it rained.", spec, catalogue)
	assert_str(spec["time_of_day"]["to"]).is_equal("dusk")
	assert_str(spec["weather"]["to"]).is_equal("rain")
	assert_int(notes.size()).is_equal(1)
	# Nothing's said of either: both stay.
	spec = journey.call("night", "fog")
	SpecRepair.repair("We kept going along the lane.", spec, catalogue)
	assert_str(spec["time_of_day"]["to"]).is_equal("dusk")
	assert_str(spec["weather"]["to"]).is_equal("clear")
	# Both said: both change.
	spec = journey.call("night", "fog")
	SpecRepair.repair("By midnight a thick mist had come down.", spec, catalogue)
	assert_str(spec["time_of_day"]["to"]).is_equal("night")
	assert_str(spec["weather"]["to"]).is_equal("fog")


func test_what_a_journey_passes_is_only_what_was_said() -> void:
	var spec := {"kind": "travel", "time_of_day": {"from": "day", "to": "day"}, "weather": {"from": "clear", "to": "clear"},
		"travel": {"mode": "river", "segments": [{"feature": "straight", "scenery": ["fields"], "passing": ["barrel", "fence", "building_mill", "signpost"]}]},
		"substitutions": [{"asked": "old tower", "used": "building_mill"}]}
	SpecRepair.repair("We drifted past an old tower and a signpost.", spec, catalogue)
	assert_array(spec["travel"]["segments"][0]["passing"]).contains_exactly(["building_mill", "signpost"])


func test_a_journey_goes_the_way_it_says_and_fog_banks_need_fog() -> void:
	var spec := {"kind": "travel", "time_of_day": {"from": "night", "to": "night"}, "weather": {"from": "rain", "to": "rain"},
		"travel": {"mode": "river", "segments": [{"feature": "fog_bank", "scenery": ["hills"], "passing": []}]}, "substitutions": []}
	SpecRepair.repair("It's too far to walk, so we catch the railway north.", spec, catalogue)
	assert_str(spec["travel"]["mode"]).is_equal("rail")
	assert_str(spec["travel"]["segments"][0]["feature"]).is_equal("straight")
	spec["travel"]["segments"][0]["feature"] = "fog_bank"
	SpecRepair.repair("We rowed on into the mist.", spec, catalogue)
	assert_str(spec["travel"]["mode"]).is_equal("river")
	assert_str(spec["travel"]["segments"][0]["feature"]).is_equal("fog_bank")


func test_what_the_model_reads_as_meant_is_kept() -> void:
	var spec := {"kind": "travel", "narration_echo": ["pass an inn on the left"],
		"travel": {"mode": "road", "segments": [{"feature": "straight", "scenery": ["fields"], "passing": ["building_inn", "barrel"]}]}, "substitutions": []}
	SpecRepair.repair("We pass them in on the left.", spec, catalogue)
	assert_array(spec["travel"]["segments"][0]["passing"]).contains_exactly(["building_inn"])


func test_a_fork_or_turn_goes_the_way_the_narration_says() -> void:
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [
		{"feature": "fork", "side": "either", "scenery": [], "passing": []},
		{"feature": "crossroads", "side": "left", "scenery": [], "passing": []},
	]}, "substitutions": []}
	var notes := SpecRepair.repair("The lane forked, and we kept to the right, then at the crossroads we turned right.", spec, catalogue)
	assert_str(spec["travel"]["segments"][0]["side"]).is_equal("right")
	assert_str(spec["travel"]["segments"][1]["side"]).is_equal("right")
	assert_int(notes.filter(func(n): return str(n).begins_with("made the")).size()).is_equal(2)
	# Where something stands isn't a way to go.
	spec["travel"]["segments"][0]["side"] = "either"
	SpecRepair.repair("The lane forked by a shrine on the left.", spec, catalogue)
	assert_str(spec["travel"]["segments"][0]["side"]).is_equal("either")


func test_what_has_just_happened_where_the_traveller_is_is_not_built_again() -> void:
	var said := "After we crossed the bridge, the road climbed past a shrine."
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [
		{"feature": "bridge", "side": "either", "scenery": [], "passing": ["bridge_stone"]},
		{"feature": "hill_crest", "side": "either", "scenery": [], "passing": ["shrine"]},
	]}, "substitutions": []}
	var away := spec.duplicate(true)
	SpecRepair.repair(said, spec, catalogue, "on the road, just over a stone bridge")
	assert_str(spec["travel"]["segments"][0]["feature"]).is_equal("straight")
	assert_array(spec["travel"]["segments"][0]["passing"]).is_empty()
	assert_array(spec["travel"]["segments"][1]["passing"]).contains_exactly(["shrine"])
	# Anywhere else, the bridge is the first thing on the way.
	SpecRepair.repair(said, away, catalogue, "on the road through the fields")
	assert_str(away["travel"]["segments"][0]["feature"]).is_equal("bridge")


func test_the_same_one_again_where_the_traveller_is_is_not_built_again() -> void:
	# Autoplay: "the bridge creaks again as we continue over it" built a fifth bridge for one.
	var said := "The bridge creaks again as we continue over it, the driver urging the horses on."
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [
		{"feature": "bridge", "side": "either", "scenery": [], "passing": ["bridge_wooden"]}]}, "substitutions": []}
	var away := spec.duplicate(true)
	SpecRepair.repair(said, spec, catalogue, "over the bridge, at its midpoint")
	assert_str(spec["travel"]["segments"][0]["feature"]).is_equal("straight")
	assert_array(spec["travel"]["segments"][0]["passing"]).is_empty()
	# A bridge said anew is another bridge, wherever the traveller is.
	SpecRepair.repair("We come to a bridge over a stream.", away, catalogue, "over the bridge, at its midpoint")
	assert_str(away["travel"]["segments"][0]["feature"]).is_equal("bridge")


func test_the_travellers_own_ride_is_not_passed() -> void:
	# Autoplay: "we ride our horse-drawn carriage" put the kit's carriage on the way.
	var spec := {"kind": "travel", "travel": {"mode": "road", "segments": [
		{"feature": "bridge", "side": "either", "scenery": [], "passing": ["carriage", "bridge_wooden"]}]}, "substitutions": []}
	var notes := SpecRepair.repair("We ride our horse-drawn carriage over a rickety bridge.", spec, catalogue)
	assert_array(spec["travel"]["segments"][0]["passing"]).contains_exactly(["bridge_wooden"])
	assert_str(" ".join(PackedStringArray(notes))).contains("the traveller's own")
	var passed := {"kind": "travel", "travel": {"mode": "road", "segments": [
		{"feature": "straight", "side": "either", "scenery": [], "passing": ["carriage"]}]}, "substitutions": []}
	SpecRepair.repair("Our carriage rattles on as a carriage passes the other way.", passed, catalogue)
	assert_array(passed["travel"]["segments"][0]["passing"]).contains_exactly(["carriage"])


func test_things_put_by_the_place_itself_go_by_the_road() -> void:
	# The bench's woodcutter's clearing: the hut "near the clearing", which isn't a feature.
	var spec := _arrival([_feature("hut", "building_hut", "clearing"), _feature("fire", "campfire", "hut")])
	spec["place"]["type"] = "forest_clearing"
	spec["place"]["props"] = [{"asset": "barrel", "count": 1, "near": "forest_clearing"}]
	var notes := SpecRepair.repair("Deep in the pines we came to a clearing with a woodcutter's hut.", spec, catalogue)
	assert_str(spec["place"]["features"][0]["relations"][0]["target"]).is_equal("road")
	assert_str(spec["place"]["features"][1]["relations"][0]["target"]).is_equal("hut")
	assert_str(spec["place"]["props"][0]["near"]).is_equal("road")
	assert_str(" ".join(PackedStringArray(notes))).contains("isn't one of the place's things")
	# Autoplay: a hut by the "riverbank".
	var hut := _arrival([_feature("hut", "building_hut", "riverbank")])
	SpecRepair.repair("A small wooden hut built into the riverbank's slope.", hut, catalogue)
	assert_str(hut["place"]["features"][0]["relations"][0]["target"]).is_equal("river")
	assert_array(SpecRules.problems(spec)).is_empty()
	# The nights: a feature called by its piece or a word for it is that feature ("building_inn",
	# "green" for the square); anything else the place hasn't got (the hillside, the eaves) is the road.
	var hamlet := _arrival([_feature("inn", "building_inn"), _feature("square", "ground_square"), _feature("stables", "building_stable", "building_inn"),
			_feature("well", "well", "green"), _feature("cart", "cart", "hillside")])
	hamlet["place"]["props"] = [{"asset": "lantern", "count": 2, "near": "eaves"}]
	SpecRepair.repair("We roll into a hamlet with an inn, its stables and a well on the green, a cart up on the hillside.", hamlet, catalogue)
	var targets: Array = hamlet["place"]["features"].slice(2).map(func(f): return f["relations"][0]["target"])
	assert_array(targets).is_equal(["inn", "square", "road"])
	assert_str(hamlet["place"]["props"][0]["near"]).is_equal("road")
	assert_array(SpecRules.problems(hamlet).filter(func(p): return str(p).contains("isn't a feature"))).is_empty()


func test_kit_things_named_but_left_out_of_an_arrival_are_added() -> void:
	# The harbour town: "fishing boats tied up along the quay" built no boats, even when told.
	var said := "The road dropped to a little harbour town, fishing boats tied up along the quay and a cart by the wall."
	var spec := _arrival([_feature("harbour", "jetty")])
	var missing := ["boat", "cart"]
	var notes := SpecRepair.add_named(said, spec, missing, catalogue)
	var props: Array = spec["place"]["props"].filter(func(p): return p["asset"] != "lantern")
	assert_array(props.map(func(p): return [p["asset"], p["count"], p["near"]])).is_equal([["rowing_boat", 3, "harbour"], ["cart", 1, "harbour"]])
	assert_array(missing).is_empty()
	assert_int(notes.size()).is_equal(2)
	# Journeys are left alone.
	var journey := {"kind": "travel", "travel": {"mode": "road", "segments": []}}
	assert_array(SpecRepair.add_named(said, journey, ["boat"], catalogue)).is_empty()


func test_a_town_or_city_has_houses() -> void:
	# "A busy market square in the city" was a hamlet's green and a fountain.
	var spec := _arrival([_feature("square", "ground_square"), _feature("fountain", "well", "square")])
	var notes := SpecRepair.repair("We came into a busy market square in the city, stalls round a fountain.", spec, catalogue)
	var cottages: Array = spec["place"]["features"].filter(func(f): return f["asset"] == "building_cottage")
	assert_int(cottages.size()).is_equal(9)
	assert_str(" ".join(PackedStringArray(notes))).contains("a city")
	assert_array(SpecRules.problems(spec).filter(func(p): return str(p).contains("cottage"))).is_empty()
	spec["place"]["props"] = []
	var plan := Layout.plan(spec["place"], catalogue, 1)
	assert_int(plan["placements"].filter(func(p): return str(p["id"]).begins_with("cottage_")).size()).override_failure_message(str(plan["problems"])).is_equal(9)
	# A hamlet with its cottages is left alone, and so is a place that names none.
	var hamlet := _arrival([_feature("inn", "building_inn"), _feature("chapel", "building_chapel"), _feature("cottage", "building_cottage")])
	SpecRepair.repair("We reached a quiet village at dusk.", hamlet, catalogue)
	assert_int(hamlet["place"]["features"].size()).is_equal(3)
	var inn := _arrival([_feature("inn", "building_inn")])
	SpecRepair.repair("We stopped at an inn.", inn, catalogue)
	assert_int(inn["place"]["features"].size()).is_equal(1)
