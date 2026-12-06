extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Suggestions for what happens next: the prompt carries where the traveller is and what was said
## last; a reply's read in order (journey, arrive, change, odd); the checks catch a missing one, too
## long or short, a repeat of the last narration or of each other, an arrival with no place and a
## change with no time or weather. In the game, on the fake AI: four always on screen, made again
## after each narration, 1 to 4 (with the box empty), the d-pad or a click picking one, which is sent after
## a moment unless it's changed.

const Suggestions = preload("res://scripts/narration/suggestions.gd")
const Game = preload("res://scripts/game/game.gd")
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


func test_at_a_place_there_are_four_more() -> void:
	var here := CONTEXT.merged({"things": ["chapel", "well", "market_stall"], "been_to": ["well"]})
	assert_array(Suggestions.schema(true)["required"]).is_equal(["journey", "arrive", "change", "odd", "visit_1", "visit_2", "visit_3", "visit_new"])
	var chat := Suggestions.messages(here)
	assert_str(chat[0]["content"]).contains("visit_new")
	assert_str(chat[1]["content"]).contains("The place's things: chapel, well, market_stall.").contains("They have been to: well.")
	assert_str(Suggestions.messages(CONTEXT)[0]["content"]).not_contains("visit_new")
	var options := [
		{"kind": "journey", "text": "We rowed on under a stone bridge and round a slow bend."},
		{"kind": "arrive", "text": "At last we came to a ferry crossing with a hut and a rope."},
		{"kind": "change", "text": "The rain stopped and the moon came out over the reeds."},
		{"kind": "odd", "text": "A camel stood on the bank, chewing and watching us pass."},
		{"kind": "visit_1", "text": "Let's wander over to the chapel door."},
		{"kind": "visit_2", "text": "We stroll across to the market stalls."},
		{"kind": "visit_3", "text": "We sit down on the grass for a while."},
		{"kind": "visit_new", "text": "We look for the well behind the houses."},
	]
	assert_array(Suggestions.problems(options, here)).contains_exactly(["visit_3: names none of the place's things", "visit_new: the place already has the well"])


func _start() -> Node3D:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = ""
	Game.heard_seconds = 0.2
	Settings.path = ""
	var game: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable or game.suggest_bar.doing != "ready":
		await get_tree().process_frame
	game.journey.threaded = false
	return game


func after() -> void:
	Settings.path = "user://settings.cfg"
	Game.heard_seconds = 1.5


static func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func test_four_are_always_there_and_one_is_picked() -> void:
	var game := await _start()
	var bar: Node = game.suggest_bar
	assert_bool(bar.visible).is_true()
	assert_int(bar.options.size()).is_equal(4)
	assert_str(bar._lines[3].text).contains("4").contains("elephant")
	var first: Array = bar.options.map(func(o): return o["text"])
	# 2 with the box empty: in the box, then sent.
	bar._input(_key(KEY_2))
	assert_str(game._entry.text).is_equal(first[1])
	# Shown as picked, the rest gone, and nothing more to pick from this set.
	assert_str(bar._lines[0].text).contains("✔").contains(first[1])
	assert_bool(bar._lines[1].visible).is_false()
	assert_dict(bar.option(0)).is_empty()
	assert_str(game._status.text).contains("Picked")
	for i in 120:
		await get_tree().process_frame
		if not game.last_result.is_empty():
			break
	assert_bool(game.last_result.is_empty()).override_failure_message("never narrated").is_false()
	# After the narration, a new set.
	for i in 120:
		await get_tree().process_frame
		if bar.doing == "ready" and bar.options.map(func(o): return o["text"]) != first:
			break
	assert_array(bar.options.map(func(o): return o["text"])).is_not_equal(first)
	# With something typed, 1 is typing, not a pick; the d-pad picks anyway.
	game._entry.text = "We"
	bar._input(_key(KEY_1))
	assert_str(game._entry.text).is_equal("We")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	bar._input(pad)
	assert_str(game._entry.text).is_equal(bar.options[2]["text"])
	# Then, with the next set, a click on a line picks it.
	var third: Array = bar.options.map(func(o): return o["text"])
	for i in 240:
		await get_tree().process_frame
		if bar.doing == "ready" and bar.taken.is_empty() and bar.options.map(func(o): return o["text"]) != third:
			break
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	bar._on_line_input(click, 3)
	assert_str(game._entry.text).is_equal(bar.taken["text"])
	assert_str(bar.taken["kind"]).is_equal("odd")
	assert_int(bar._lines[3].mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
