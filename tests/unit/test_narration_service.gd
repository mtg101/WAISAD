extends GdUnitTestSuite
## Narration to spec, end to end with the fake AI: checked, retried once when the reply doesn't
## fit, logged, and the world's state carried on.

const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

const INN := "As night approached the carriage pulled into an inn, just as the rain started to fall."

var backend: Node
var service: NarrationService


func before_test() -> void:
	FakeBackend.scripted = []
	RunLog.folder = ProjectSettings.globalize_path("user://test_narration_log")
	RunLog.new_file()
	backend = auto_free(FakeBackend.new())
	add_child(backend)
	service = NarrationService.new(backend)


func after_test() -> void:
	FakeBackend.scripted = []
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_the_inn_narration_gives_a_valid_spec() -> void:
	var result: Dictionary = await service.narrate(INN, {"time_of_day": "dusk", "weather": "clear"})
	assert_bool(result["ok"]).is_true()
	assert_int(result["attempts"]).is_equal(1)
	assert_array(result["schema_problems"]).is_empty()
	assert_array(result["rule_problems"]).is_empty()
	assert_str(result["spec"]["place"]["type"]).is_equal("inn")


func test_a_reply_that_isnt_json_is_asked_for_again() -> void:
	FakeBackend.scripted = ["Sure! Here is your spec:"]
	var result: Dictionary = await service.narrate(INN, {})
	assert_bool(result["ok"]).is_true()
	assert_int(result["attempts"]).is_equal(2)


func test_a_reply_that_doesnt_fit_the_schema_twice_falls_back_to_keywords() -> void:
	FakeBackend.scripted = ['{"kind": "fly"}', '{"kind": "fly"}']
	var result: Dictionary = await service.narrate(INN, {"time_of_day": "dusk", "weather": "clear"})
	assert_bool(result["ok"]).is_true()
	assert_str(result["source"]).is_equal("fallback")
	assert_int(result["attempts"]).is_equal(2)
	assert_str(result["error"]).contains("schema")
	assert_str(result["spec"]["place"]["type"]).is_equal("inn")
	assert_array(result["schema_problems"]).is_empty()


func test_each_narration_is_logged_with_its_raw_reply() -> void:
	await service.narrate(INN, {"time_of_day": "dusk", "weather": "clear"})
	var lines := RunLog.read_all().filter(func(l): return l["event"] == "narration")
	assert_int(lines.size()).is_equal(1)
	assert_str(lines[0]["narration"]).is_equal(INN)
	assert_str(lines[0]["backend"]).is_equal("fake")
	assert_str(lines[0]["raw"]).contains("building_inn")
	assert_bool(lines[0]["ok"]).is_true()


func test_the_world_moves_on_to_the_specs_time_and_weather() -> void:
	var spec := {
		"kind": "travel", "time_of_day": {"from": "day", "to": "dusk"},
		"weather": {"from": "clear", "to": "fog"}, "travel": {"mode": "river", "segments": []},
	}
	var next := NarrationService.state_after({"time_of_day": "day", "weather": "clear", "travel_mode": ""}, spec)
	assert_dict(next).is_equal({"time_of_day": "dusk", "weather": "fog", "travel_mode": "river"})
	spec["kind"] = "arrive"
	assert_str(NarrationService.state_after(next, spec)["travel_mode"]).is_equal("")
