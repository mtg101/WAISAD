extends GdUnitTestSuite
## The run log: one JSON object per line, read back as written.

const RunLog = preload("res://scripts/util/run_log.gd")

const FOLDER := "user://test_run_log"


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path(FOLDER)
	RunLog.new_file()


func after_test() -> void:
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_lines_are_written_and_read_back_in_order() -> void:
	RunLog.write("first", {"n": 1})
	RunLog.write("second", {"text": "a line\nwith a break", "list": [1, 2]})
	var lines := RunLog.read_all()
	assert_int(lines.size()).is_equal(2)
	assert_str(lines[0]["event"]).is_equal("first")
	assert_float(lines[0]["n"]).is_equal(1.0)
	assert_str(lines[1]["text"]).is_equal("a line\nwith a break")
	assert_str(str(lines[1].get("t", ""))).is_not_empty()


func test_new_file_starts_a_fresh_log() -> void:
	RunLog.write("before", {})
	var first := RunLog.path()
	DirAccess.remove_absolute(first)
	RunLog.new_file()
	assert_array(RunLog.read_all()).is_empty()
