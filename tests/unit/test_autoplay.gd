extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The game playing itself (autoplay.gd): the storyteller, as the traveller, says what happens next
## once the last narration has played out, each is narrated as if typed, and after the turns it's
## done; each turn and the end are in the run log. The traveller's chat carries the quest, the
## turn, where the traveller is and what was said before.

const Game = preload("res://scripts/game/game.gd")
const Settings = preload("res://scripts/game/settings.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Autoplay = preload("res://scripts/game/autoplay.gd")
const Traveller = preload("res://scripts/narration/traveller.gd")


func after() -> void:
	Settings.path = "user://settings.cfg"
	Engine.time_scale = 1.0


func test_the_traveller_is_told_where_it_is_and_what_was_said() -> void:
	var chat := Traveller.messages("", {"time_of_day": "dusk", "weather": "rain", "travel_mode": "road", "place": "arrived at the hamlet, looking round",
		"things": ["chapel", "well"], "recent": ["We came to a hamlet."]}, 2, 10)
	var told: String = chat[1]["content"]
	assert_str(told).contains("make one up").contains("Turn 2 of 10").contains("dusk, rain").contains("chapel, well").contains("We came to a hamlet.")
	assert_str(told).not_contains("set off somewhere new")
	var stayed: String = Traveller.messages("q", {"lingering": 4}, 9, 10)[1]["content"]
	assert_str(stayed).contains("for 4 turns: this turn, leave it and set off somewhere new")
	assert_dict(Traveller.parse("{\"quest\": \"Find the bell.\", \"narration\": \"We rode on.\"}")).is_equal({"quest": "Find the bell.", "narration": "We rode on."})
	assert_dict(Traveller.parse("{\"quest\": \"x\", \"narration\": \" \"}")).is_empty()
	# A way of telling it each turn, in turn from those that fit; the places from earlier to look back on.
	var way := Traveller.way_for(1, 0, false)
	var told_way: String = Traveller.messages("q", {"way": way, "earlier": ["We came to a mill."]}, 1, 10)[1]["content"]
	assert_str(told_way).contains("Way: " + str(way["say"])).contains(str(way["like"][0])).contains("Earlier: We came to a mill.")
	var seen := {}
	for turn in range(1, 41):
		seen[Traveller.way_for(turn, 3, false)["id"]] = true
		assert_str(Traveller.way_for(turn, 3, true)["fits"]).is_not_equal("road")
	assert_int(seen.size()).is_equal(Traveller.ways().filter(func(w): return w["fits"] != "place").size())


func test_the_game_plays_itself_for_its_turns() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_autoplay_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = ""
	Settings.path = ""
	var game: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable:
		await get_tree().process_frame
	game.journey.threaded = false
	Engine.time_scale = 8.0
	var auto: Node = Autoplay.new()
	auto.turns = 3
	auto.quit_when_done = false
	game.add_child(auto)
	var started := Time.get_ticks_msec()
	while not auto.finished and Time.get_ticks_msec() - started < 120000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	assert_bool(auto.finished).override_failure_message("not done in 2 minutes: turn %d, story %s" % [auto.turn, game.story.map(func(e): return [e["said"], e["kind"], e["done"]])]).is_true()
	assert_str(auto.quest).is_equal("Carry a letter to the sea.")
	assert_int(game.story.size()).is_equal(3)
	var events := Array(FileAccess.get_file_as_string(RunLog.path()).split("\n", false)).map(func(l): return str(JSON.parse_string(l).get("event", "")))
	assert_int(events.count("autoplay_said")).is_equal(3)
	assert_int(events.count("autoplay_done")).is_equal(1)
	assert_int(events.count("autoplay_stuck")).is_equal(0)


func test_a_traveller_who_runs_on_is_cut_to_a_sentence() -> void:
	var long := "We rode down the lane past the mill. " + "Then the driver talked and talked about the weather and the roads and his horses and his wife and his sister and her goats and the price of hay and of oats all the way there and back again."
	assert_str(Traveller.parse(JSON.stringify({"quest": "q", "narration": long}))["narration"]).is_equal("We rode down the lane past the mill.")
