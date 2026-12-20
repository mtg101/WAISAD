extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Narration to spec, end to end with the fake AI: checked, retried once when the reply doesn't
## fit, logged, and the world's state carried on.

const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const Prompts = preload("res://scripts/narration/prompts.gd")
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


func test_the_world_remembers_where_the_last_narration_left_the_traveller() -> void:
	var spec := {"kind": "travel", "ends": "just over the bridge", "travel": {"mode": "road", "segments": []}}
	var next := NarrationService.state_after({"time_of_day": "day", "weather": "clear", "travel_mode": "road"}, spec)
	assert_str(next["where"]).is_equal("just over the bridge")
	assert_str(Prompts.user_message("After the bridge the road climbed.", next)).contains("The traveller is: just over the bridge.")
	# A thing named where the traveller already is isn't missing from what's built.
	var reply := JSON.stringify({"meant": "After the bridge the road climbed.", "ends": "on the road", "kind": "travel", "time_of_day": {"from": "day", "to": "day"},
		"weather": {"from": "clear", "to": "clear"}, "narration_echo": ["after the bridge", "road climbed"],
		"travel": {"mode": "road", "segments": [{"feature": "hill_crest", "side": "either", "scenery": ["hills"], "passing": []}]}, "substitutions": []})
	assert_array(service.judge("After the bridge the road climbed.", reply)["missing"]).contains(["bridge"])
	assert_array(service.judge("After the bridge the road climbed.", reply, next["where"])["missing"]).is_empty()
	# A place's things count by their pieces too: the clearing's "light" is its lantern (autoplay).
	var there := NarrationService.already_there({"where": "in a clearing", "place": {"things": [{"id": "light", "asset": "lantern"}]}})
	assert_str(there).contains("light lantern").contains("in a clearing")


func test_the_checks_read_what_was_meant_unless_it_is_a_rewrite() -> void:
	assert_str(NarrationService.meant("We pass them in on the left.", {"meant": "We pass an inn on the left."})).is_equal("We pass an inn on the left.")
	assert_str(NarrationService.meant("We pass them in on the left.", {"meant": "A dragon lands on the castle roof."})).is_equal("We pass them in on the left.")
	assert_str(NarrationService.meant("We pass them in on the left.", {})).is_equal("We pass them in on the left.")


func test_a_kit_thing_left_out_twice_is_added_and_not_a_problem_left() -> void:
	# The bench's inn: the carriage that pulled in, left out of both replies, is added by the inn.
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/canned/inn_at_nightfall.json"))["spec"]
	spec["place"]["features"] = spec["place"]["features"].filter(func(f): return f["asset"] != "carriage")
	FakeBackend.scripted = [JSON.stringify(spec), JSON.stringify(spec)]
	var result: Dictionary = await service.narrate(INN, {"time_of_day": "dusk", "weather": "clear"})
	assert_array(result["spec"]["place"]["props"].map(func(p): return p["asset"])).contains(["carriage"])
	assert_array(result["missing"]).is_empty()
	assert_array(result["coverage_problems"].filter(func(line): return str(line).contains("carriage"))).is_empty()
	assert_str(" ".join(PackedStringArray(result["repairs"]))).contains("named but not built")


## Each reading logs what it was asked, as the drafts on paper take it, so a play log can be
## answered again for training (tools/language_data.py): the prompt's defaults, and what's round
## them and the places been only when there are some.
func test_a_reading_logs_what_it_was_asked() -> void:
	var state := {"where": "on the road through farmland.", "time_of_day": "dusk", "weather": "rain", "around": ["the way, a road", "an oak tree on the left"],
		"been": [{"called": "Millbrook", "back": ["a lane"]}], "pointed": []}
	await service.read_language("We pass a church.", state)
	var lines := RunLog.read_all().filter(func(l): return l["event"] == "language")
	assert_int(lines.size()).is_equal(1)
	var asked: Dictionary = lines[0]["asked"]
	assert_str(asked["narration"]).is_equal("We pass a church.")
	assert_str(asked["where"]).is_equal("on the road through farmland")
	assert_str(asked["riding"]).is_equal("in a horse-drawn carriage")
	assert_str(asked["time"]).is_equal("dusk")
	assert_str(asked["weather"]).is_equal("rain")
	assert_array(asked["around"]).has_size(2)
	assert_str(str(asked["been"][0]["called"])).is_equal("Millbrook")
	assert_bool(asked.has("pointed")).is_false()
