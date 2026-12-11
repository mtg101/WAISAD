extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Does the world match the words: things named but not built, features built from the wrong
## asset, and substitutions the model didn't own up to. The cases are from the first play (5 Dec).

const Coverage = preload("res://scripts/spec/coverage.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")
const Workshop = preload("res://scripts/mesh/workshop.gd")
const Layout = preload("res://scripts/layout/layout.gd")

var catalogue: Dictionary


func before_test() -> void:
	catalogue = Catalogue.load_from()


func _arrival(features: Array, props: Array = [], substitutions: Array = []) -> Dictionary:
	return {"kind": "arrive", "place": {"type": "inn", "features": features, "props": props, "people_hints": []}, "substitutions": substitutions}


func _feature(id: String, asset: String) -> Dictionary:
	return {"id": id, "asset": asset, "implied": false, "relations": []}


func test_words_are_stemmed_and_as_well_isnt_a_well() -> void:
	assert_array(Coverage.words("The Stables, ponies and churches")).is_equal(["the", "stable", "pony", "and", "church"])
	assert_array(Coverage.words("we ate as well")).is_equal(["we", "ate"])


func test_a_named_thing_that_isnt_built_is_missing() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("lantern", "lantern")])
	var found := Coverage.check("The carriage pulled into an inn.", spec, catalogue)
	assert_array(found["missing"]).is_equal(["carriage"])
	assert_str(Coverage.problems(found)[0]).contains("carriage")


func test_a_named_thing_built_as_a_prop_isnt_missing() -> void:
	var spec := _arrival([_feature("inn", "building_inn")], [{"asset": "carriage", "count": 1, "near": "inn"}])
	assert_array(Coverage.check("The carriage pulled into an inn.", spec, catalogue)["missing"]).is_empty()


func test_either_bridge_will_do() -> void:
	var spec := _arrival([_feature("bridge", "bridge_wooden")])
	assert_array(Coverage.check("a bridge over the river", spec, catalogue)["missing"]).is_empty()


func test_a_feature_named_for_a_thing_not_in_the_catalogue_is_a_spotted_substitution() -> void:
	var spec := _arrival([_feature("station", "building_stable"), _feature("inn", "building_inn")])
	var found := Coverage.check("The train pulls into a station.", spec, catalogue)
	assert_array(found["substitutions"]).is_equal([{"asked": "station", "used": "building_stable", "how": "detected"}])
	assert_array(found["mismatched"]).is_empty()


func test_a_feature_named_for_another_asset_is_mismatched() -> void:
	var spec := _arrival([_feature("stables", "building_inn")])
	var found := Coverage.check("an inn", spec, catalogue)
	assert_int(found["mismatched"].size()).is_equal(1)
	assert_str(found["mismatched"][0]).contains("'stables' is built from building_inn")


func test_names_with_place_words_and_numbers_are_fine() -> void:
	var spec := _arrival([_feature("main_inn", "building_inn"), _feature("cottage_2", "building_cottage"), _feature("inn_yard", "ground_yard")])
	var found := Coverage.check("an inn", spec, catalogue)
	assert_array(found["mismatched"]).is_empty()
	assert_array(found["substitutions"]).is_empty()


func test_declared_substitutions_are_kept_and_not_doubled() -> void:
	var spec := _arrival([_feature("tent", "market_stall")], [], [{"asked": "tents", "used": "market_stall"}])
	var found := Coverage.check("a green full of tents", spec, catalogue)
	assert_array(found["substitutions"]).is_equal([{"asked": "tents", "used": "market_stall", "how": "declared"}])


func test_substitutions_of_things_in_the_catalogue_are_dropped() -> void:
	var spec := _arrival([_feature("inn", "building_inn")], [], [{"asked": "inn", "used": "building_inn"}])
	var found := Coverage.check("an inn", spec, catalogue)
	assert_array(found["substitutions"]).is_empty()
	assert_int(found["dropped"].size()).is_equal(1)


