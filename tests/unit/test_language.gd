extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The language in the game: the same prompt and schema as draft 19 on paper (so what was measured
## is what's asked), and on the road its answer decides whether the spec is an arrival or a journey.

const Language = preload("res://scripts/narration/language.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const NarrationService = preload("res://scripts/narration/narration_service.gd")
const SchemaCheck = preload("res://scripts/spec/schema_check.gd")
const RunLog = preload("res://scripts/util/run_log.gd")

## Draft 19's prompt for this narration, from tools/language_drafts/d19.py.
const PAPER := "res://tests/data/language_prompt_d49.txt"
const ROAD := "The road winds down through the woods towards a river."

var backend: Node
var service: NarrationService


## A backend whose first reply runs away (past its tokens), then answers as the fake does.
class RunawayOnce extends FakeBackend:
	var asked := 0

	func ask_json(messages: Array, schema: Dictionary) -> Dictionary:
		asked += 1
		if asked == 1:
			return {"ok": false, "text": "{\"reading\": \"…", "error": "The reply ran on past 2048 tokens.", "ms": 10}
		return await super.ask_json(messages, schema)


func before_test() -> void:
	FakeBackend.scripted = []
	FakeBackend.language_ends = ""
	RunLog.folder = ProjectSettings.globalize_path("user://test_language_log")
	RunLog.new_file()
	backend = auto_free(FakeBackend.new())
	add_child(backend)
	service = NarrationService.new(backend)


func after_test() -> void:
	FakeBackend.scripted = []
	FakeBackend.language_ends = ""
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_the_prompt_is_the_one_measured_on_paper() -> void:
	var paper := FileAccess.get_file_as_string(PAPER)
	var ours := Language.prompt("A kite hangs over the hedge as we roll on.", {"where": "on a road through fields", "time_of_day": "dusk", "weather": "rain"})
	assert_str(ours).is_equal(paper)


func test_told_whats_round_them_it_is_the_draft_on_paper() -> void:
	var paper := FileAccess.get_file_as_string("res://tests/data/language_prompt_d49_around.txt")
	var ours := Language.prompt("A light comes on in a window of the inn.", {"where": "on the road through farmland", "time_of_day": "dusk", "weather": "clear",
		"around": ["the way, a road", "a stone inn on the right", "an oak tree on the left"]})
	assert_str(ours).is_equal(paper)


func test_told_how_rolling_the_land_is_it_is_the_draft_on_paper() -> void:
	var paper := FileAccess.get_file_as_string("res://tests/data/language_prompt_d49_land.txt")
	var ours := Language.prompt("We roll on between the hedges.", {"where": "on a lane through the downs", "time_of_day": "day", "weather": "clear and still", "swells": 4.0})
	assert_str(ours).is_equal(paper)
	assert_str(Language.land(0)).is_equal(" The land round here is level.")
	assert_str(Language.land(null)).is_equal("")


func test_told_the_places_been_to_it_is_the_draft_on_paper() -> void:
	var paper := FileAccess.get_file_as_string("res://tests/data/language_prompt_d49_been.txt")
	var ours := Language.prompt("We pass a church built like the one at the mill.", {"where": "on the road through farmland", "time_of_day": "day", "weather": "clear",
		"around": ["the way, a road", "an oak tree on the left"], "been": [{"called": "the mill", "back": ["a river towpath", "a lane"]}, {"called": "a ford", "back": []}],
		"pointed": [{"called": "the mill", "things": ["a stone watermill", "a millpond"]}], "heading": "north-east"})
	assert_str(ours).is_equal(paper)


func test_whats_round_them_is_read_from_the_scene() -> void:
	var answer := {"stretches": [{"way": {"what": "a lane"}}, {"way": {"what": "a towpath"}}],
		"ground": [{"where": "left", "surface": {"what": "a river"}}, {"where": "everywhere", "surface": {"what": "meadow"}}],
		"things": [{"what": "a stone church", "at": {"bearing_deg": 60, "distance_m": 30}}, {"what": "a well", "at": {"bearing_deg": -90, "distance_m": 8}},
			{"what": "its bell", "hangs_on": "church", "at": {"bearing_deg": 60, "distance_m": 30}}, {"what": "a hill", "at": {"bearing_deg": 0, "distance_m": 300}}]}
	assert_array(Language.around_of(answer)).is_equal(["the way, a towpath", "a river on the left", "meadow on both sides", "a well on the left", "a stone church on the right", "a hill ahead"])  # nearest first, parts left out
	assert_array(Language.around_of({})).is_empty()
	assert_array(Language.around_of({"stretches": [{"length_m": 20}], "things": [{"what": "a well", "at": {"bearing_deg": -90, "distance_m": 8}}]})).is_equal(["a well on the left"])  # a stretch with no way (22 Dec: carried on at a place, the next narration crashed)


func test_every_field_is_required_and_in_the_guide() -> void:
	var schema := Language.schema()
	assert_array(schema["required"]).contains_exactly(schema["properties"].keys())
	var guide := "\n".join(PackedStringArray(Language.guide(schema)))
	for key in schema["properties"]:
		assert_str(guide).contains("- %s" % key)
	# The guide carries what the schema alone can't show the model: the descriptions and choices.
	assert_str(guide).contains("one of: still travelling, stopped or staying")
	assert_str(guide).contains("along_m: how many metres")


func test_told_whats_round_them_each_thing_says_which_it_is() -> void:
	var plain: Dictionary = Language.schema()["properties"]["things"]["items"]
	assert_bool(plain["properties"].has("already_there")).is_false()  # nothing round them: draft 24's schema
	var told: Dictionary = Language.schema(["the way, a lane", "a windmill on the right"])["properties"]["things"]["items"]
	assert_array(told["properties"]["already_there"]["enum"]).is_equal(["", "the way, a lane", "a windmill on the right"])
	assert_array(told["required"]).contains(["already_there"])
	assert_str(Language.told_as({"what": "a windmill", "at": {"bearing_deg": 90}})).is_equal("a windmill on the right")


func test_the_narration_is_found_in_the_prompt() -> void:
	assert_str(Language.narration_in(Language.messages(ROAD, {}))).is_equal(ROAD)


func test_the_fake_answer_fits_the_schema() -> void:
	var reply: Dictionary = await backend.ask_json(Language.messages(ROAD, {}), Language.schema())
	var answer = JSON.parse_string(reply["text"])
	assert_array(SchemaCheck.problems(answer, Language.schema())).is_empty()
	assert_str(answer["ends"]).is_equal(Language.STILL_TRAVELLING)


func test_on_the_road_the_language_is_read_first_and_logged() -> void:
	var result: Dictionary = await service.narrate(ROAD, {"time_of_day": "day", "weather": "clear"})
	assert_bool(result["ok"]).is_true()
	assert_str(result["language"]["ends"]).is_equal(Language.STILL_TRAVELLING)
	assert_str(result["spec"]["kind"]).is_equal("travel")
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"language"')


func test_the_language_decides_whether_the_traveller_stops() -> void:
	var arrival := FileAccess.get_file_as_string("res://data/canned/inn_at_nightfall.json")
	var spec: Dictionary = JSON.parse_string(arrival)["spec"]
	# Told the traveller stops, an arrival is what's asked for, and it fits.
	FakeBackend.language_ends = Language.STOPPED
	FakeBackend.scripted = [JSON.stringify(spec, "", false)]
	var stopped: Dictionary = await service.narrate(ROAD, {})
	assert_bool(stopped["ok"]).is_true()
	assert_int(stopped["attempts"]).is_equal(1)
	assert_str(stopped["spec"]["kind"]).is_equal("arrive")
	# Told they go on, the same arrival doesn't fit what's asked: code doesn't overrule the reading.
	FakeBackend.language_ends = Language.STILL_TRAVELLING
	FakeBackend.scripted = [JSON.stringify(spec, "", false), JSON.stringify(spec, "", false)]
	var going: Dictionary = await service.narrate(ROAD, {})
	assert_str(going["source"]).is_equal("fallback")


func test_at_a_place_the_language_isnt_asked_yet() -> void:
	var place := {"type": "hamlet", "things": [{"id": "well", "asset": "well"}]}
	var result: Dictionary = await service.narrate("We walk over to the well.", {"place": place})
	assert_dict(result["language"]).is_empty()


func test_the_ride_is_carried_to_the_next_prompt() -> void:
	assert_str(Language.prompt(ROAD, {})).contains("travelling %s." % Language.FIRST_RIDE)
	var moved := NarrationService.state_after({}, {"kind": "travel"}, {"riding": "aboard a barge"})
	assert_str(moved["riding"]).is_equal("aboard a barge")
	assert_str(Language.prompt(ROAD, moved)).contains("travelling aboard a barge.")
	# An answer with no ride leaves it as it was.
	assert_str(NarrationService.state_after(moved, {"kind": "travel"}, {"riding": ""})["riding"]).is_equal("aboard a barge")


## A reading that runs away is asked once more before it's said not caught (22 Dec: the inn, left waiting).
func test_a_runaway_reading_is_asked_again() -> void:
	var once: RunawayOnce = auto_free(RunawayOnce.new())
	add_child(once)
	var read: Dictionary = await NarrationService.new(once).read_language(ROAD, {"where": "on a road", "time_of_day": "day", "weather": "clear"})
	assert_int(once.asked).is_equal(2)
	assert_bool(read["answer"].is_empty()).is_false()
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"language_again"')
