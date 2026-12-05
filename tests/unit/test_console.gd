extends GdUnitTestSuite
## The narration console, on the fake AI: it narrates, shows the result and moves the world on.

const Console = preload("res://scripts/console/console.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

var console: Control


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_console_log")
	RunLog.new_file()
	Console.start_fake = true
	console = auto_free(load("res://scenes/console.tscn").instantiate())
	add_child(console)
	while console.service == null or console._narrate_button.disabled:
		await get_tree().process_frame


func after_test() -> void:
	Console.start_fake = false
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_narrating_shows_the_spec_and_moves_the_world_on() -> void:
	assert_str(console.backend.describe()).is_equal("fake")
	var result: Dictionary = await console.narrate_text(Console.START_TEXT)
	assert_bool(result["ok"]).is_true()
	assert_str(console._output.get_parsed_text()).contains("Schema-valid spec")
	assert_str(console._output.get_parsed_text()).contains("Twist:")
	assert_str(console.state["time_of_day"]).is_equal("night")
	assert_str(console.state["weather"]).is_equal("rain")
	assert_str(console._state_label.text).contains("night, rain")
	assert_str(console.atmosphere.time_of_day).is_equal("night")
	assert_str(console.atmosphere.weather).is_equal("rain")
	assert_bool(console.atmosphere.changing()).is_true()


func test_an_arrival_is_built_in_the_view() -> void:
	await console.narrate_text(Console.START_TEXT)
	assert_str(console.plan["type"]).is_equal("inn")
	assert_int(console.plan["seed"]).is_equal(1)
	assert_object(console._place.find_child("inn", false, false)).is_not_null()
	assert_str(console._output.get_parsed_text()).contains("Built:")


func test_a_good_reply_saves_as_a_fixture_the_fake_ai_replays() -> void:
	await console.narrate_text(Console.START_TEXT)
	var folder := "user://test_console_fixtures"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var saved: String = console.save_fixture(folder)
	assert_str(saved.get_file()).is_equal("as_night_approached_the_carriage.json")
	var fixture = JSON.parse_string(FileAccess.get_file_as_string(saved))
	assert_str(fixture["narration"]).is_equal(Console.START_TEXT)
	assert_str(fixture["state"]["time_of_day"]).is_equal("dusk")
	assert_str(fixture["source"]).contains("fake")
	assert_str(fixture["spec"]["kind"]).is_equal("arrive")
	DirAccess.remove_absolute(saved)


func test_empty_narration_does_nothing() -> void:
	var result: Dictionary = await console.narrate_text("   ")
	assert_dict(result).is_empty()


func test_the_json_shows_only_when_asked_for() -> void:
	await console.narrate_text(Console.START_TEXT)
	assert_str(console._output.get_parsed_text()).not_contains("\"kind\"")
	console._json_box.button_pressed = true
	assert_str(console._output.get_parsed_text()).contains("\"kind\"")


func test_a_new_seed_lays_the_place_on_show_out_again() -> void:
	await console.narrate_text(Console.START_TEXT)
	var first: Dictionary = console.plan
	console._seed_box.value = 2
	assert_int(console.plan["seed"]).is_equal(2)
	assert_dict(console.plan).is_not_equal(first)
	assert_str(console._view_title.text).contains("seed 2")
