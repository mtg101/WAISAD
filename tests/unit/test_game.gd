extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The game scene, on the fake AI: it starts on the road, an arrival sends the journey to build
## the place, a journey's segments join the road ahead, and the time and weather follow the words.
## Canon: quit, start again, go back, and it's the same place.

const Game = preload("res://scripts/game/game.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const WORLD := "user://test_game_world.json"

var game: Node3D


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	Game.world_path = ""
	game = await _start()


func _start() -> Node3D:
	var started: Node3D = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(started)
	while started.service == null or not started._entry.editable:
		await get_tree().process_frame
	started.journey.threaded = false
	return started


## Rides until the traveller's arrived (and the arrival's been saved).
func _ride_to_arrival(on: Node3D) -> void:
	for i in 600:
		on.journey.finish_work()
		on.journey.step(0.25)
		if on.journey.place_state == "arrived":
			break
	for i in 3:
		await get_tree().process_frame


func after_test() -> void:
	Game.start_fake = false
	Game.world_path = "user://world.json"
	if FileAccess.file_exists(WORLD):
		DirAccess.remove_absolute(WORLD)
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_it_starts_on_the_road() -> void:
	assert_object(game.journey.camera).is_not_null()
	assert_bool(game.journey.camera.current).is_true()
	assert_float(game.journey.path_length()).is_greater(100.0)
	assert_str(game._status.text).contains("road")


func test_an_arrival_is_built_and_the_world_follows_the_words() -> void:
	var result: Dictionary = await game.narrate("As night approached the carriage pulled into an inn, just as the rain started to fall.")
	assert_str(result["spec"]["kind"]).is_equal("arrive")
	assert_str(game.journey.place_state).is_not_equal("")
	assert_str(game.atmosphere.time_of_day).is_equal("night")
	assert_str(game.atmosphere.weather).is_equal("rain")
	assert_str(game.journey.weather).is_equal("rain")
	assert_str(game._status.text).contains("further")
	# A second place before the first is reached waits, with its time and weather (dusk, not night).
	var again: Dictionary = await game.narrate("At dusk we came to a hamlet round a green, with a chapel and a well.")
	assert_str(again["spec"]["kind"]).is_equal("arrive")
	assert_str(game._status.text).contains("after the inn")
	assert_str(game.atmosphere.time_of_day).is_equal("night")


func test_a_journey_joins_the_road_ahead() -> void:
	var before_count: int = game.journey.history.size()
	await game.narrate("We set off on the road again, winding through the woods and over a hill, passing a little shrine.")
	for i in 200:
		game.journey.finish_work()
		game.journey.step(0.25)
	var passing: Array = game.journey.history.slice(before_count).map(func(p): return p["passing"])
	assert_bool(passing.has(["shrine"])).override_failure_message(str(game.journey.history.slice(before_count))).is_true()


func test_quit_come_back_and_go_back_to_the_same_place() -> void:
	Game.world_path = WORLD
	var first: Node3D = await _start()
	await first.narrate("As night approached the carriage pulled into an inn, just as the rain started to fall.")
	await _ride_to_arrival(first)
	var inn_plan: Dictionary = first.journey.place["plan"]
	await first.narrate("We set off on the road again, winding through the woods and over a hill, passing a little shrine.")
	await first.narrate("At dusk we came to a hamlet round a green, with a chapel and a well.")
	await _ride_to_arrival(first)
	assert_int(first.store.places().size()).is_equal(2)
	var time_then: String = first.state["time_of_day"]
	first.queue_free()
	await get_tree().process_frame
	# Quit, and start again: the world carries on from the hamlet.
	var again: Node3D = await _start()
	assert_int(again.store.places().size()).is_equal(2)
	assert_str(again._status.text).contains("hamlet")
	assert_str(again.state["time_of_day"]).is_equal(time_then)
	var result: Dictionary = await again.narrate("We went back to the inn.")
	assert_str(result.get("back_to", "")).is_equal(again.store.places()[0]["id"])
	assert_str(again._status.text).contains("Back")
	var so_far: int = again.journey.history.size()
	await _ride_to_arrival(again)
	assert_str(again._status.text).contains("back at the inn")
	assert_array(again.journey.place["plan"]["placements"]).is_equal(inn_plan["placements"])
	assert_int(again.store.places().size()).is_equal(2)
	# The way back is the road narrated since the inn: the woods and the hill, with the shrine.
	var passed: Array = again.journey.history.slice(so_far).map(func(p): return p["passing"])
	assert_bool(passed.has(["shrine"])).is_true()


func test_the_story_list_says_what_was_made_of_each_narration_and_where_it_has_got_to() -> void:
	await game.narrate("Further on, the road passes a wayside shrine and a broken cart.")
	var journey_entry: Dictionary = game.story[-1]
	assert_str(journey_entry["kind"]).is_equal("travel")
	assert_str(journey_entry["made"]).contains("by road")
	assert_str(game._where(journey_entry)).is_not_equal("done")
	assert_str(game._story_label.text).contains("wayside shrine")
	await game.narrate("At dusk we came to a hamlet round a green, with a chapel and a well.")
	var arrival: Dictionary = game.story[-1]
	assert_str(arrival["made"]).contains("arriving at a hamlet")
	assert_str(game._where(arrival)).is_not_equal("done")
	await game.narrate("As night approached the carriage pulled into an inn, just as the rain started to fall.")
	var next_place: Dictionary = game.story[-1]
	assert_str(next_place["kind"]).is_equal("arrive")
	assert_str(game._where(next_place)).contains("after the hamlet")
	await _ride_to_arrival(game)
	assert_str(game._where(journey_entry)).is_equal("done")
	assert_array(["arrived", "done"]).contains([game._where(arrival)])
	assert_int(game.story.size()).is_equal(mini(3, Game.STORY_LINES))
	# After a look round, on to the inn: it's built, and the night and rain come with it.
	assert_str(game._status.text).contains("Going on")
	game._clock = game._go_on_at
	game._process(0.0)
	assert_str(game.journey.place_state).is_not_equal("arrived")
	assert_str(game._arriving["spec"]["place"]["type"]).is_equal("inn")
	assert_str(game.atmosphere.weather).is_equal("rain")
	assert_str(game._where(next_place)).is_not_equal("done")
	assert_str(game._where(arrival)).is_equal("done")
	await _ride_to_arrival(game)
	assert_str(game.journey.place["plan"]["type"]).is_equal("inn")


func test_what_is_said_while_the_storyteller_is_busy_waits_its_turn() -> void:
	var first_done := [false]
	var first := func():
		await game.narrate("Further on, the road passes a wayside shrine and a broken cart.")
		first_done[0] = true
	first.call()
	assert_bool(game.busy).is_true()
	assert_str(game._where(game.story[-1])).contains("the storyteller is reading it")
	game._process(0.0)
	assert_str(game._status.text).contains("storyteller")
	var second: Dictionary = await game.narrate("We set off on the road again, winding through the woods and over a hill, passing a little shrine.")
	assert_bool(second.get("queued", false)).is_true()
	assert_str(game.story[-1]["kind"]).is_equal("waiting")
	assert_str(game._where(game.story[-1])).contains("waiting its turn")
	for i in 200:
		if first_done[0] and not game.busy and game.story[-1]["kind"] != "waiting":
			break
		await get_tree().process_frame
	await await_millis(50)
	assert_str(game.story[-2]["kind"]).is_equal("travel")
	assert_str(game.story[-1]["kind"]).is_equal("travel")
	assert_bool(game.busy).is_false()


func test_road_narrated_on_the_way_to_a_place_comes_after_it_and_the_traveller_goes_on() -> void:
	await game.narrate("At dusk we came to a hamlet round a green, with a chapel and a well.")
	# Ride until the hamlet's in the way, then narrate what comes after it.
	for i in 400:
		game.journey.finish_work()
		game.journey.step(0.25)
		if game.journey.place_state == "attached":
			break
	await game.narrate("We set off on the road again, winding through the woods and over a hill, passing a little shrine.")
	assert_str(game.story[-1]["made"]).contains("after the hamlet")
	await _ride_to_arrival(game)
	assert_str(game._status.text).contains("Going on")
	game._clock = game._go_on_at
	game._process(0.0)
	assert_str(game.journey.place_state).is_equal("")
	var so_far: int = game.journey.history.size()
	for i in 200:
		game.journey.finish_work()
		game.journey.step(0.25)
	assert_bool(game.journey.history.slice(so_far).map(func(p): return p["passing"]).has(["shrine"])).is_true()


func test_f1_shows_every_step() -> void:
	await game.narrate("At dusk we came to a hamlet round a green, with a chapel and a well.")
	for i in 40:
		game.journey.finish_work()
		game.journey.step(0.25)
	var trail: String = game._details.text
	for step in ["Sent to the storyteller", "Asking", "Answer in", "Spec", "Made of it", "laid out", "built, hidden", "Road built ahead"]:
		assert_str(trail).override_failure_message("no '%s' in the trail: %s" % [step, trail]).contains(step)
