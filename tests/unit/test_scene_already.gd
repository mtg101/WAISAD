extends GdUnitTestSuite
# gdlint: disable=max-line-length
## One already there (scene_already.gd, language draft 27): a thing the storyteller says is one of
## those round the traveller is changed where it's drawn, with its parts, not drawn again ahead; a
## new thing, or one naming what isn't a thing (a ground), is drawn ahead as said.

const SceneAlready = preload("res://scripts/scene/scene_already.gd")
const Language = preload("res://scripts/narration/language.gd")
const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")

const STILL := {"kind": "still", "speed_m_s": 0}
const TURNING := {"kind": "spinning in place", "speed_m_s": 1, "what_spins": "its sails"}


static func _thing(id: String, what: String, bearing: float, path: Dictionary, extra := {}) -> Dictionary:
	return {"id": id, "what": what, "count": 1, "size_m": [6, 6, 12], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "hangs_on": "",
		"at": {"stretch": 0, "along_m": 40, "bearing_deg": bearing, "distance_m": 20, "height_m": 0}, "path": path, "colour": "#c0a080"}.merged(extra, true)


func before_test() -> void:
	SceneMaker.fake_folder = "user://test_scene_already_made"
	SceneMaker.fake_seconds = 30.0
	DirAccess.make_dir_recursive_absolute(SceneMaker.fake_folder)
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_already_log")
	RunLog.new_file()


func after_test() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	SceneMaker.fake_seconds = 0.2
	FakeBackend.language_answer = {}


func test_one_already_there_goes_to_the_one_drawn_with_its_parts() -> void:
	var drawn := {"things": [_thing("mill", "a windmill", 90, STILL), _thing("barn", "a red barn", -90, STILL)]}
	var new_at := {"stretch": 0, "along_m": 100, "bearing_deg": 90, "distance_m": 10, "height_m": 0}
	var answer := {"things": [
		_thing("windmill", "windmill with turning sails", 90, TURNING, {"already_there": "a windmill on the right", "at": new_at}),
		_thing("sails", "its sails", 90, TURNING, {"hangs_on": "windmill", "at": new_at.merged({"height_m": 9}, true)}),
		_thing("crow", "a crow", 0, STILL, {"already_there": ""}),
		_thing("boats", "boats", -90, STILL, {"already_there": "a river on the left"})]}
	var split := SceneAlready.split_off(answer, drawn)
	assert_array(split["moved"]).is_equal(["a windmill on the right"])
	assert_array(split["answer"]["things"].map(func(t): return t["what"])).is_equal(["a crow", "boats"])  # new, and a ground's not a thing drawn
	var olds: Array = split["before"]["things"]
	assert_int(olds.size()).is_equal(3)
	assert_str(olds[0]["what"]).is_equal("windmill with turning sails")  # in its words now, its change with it
	assert_str(olds[0]["path"]["kind"]).is_equal("spinning in place")
	assert_str(olds[0]["id"]).is_equal("mill")
	assert_float(float(olds[0]["at"]["along_m"])).is_equal(40.0)  # where it was drawn
	assert_bool(olds[0].has("already_there")).is_false()
	assert_str(olds[1]["what"]).is_equal("a red barn")  # the rest untouched
	assert_str(olds[2]["hangs_on"]).is_equal("mill")  # its part goes with it, at its own height
	assert_float(float(olds[2]["at"]["along_m"])).is_equal(40.0)
	assert_float(float(olds[2]["at"]["height_m"])).is_equal(9.0)
	assert_str(drawn["things"][0]["what"]).is_equal("a windmill")  # the scene's answer is replaced, not changed under it


func test_nothing_already_there_changes_nothing() -> void:
	var drawn := {"things": [_thing("mill", "a windmill", 90, STILL)]}
	var answer := {"things": [_thing("crow", "a crow", 0, STILL)]}
	var split := SceneAlready.split_off(answer, drawn)
	assert_array(split["moved"]).is_empty()
	assert_dict(split["answer"]).is_equal(answer)
	assert_dict(split["before"]).is_equal(drawn)


func test_said_again_it_turns_where_it_is_not_drawn_ahead() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	var first := game.ride.newest_said()
	var told := Language.around_of(game.ride.scenes[first]["answer"])
	assert_array(told).contains(["a post by the lane on the right"])
	var again: Dictionary = TestSceneGame.ANSWER.duplicate(true)
	again["things"] = [(again["things"][0] as Dictionary).merged({"already_there": "a post by the lane on the right", "path": TURNING}, true),
		_thing("crow", "a crow", 0, STILL, {"already_there": ""})]
	FakeBackend.language_answer = again
	await game.narrate("The posts begin to turn.")
	var newest := game.ride.newest_said()
	assert_int(newest).is_greater(first)
	assert_array(game.ride.scenes[newest]["answer"]["things"].map(func(t): return t["what"])).is_equal(["a crow"])  # not drawn again ahead
	var post: Dictionary = game.ride.scenes[first]["answer"]["things"][0]
	assert_str(post["path"]["kind"]).is_equal("spinning in place")  # changed where it is
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains("\"event\":\"already_there\"")
