extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The game scene, on the fake AI: it starts on the road, an arrival sends the journey to build
## the place, a journey's segments join the road ahead, and the time and weather follow the words.

const Game = preload("res://scripts/game/game.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

var game: Node3D


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_game_log")
	RunLog.new_file()
	Game.start_fake = true
	game = auto_free(load("res://scenes/game.tscn").instantiate())
	add_child(game)
	while game.service == null or not game._entry.editable:
		await get_tree().process_frame
	game.journey.threaded = false


func after_test() -> void:
	Game.start_fake = false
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
	var again: Dictionary = await game.narrate("At dusk we came to a hamlet round a green, with a chapel and a well.")
	assert_str(again["spec"]["kind"]).is_equal("arrive")
	assert_str(game._status.text).contains("haven't reached")


func test_a_journey_joins_the_road_ahead() -> void:
	var before_count: int = game.journey.history.size()
	await game.narrate("We set off on the road again, winding through the woods and over a hill, passing a little shrine.")
	for i in 200:
		game.journey.finish_work()
		game.journey.step(0.25)
	var passing: Array = game.journey.history.slice(before_count).map(func(p): return p["passing"])
	assert_bool(passing.has(["shrine"])).override_failure_message(str(game.journey.history.slice(before_count))).is_true()
