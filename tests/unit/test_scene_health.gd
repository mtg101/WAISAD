extends GdUnitTestSuite
## How the game holds up (SceneHealth): once a span, `health` in the run log with the game's memory,
## video memory, frame rate, objects, narrations told, scenes kept, the save's size and the made things.

const SceneHealth = preload("res://scripts/scene/scene_health.gd")
const RunLog = preload("res://scripts/util/run_log.gd")


func before_test() -> void:
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_health_log")
	RunLog.new_file()


func after_test() -> void:
	SceneHealth.every = 60.0
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func test_health_is_logged_once_a_span() -> void:
	SceneHealth.every = 0.2
	var parent: Node = auto_free(Node.new())  # no game's parts: told, scenes and the save are 0
	add_child(parent)
	var health := SceneHealth.new()
	parent.add_child(health)
	var figures := health.now()
	for key in ["memory_mb", "video_mb", "texture_mb", "fps", "objects", "nodes", "orphans", "resources", "told", "scenes", "save_kb", "made_files", "made_mb"]:
		assert_bool(figures.has(key)).override_failure_message("no " + key).is_true()
	assert_float(float(figures["memory_mb"])).is_greater(0.0)
	assert_int(int(figures["told"])).is_equal(0)
	for i in 60:
		await get_tree().process_frame
		if FileAccess.get_file_as_string(RunLog.path()).contains("\"health\""):
			break
		await get_tree().create_timer(0.05).timeout
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains("\"event\":\"health\"")
