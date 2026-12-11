extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The rules a spec keeps beyond the schema: arrivals have a place, an implied feature and a
## twist; journeys have segments; relations point at real things.

const SpecRules = preload("res://scripts/spec/spec_rules.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")


func test_the_prompts_example_keeps_the_rules() -> void:
	assert_array(SpecRules.problems(Prompts.EXAMPLE_SPEC)).is_empty()


func test_an_arrival_without_a_twist_or_implied_feature_is_reported() -> void:
	var spec: Dictionary = Prompts.EXAMPLE_SPEC.duplicate(true)
	spec["twist"] = " "
	for feature in spec["place"]["features"]:
		feature["implied"] = false
	var problems := SpecRules.problems(spec)
	assert_int(problems.size()).is_equal(2)
	assert_str(problems[0]).contains("twist")
	assert_str(problems[1]).contains("implied")


func test_relations_must_point_at_features_or_landmarks() -> void:
	var spec: Dictionary = Prompts.EXAMPLE_SPEC.duplicate(true)
	spec["place"]["features"][0]["relations"] = [{"rel": "near", "target": "castle"}]
	spec["place"]["features"][1]["relations"] = [{"rel": "near", "target": "well"}]
	spec["place"]["props"][0]["near"] = "nowhere"
	var problems := SpecRules.problems(spec)
	assert_int(problems.size()).is_equal(3)
	assert_str(problems[0]).contains("'castle'")
	assert_str(problems[1]).contains("itself")
	assert_str(problems[2]).contains("'nowhere'")


func test_an_arrival_needs_a_place_and_a_journey_needs_segments() -> void:
	assert_array(SpecRules.problems({"kind": "arrive"})).contains_exactly(["an arrival needs a 'place'"])
	assert_array(SpecRules.problems({"kind": "travel"})).has_size(1)
	assert_array(SpecRules.problems({"kind": "travel", "travel": {"mode": "road", "segments": []}})).contains_exactly(["a journey needs at least one segment"])


func test_a_journey_that_stops_somewhere_is_reported() -> void:
	var journey := {"kind": "travel", "travel": {"mode": "road", "segments": [{"feature": "straight", "scenery": [], "passing": []}]}}
	for said in ["We stopped at a mill to water the horses.", "The coach pulled up at a toll house.", "At last we came to a manor.", "We reached a little chapel."]:
		var problems := SpecRules.narration_problems(said, journey)
		assert_int(problems.size()).override_failure_message(said).is_equal(1)
		assert_str(problems[0]).contains("arrive")
	for said in ["We rode on through the woods, past a shrine.", "The road came out of the trees and went on."]:
		assert_array(SpecRules.narration_problems(said, journey)).override_failure_message(said).is_empty()
	assert_array(SpecRules.narration_problems("We stopped at a mill.", Prompts.EXAMPLE_SPEC)).is_empty()
	# Stopping on the way isn't arriving (autoplay: "at the far end of the bridge" arrived at a river crossing).
	for said in ["The carriage comes to a stop, its wheels screeching on the rough planks, at the far end of the bridge.",
			"The bridge creaks once more as we reach its far end, the carriage wheels rumbling.", "We stopped at the top of the hill to look back.",
		"We pause at the fork, the horse's ears pricked at the figure.",
		"She's halted beside a massive ancient yew, its branches twisted and gnarled with age.",
		"After we pass the old mill we come to a stop by a herd of cows.", "The cart drew up beside a field of barley.", "We came to a halt."]:
		assert_array(SpecRules.narration_problems(said, journey)).override_failure_message(said).is_empty()
		var arrival: Array = SpecRules.narration_problems(said, {"kind": "arrive"})
		assert_int(arrival.size()).override_failure_message(said).is_equal(1)
		assert_str(arrival[0]).contains("only stops on the way").contains("\"travel\"")
	assert_str(SpecRules.stop_in("We came to a halt by the far end of the bridge.")["at"]).is_equal("the far end of the bridge")
	assert_bool(SpecRules.stop_in("We pulled up at the bridge inn.")["on_the_way"]).is_false()
	# Coming by somewhere is passing it, not stopping; pulling up by an inn is arriving.
	assert_dict(SpecRules.stop_in("We came by the old mill and rode on.")).is_empty()
	assert_bool(SpecRules.stop_in("We pulled up by the inn under the oak.")["on_the_way"]).is_false()


## A stop not done, only meant, seen, or done before isn't a stop (the third night's ways of
## telling it: not doing, passing by, going back), but a real one after it still is.
## The fourth night's long stretches: the land reached is on the way ("a high mountain pass"), a
## describing word isn't a place ("green pastures"), and a stop told in an "After ..." before the
## sentence's own doer is already over.
func test_a_long_stretch_reaches_the_land_not_a_place() -> void:
	for said in ["We rode for days until we reached a high mountain pass, the river tumbling below.",
			"Three days on, we reached the rolling hills and green pastures of the uplands.",
			"After a week on the road we finally reach a steep incline on a narrower lane."]:
		var stop := SpecRules.stop_in(said)
		assert_bool(stop.get("on_the_way", false)).override_failure_message(said).is_true()
	for said in ["We reached the village green at dusk.", "We stop at the market square.", "After two days we reach the hamlet, tired and cold."]:
		var stop := SpecRules.stop_in(said)
		assert_bool(stop.is_empty() or stop["on_the_way"]).override_failure_message(said).is_false()
	for said in ["After a fortnight of hard riding, a short halt at a wayside inn and a look round an old chapel, we climb onto the moor.",
			"After we stopped at the smithy, we rode on into the hills."]:
		assert_dict(SpecRules.stop_in(said)).override_failure_message(said).is_empty()
	assert_dict(SpecRules.stop_in("After a long ride, the carriage stops at the inn.")).is_not_empty()


func test_a_stop_not_made_now_is_no_stop() -> void:
	for said in ["We don't stop at the tavern; we keep the horses at a trot.", "Not stopping to rest, we press on over the heath.",
			"We rode through the hamlet without stopping at the forge.", "We never even paused at the well.",
			"A windmill comes into view on the ridge, but we keep going.", "There's an abbey off to the right, but we're eager to reach the coast tonight.",
			"We head back towards the ford we came to yesterday.", "Back to the barn where we stopped for shelter.",
			"We rode on, hoping to reach a town before the rain."]:
		assert_dict(SpecRules.stop_in(said)).override_failure_message(said).is_empty()
	for said in ["We don't stop at the tavern, but we do pull up at the smithy.", "We rode on to reach the village at dusk.",
			"We pulled into the village before dark.", "Without a word we stopped at the mill."]:
		assert_dict(SpecRules.stop_in(said)).override_failure_message(said).is_not_empty()
	assert_str(SpecRules.stop_in("We don't stop at the tavern, but we do pull up at the smithy.")["at"]).is_equal("the smithy")