func test_a_feature_named_for_a_landmark_isnt_a_substitution() -> void:
	var spec := _arrival([_feature("jetty", "jetty"), _feature("river", "ground_yard")])
	assert_array(Coverage.check("We came ashore at a jetty by the river.", spec, catalogue)["substitutions"]).is_empty()


func test_a_person_built_as_a_feature_is_sent_back() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("innkeeper", "building_inn")])
	var found := Coverage.check("We stopped at an inn.", spec, catalogue)
	assert_array(found["substitutions"]).is_empty()
	assert_str(found["mismatched"][0]).contains("people_hints")


func test_a_part_of_a_building_is_sent_back_not_logged() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("porch", "building_inn"), _feature("kitchen", "building_hut")])
	var found := Coverage.check("We stopped at an inn.", spec, catalogue)
	assert_array(found["substitutions"]).is_empty()
	assert_array(found["mismatched"]).has_size(2)
	assert_str(found["mismatched"][0]).contains("part of a building")


func test_named_things_are_the_words_after_a_or_an() -> void:
	assert_array(Coverage.named("We passed a ruined tower, as dusk fell, and an old mill.")).is_equal([["ruined", "tower"], ["mill"]])
	assert_array(Coverage.named("a woodcutter's hut and a fire still smoking")).is_equal([["woodcutter", "hut"], ["fire"]])


func test_a_vehicle_the_kit_hasnt_got_is_spotted_at_an_arrival() -> void:
	var spec := {"kind": "arrive", "place": {"type": "river_crossing", "features": [_feature("jetty", "jetty")], "props": [], "people_hints": []}, "substitutions": []}
	var found := Coverage.check("We crossed the river on a hovercraft and came ashore at a jetty.", spec, catalogue)
	assert_array(found["substitutions"].map(func(s): return s["asked"])).is_equal(["hovercraft"])


func test_scenery_places_people_and_known_things_are_not_spotted() -> void:
	for narration in [
		"On the gate there's a name 'Raven' etched into the wood.",
		"We follow a stream to a sign bearing an image of a crescent moon.",
		"We climb into a stand of tall oaks, the underbrush rustling.",
		"A woman with a kind face and piercing green eyes beckons us closer.",
		"By noon the road dropped into a little hamlet with a chapel and a well on the green, and an old woman feeding hens.",
		"Deep in the pines we came to a clearing with a woodcutter's hut and a fire still smoking.",
		"We set off along the road through the woods and over a hill, as the fog came down.",
		"A few other travellers were in the inn, and the innkeeper was a jolly old man.",
		"Further on, the road passes a wayside shrine and a broken cart, and we rest a while at a crossroads.",
	]:
		var found := Coverage.check(narration, {"kind": "travel", "travel": {"mode": "road", "segments": []}, "substitutions": []}, catalogue)
		assert_array(found["substitutions"]).override_failure_message("%s: %s" % [narration, found["substitutions"]]).is_empty()


func test_the_travellers_own_ride_and_names_arent_things() -> void:
	var owned := Coverage.own("We ride our horse-drawn carriage over the bridge; the carriage's wheels creak and our horses snort.")
	for word in ["carriage", "horse", "wheel"]:
		assert_array(owned).contains([word])
	assert_array(owned).not_contains(["bridge"])
	assert_array(Coverage.own("A carriage passes us on the road.")).not_contains(["carriage"])
	# "The carriage pulled in" with no carriage built isn't missing: it's the traveller's.
	var visit := {"kind": "visit", "to": {"id": "inn", "asset": "building_inn"}}
	assert_array(Coverage.check("We step down from the carriage at the inn.", visit, catalogue)["missing"]).not_contains(["carriage"])
	# A word only in a name isn't a thing: the Black Swan Inn has no swan, unless one's seen too.
	var named := Coverage.name_only("we pass the Black Swan Inn, where patrons spill out. On the River Elmsley a swan glides.")
	assert_array(named).contains(["black", "inn", "river", "elmsley"])
	assert_array(named).not_contains(["swan", "we", "on"])
	assert_array(Coverage.name_only("We pass the Black Swan Inn.")).contains(["swan"])
	assert_array(Coverage.definite("The bridge creaks as we cross it and a cart comes the other way.")).contains(["bridge"])
	assert_array(Coverage.definite("The bridge creaks as we cross it and a cart comes the other way.")).not_contains(["cart"])


