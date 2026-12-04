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


func test_empty_narration_does_nothing() -> void:
	var result: Dictionary = await console.narrate_text("   ")
	assert_dict(result).is_empty()
