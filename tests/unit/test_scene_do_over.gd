extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Doing a thing over (scene_do_over.gd), with the fake AI: the thing's made afresh, first of all
## waiting, under new file names, the old shape drawn meanwhile; logged; and kept between plays.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const GameTest = preload("res://tests/unit/test_scene_game.gd")


func before_test() -> void:
	FakeBackend.language_answer = GameTest.ANSWER
	SceneMaker.fake_folder = "user://test_scene_do_over_made"
	SceneMaker.fake_seconds = 0.2
	_clear_made()
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_do_over_log")
	RunLog.new_file()


func after_test() -> void:
	_clear_made()
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func _clear_made() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))


func _game() -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func test_a_thing_done_over_is_made_afresh_under_new_files_the_old_drawn_meanwhile() -> void:
	var game := await _game()
	for i in 400:
		if game.designs.get("a post by the lane", {}).has("made"):
			break
		await get_tree().process_frame
	var old: String = game.designs["a post by the lane"]["made"]
	var part: Node = game.get_children().filter(func(c): return c.has_method("again_for"))[0]
	part.again_for("a post by the lane")
	assert_str(game.designs["a post by the lane"]["made"]).is_equal(old)  # still drawn till the new one comes
	assert_bool(game.maker.kept.has("a post by the lane")).is_false()
	assert_str(game._next_to_make()).is_equal("a post by the lane")  # first, ahead or not
	game._to_make.append("a post by the lane")
	for i in 400:
		if str(game.designs["a post by the lane"]["made"]) != old:
			break
		await get_tree().process_frame
	assert_str(str(game.designs["a post by the lane"]["made"])).contains("_again1")
	assert_str(game.maker.stem("a post by the lane")).ends_with("_again1")
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"do_over"')
	# Kept between plays: the next game draws the new one at once.
	var next := await _game()
	assert_str(str(next.designs.get("a post by the lane", {}).get("made", ""))).contains("_again1")
