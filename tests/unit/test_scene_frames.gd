extends GdUnitTestSuite
## The frame rate (SceneFrames): counted over EVERY seconds, the slowest frame and the stutters kept,
## logged once a span, and shown as words.

const SceneFrames = preload("res://scripts/scene/scene_frames.gd")
const RunLog = preload("res://scripts/util/run_log.gd")


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_frames_log")
	RunLog.new_file()


func after_test() -> void:
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_the_frame_rate_and_the_stutters_are_counted_and_logged() -> void:
	var frames := SceneFrames.new()
	assert_str(frames.text()).is_equal("measuring the frame rate")
	var logged := false
	for i in 599:
		logged = frames.tick(1.0 / 60.0) or logged
	assert_bool(logged).is_false()
	logged = frames.tick(0.1)  # one stutter, a tenth of a second, ends the span
	assert_bool(logged).is_true()
	assert_float(frames.fps).is_equal_approx(600.0 / (599.0 / 60.0 + 0.1), 0.01)
	assert_float(frames.slowest_ms).is_equal_approx(100.0, 0.01)
	assert_str(frames.text()).is_equal("60 fps, slowest 100 ms")
	var written := FileAccess.get_file_as_string(RunLog.path())
	assert_str(written).contains('"event":"frames"')
	assert_str(written).contains('"slow":1')
	for key in ["draws", "triangles", "drawn", "cpu_ms", "gpu_ms"]:  # what the drawing costs, to tell its weight from a shared card
		assert_str(written).contains('"%s":' % key)


func test_the_frame_rate_is_shown_at_the_top_left() -> void:
	var frames := SceneFrames.new()
	var parent: Node = auto_free(Node.new())
	add_child(parent)
	frames.shown(parent)
	frames.tick(0.016)
	var label: Label = parent.get_child(0).get_child(0)
	assert_str(label.text).ends_with(" fps")
	assert_vector(label.position).is_equal(Vector2(10, 8))
	assert_object(label.get_theme_stylebox("normal")).is_instanceof(StyleBoxFlat)  # on a dark backing, to read over the scene
