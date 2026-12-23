extends GdUnitTestSuite
# gdlint: disable=max-line-length
## A reply that ran out kept, not lost (cut_reply.gd): kept up to its last complete thing, what it
## never reached kept as the scene before had it (a list: none), and nothing kept from a reply cut
## near its start; through the narration service, a reply that runs out is kept at once, not asked again.

const CutReply = preload("res://scripts/narration/cut_reply.gd")
const Language = preload("res://scripts/narration/language.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const GameTest = preload("res://tests/unit/test_scene_game.gd")

const BEFORE := {"light": {"sun_height_deg": 12, "sky_colour": "#d09060", "sun_going": "going down", "cloud": 0.4, "haze": 0.2},
	"weather": "a light drizzle", "swells_m": 3, "heard": {"around": "rain on the thatch", "music": ""}}


## A reply that runs out every time, as the busy village did (23 Dec).
class RunsOut extends FakeBackend:
	var asked := 0
	var text := ""

	func ask_json(_messages: Array, _schema: Dictionary) -> Dictionary:
		asked += 1
		return {"ok": false, "text": text, "error": "The reply ran on past 3072 tokens.", "ms": 10}


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_cut_reply_log")
	RunLog.new_file()


func after_test() -> void:
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


## A whole reply as the storyteller writes it, its fields in the schema's order: three things, the
## first one's words holding brackets and quotes; the text cut partway through the third.
static func _reply() -> String:
	var schema := Language.schema()
	var answer: Dictionary = GameTest.ANSWER.duplicate(true)
	var post: Dictionary = answer["things"][0]
	answer["things"] = []
	for id in ["post1", "post2", "post3"]:
		var thing := post.duplicate(true)
		thing["id"] = id
		answer["things"].append(thing)
	answer["things"][0]["what"] = "a sign saying \"[OPEN] {inn}\" by the lane"
	answer["weather"] = "clear and still"
	var shaped: Dictionary = FakeBackend._shaped(answer, schema)
	var ordered := {}
	for key in schema["properties"]:
		ordered[key] = shaped[key]
	return JSON.stringify(ordered, "", false)  # not sorted: in the order written


func test_a_reply_that_ran_out_is_kept_up_to_its_last_complete_thing() -> void:
	var whole := _reply()
	assert_array(SchemaCheck.problems(JSON.parse_string(whole), Language.schema())).is_empty()
	var text := whole.left(whole.find("\"post3\"") + 12)
	var kept := CutReply.kept(text, Language.schema(), BEFORE)
	var answer: Dictionary = kept["answer"]
	assert_array(answer["things"].map(func(t): return t["id"])).is_equal(["post1", "post2"])
	assert_str(answer["things"][0]["what"]).is_equal("a sign saying \"[OPEN] {inn}\" by the lane")  # brackets in words aren't the reply's
	assert_dict(answer["light"]).is_equal(BEFORE["light"])  # never reached: as the scene had it
	assert_str(answer["weather"]).is_equal("a light drizzle")
	assert_int(int(answer["swells_m"])).is_equal(3)  # how rolling the land is, as it was
	assert_dict(answer["heard"]).is_equal(BEFORE["heard"])
	assert_array(answer["far_off"]).is_empty()  # a list never reached: nothing new said
	assert_array(answer["particles"]).is_empty()
	assert_str(kept["dropped"]).contains("post3")
	assert_array(SchemaCheck.problems(answer, Language.schema())).is_empty()


func test_a_reply_cut_near_its_start_is_not_kept() -> void:
	var whole := _reply()
	assert_dict(CutReply.kept(whole.left(whole.find("\"riding\"")), Language.schema(), BEFORE)["answer"]).is_empty()
	assert_dict(CutReply.kept("{\"reading\": \"We come", Language.schema(), BEFORE)["answer"]).is_empty()


func test_with_nothing_before_a_field_never_reached_keeps_nothing() -> void:
	var whole := _reply()
	assert_dict(CutReply.kept(whole.left(whole.find("\"post3\"") + 12), Language.schema(), {})["answer"]).is_empty()


func test_the_storyteller_running_out_is_kept_at_once_not_asked_again() -> void:
	var runs: RunsOut = auto_free(RunsOut.new())
	add_child(runs)
	var whole := _reply()
	runs.text = whole.left(whole.find("\"post3\"") + 12)
	var read: Dictionary = await NarrationService.new(runs).read_language("We arrive at a busy village.", {"where": "on a road", "time_of_day": "day", "weather": "clear"}, BEFORE)
	assert_int(runs.asked).is_equal(1)  # nobody waits for it asked again
	assert_bool(read["cut"]).is_true()
	assert_int(read["answer"]["things"].size()).is_equal(2)
	var logged := FileAccess.get_file_as_string(RunLog.path())
	assert_str(logged).contains('"event":"language_cut"')
	assert_str(logged).contains('"cut":true')
