extends GdUnitTestSuite
## The substitution log: every substitution kept across runs, with the narration it came from.

const SubstitutionLog = preload("res://scripts/spec/substitution_log.gd")
const RunLog = preload("res://scripts/util/run_log.gd")


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_substitution_log")
	if FileAccess.file_exists(SubstitutionLog.path()):
		DirAccess.remove_absolute(SubstitutionLog.path())


func after_test() -> void:
	if FileAccess.file_exists(SubstitutionLog.path()):
		DirAccess.remove_absolute(SubstitutionLog.path())
	RunLog.folder = ""


func test_substitutions_are_appended_with_their_narration() -> void:
	SubstitutionLog.write([{"asked": "tent", "used": "market_stall", "how": "declared"}], "a tent", "fake")
	SubstitutionLog.write([{"asked": "station", "used": "building_stable", "how": "detected"}], "a station", "fake")
	var lines := SubstitutionLog.read_all()
	assert_int(lines.size()).is_equal(2)
	assert_str(lines[0]["asked"]).is_equal("tent")
	assert_str(lines[1]["how"]).is_equal("detected")
	assert_str(lines[1]["narration"]).is_equal("a station")


func test_nothing_is_written_when_nothing_was_substituted() -> void:
	SubstitutionLog.write([], "an inn", "fake")
	assert_bool(FileAccess.file_exists(SubstitutionLog.path())).is_false()
