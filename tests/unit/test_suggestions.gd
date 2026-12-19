extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Suggestions for what happens next: the prompt carries where the traveller is and what was said
## last; a reply's read in order (journey, arrive, change, odd); the checks catch a missing one, too
## long or short, a repeat of the last narration or of each other, an arrival with no place and a
## change with no time or weather. In the game, on the fake AI: four always on screen, made again
## after each narration, 1 to 4 (with the box empty), the d-pad or a click picking one, which is sent after
## a moment unless it's changed.

const Suggestions = preload("res://scripts/narration/suggestions.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Settings = preload("res://scripts/game/settings.gd")

const CONTEXT := {"time_of_day": "dusk", "weather": "rain", "travel_mode": "river", "where": "on the river past a mill", "recent": ["We drifted down the river past a mill."]}


func test_the_prompt_says_where_the_traveller_is() -> void:
	var text := Suggestions.user_message(CONTEXT)
	assert_str(text).contains("dusk").contains("rain").contains("river").contains("past a mill").contains("- We drifted down the river past a mill.")
	assert_str(Suggestions.user_message({})).contains("just starting")
	assert_str(Suggestions.user_message({"place": "arrived at a inn, looking round", "where": "x"})).contains("arrived at a inn").not_contains("x.")
	var schema := Suggestions.schema()
	assert_array(schema["required"]).is_equal(["journey", "arrive", "change", "odd"])
	assert_str(Suggestions.messages(CONTEXT)[0]["content"]).contains("journey:").contains("odd:")


func test_a_reply_is_read_in_order() -> void:
	var got := Suggestions.parse('{"odd": "We saw a giraffe.", "journey": "We rowed on.", "arrive": "", "change": "Night fell."}')
	assert_array(got.map(func(o): return o["kind"])).is_equal(["journey", "change", "odd"])
	assert_array(Suggestions.parse("not json")).is_empty()


func test_the_checks_catch_bad_suggestions() -> void:
	var good := [
		{"kind": "journey", "text": "We rowed on under a stone bridge and round a slow bend."},
		{"kind": "arrive", "text": "At last we came to a ferry crossing with a hut and a rope."},
		{"kind": "change", "text": "The rain stopped and the moon came out over the reeds."},
		{"kind": "odd", "text": "A camel stood on the bank, chewing and watching us pass."},
	]
	assert_array(Suggestions.problems(good, CONTEXT)).is_empty()
	var bad := [
		{"kind": "journey", "text": "We drifted down the river past the mill."},
		{"kind": "arrive", "text": "We went on along the water for a long while together."},
		{"kind": "change", "text": "We went on along the water for a long while together."},
	]
	var wrong := Suggestions.problems(bad, CONTEXT)
	assert_array(wrong).contains(["only 3 of 4", "journey: repeats what was just said", "arrive: names no place to arrive at", "change: the same as arrive", "change: no change of time or weather"])
	assert_array(Suggestions.problems([{"kind": "odd", "text": "A camel."}], {})).contains(["odd: too short (2 words)"])


func test_stopped_at_a_place_they_are_for_being_there() -> void:
	var here := CONTEXT.merged({"here": true, "place": "at the mill, looking round", "things": ["chapel", "well", "market_stall"], "been_to": ["well"]})
	assert_array(Suggestions.schema(true)["required"]).is_equal(["visit_1", "visit_2", "visit_3", "leave", "visit_new", "change", "odd", "move_on"])
	var chat := Suggestions.messages(here)
	assert_str(chat[0]["content"]).contains(Suggestions.STOPPED).contains("leave:").contains("move_on:").not_contains("journey:")
	assert_str(chat[1]["content"]).contains("at the mill, looking round").contains("The place's things: chapel, well, market_stall.").contains("They have been to: well.")
	assert_str(Suggestions.messages(CONTEXT)[0]["content"]).not_contains("visit_new").not_contains(Suggestions.STOPPED)
	# Stopped somewhere whose things aren't known: still the place's set, the visits to what such a place has.
	assert_bool(Suggestions.at_place({"here": true})).is_true()
	assert_str(Suggestions.messages({"here": true, "place": "at the inn, looking round"})[1]["content"]).not_contains(Suggestions.THINGS)
	assert_array(Suggestions.problems([{"kind": "visit_1", "text": "Let's go round to the stable yard."}], {"here": true})).is_equal(["only 1 of 8"])
	# The new game's things are its words: a visit names one by any word of them.
	var railing := {"here": true, "things": ["stone balcony railing"]}
	assert_array(Suggestions.problems([{"kind": "visit_1", "text": "We lean on the stone railing and look down."}], railing)).is_equal(["only 1 of 8"])
	var reply := '{"visit_1": "Let us wander over to the chapel door.", "journey": "We rowed on.", "leave": "We leave the mill and take the lane north."}'
	assert_array(Suggestions.parse(reply, true).map(func(o): return o["kind"])).is_equal(["visit_1", "leave"])
	var options := [
		{"kind": "visit_1", "text": "Let's wander over to the chapel door."},
		{"kind": "visit_2", "text": "We stroll across to the market stalls."},
		{"kind": "visit_3", "text": "We sit down on the grass for a while."},
		{"kind": "leave", "text": "We leave the mill and take the lane north into the hills."},
		{"kind": "visit_new", "text": "We look for the well behind the houses."},
		{"kind": "change", "text": "The rain stops while we're here and the moon comes out."},
		{"kind": "odd", "text": "A camel wanders in and drinks from the millpond."},
		{"kind": "move_on", "text": "We walk on down to a ferry crossing with a hut and a rope."},
	]
	assert_array(Suggestions.problems(options, here)).contains_exactly(["visit_3: names none of the place's things", "visit_new: the place already has the well"])


static func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event