func test_green_eyes_are_not_the_green() -> void:
	var said := func(text: String) -> Array: return Coverage.mentioned(text, catalogue).map(func(m): return m["word"])
	assert_array(said.call("A woman with piercing green eyes beckons us.")).not_contains(["green"])
	assert_array(said.call("A square tower stood over green fields.")).not_contains(["green", "square"])
	assert_array(said.call("A chapel and a well on the green, and an old woman.")).contains(["green"])
	assert_array(said.call("We came into the market square.")).contains(["square"])
	# A market town isn't a market (the third night's long stretches); a market in the town is.
	assert_array(said.call("Days on, we passed a busy market town.")).not_contains(["market"])
	assert_array(said.call("We sold the wool at the market in the town.")).contains(["market"])


## Sounds and feelings aren't things (autoplay: "a faint rustling comes" and "a mixture of
## curiosity and caution" were each designed).
func test_sounds_and_feelings_are_not_things() -> void:
	for words in ["faint rustling come", "mixture", "curiosity", "scent"]:
		assert_str(Workshop.worth(words)).override_failure_message(words).is_empty()


## The second night: a place's own trees, and a thing's own parts, aren't missing. The fourth: nor
## what isn't here now (left, not gone to, wished or asked about, or before now: 12 first tries
## asked to build them), unless it's said here as well.
func test_what_a_place_grows_and_a_things_parts_arent_missing() -> void:
	var spec := _arrival([_feature("inn", "building_inn"), _feature("bridge", "bridge_stone")])
	assert_array(Coverage.check("We ride into the trees beyond an inn.", spec, catalogue)["missing"]).is_empty()
	assert_array(Coverage.check("We cross the stone bridge, its worn planks creaking.", spec, catalogue)["missing"]).is_empty()
	assert_array(Coverage.check("We cross the bridge's weathered planks to an inn.", spec, catalogue)["missing"]).is_empty()
	assert_array(Coverage.check("A stack of planks leans by an inn, and the bridge's planks creak.", spec, catalogue)["missing"]).is_equal(["plank"])
	assert_array(Coverage.check("A great boulder stands by an inn.", spec, catalogue)["missing"]).is_equal(["boulder"])
	# What a place grows is what the layout scatters there.
	for type in Layout.SCATTER:
		var rules: Dictionary = Layout.SCATTER[type]
		var grows: Array = Coverage.PLACE_GROWS.get(type, [])
		assert_bool(grows.has("tree_pine")).override_failure_message(type).is_equal(float(rules["pines"]) > 0.0)
		assert_bool(grows.has("rock")).override_failure_message(type).is_equal(int(rules["rocks"]) > 0)
		assert_bool(grows.has("tree_oak") and grows.has("bush") and grows.has("flowers")).override_failure_message(type).is_true()
	var arrival := {"kind": "arrive", "place": {"type": "hamlet", "features": [{"id": "cottage", "asset": "building_cottage"}], "props": []}}
	for said in ["Three days since we left the mill, we come to a hamlet of cottages.", "We don't go near the tavern; we knock at a cottage door instead.",
			"We reach a cottage, hoping for a warm fire and a dry bed.", "At the cottage we ask about the old watermill on the river.",
			"We reach the cottages, tired after the inn we stayed at the night before."]:
		assert_array(Coverage.check(said, arrival, catalogue)["missing"]).override_failure_message(said).is_empty()
	for said in ["Since dawn we've ridden hard, and now we pull up at a cottage beside a mill.", "We reach a cottage with a fire burning in the yard."]:
		assert_array(Coverage.check(said, arrival, catalogue)["missing"]).override_failure_message(said).is_not_empty()
