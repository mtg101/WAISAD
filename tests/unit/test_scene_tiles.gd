extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Ground tiles in the game (scene_tiles.gd), with the fake AI: each ground the storyteller names is
## painted once as a tile (the fake: a plain square), shown on the ground where it's said, listed with
## the things being made, and kept.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")


func before_test() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	SceneMaker.fake_folder = "user://test_scene_tiles_made"
	SceneMaker.fake_seconds = 0.2
	_clear_made()
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_tiles_log")
	RunLog.new_file()


func after_test() -> void:
	_clear_made()
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	SceneDrawer.tiles.clear()


func _clear_made() -> void:
	DirAccess.make_dir_recursive_absolute(SceneMaker.fake_folder)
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


## Each ground and way the storyteller names is painted once as a tile, shown where it's said (the way's along it),
## and kept: the next play shows it at once, without painting it again.
func test_a_grounds_tile_is_painted_once_shown_and_kept() -> void:
	var game := await _game()
	for i in 400:
		if game.maker.tiles.has("a field") and game.maker.tiles.has("a lane"):
			break
		await get_tree().process_frame
	assert_bool(game.maker.tiles.has("a field")).is_true()
	var way: MeshInstance3D = game.ride.scenes[0]["node"].get_node("Way")
	assert_array(way.get_meta("tile_words")).contains(["a lane"])
	assert_object((way.material_override as ShaderMaterial).get_shader_parameter("tile0")).is_not_null()
	var strip: MeshInstance3D = game.ride.scenes[0]["node"].get_node("Ground/Along")
	assert_array(strip.get_meta("tile_words")).contains(["a field"])
	assert_object((strip.material_override as ShaderMaterial).get_shader_parameter("tile0")).is_not_null()
	var listed: Array = game.progress.rows(game).filter(func(row: Dictionary) -> bool: return row["what"] == "the ground: a field")
	assert_str(listed[0]["stage"] if not listed.is_empty() else "not listed").is_equal("made")
	game.free()
	var again := await _game()
	var first: MeshInstance3D = again.ride.scenes[0]["node"].get_node("Ground/Along")
	assert_float(((first.material_override as ShaderMaterial).get_shader_parameter("shown") as Vector4).x).is_equal(1.0)
	await get_tree().create_timer(0.5).timeout
	assert_int(FileAccess.get_file_as_string(RunLog.path()).count('"event":"tile"')).is_equal(2)


## Things and tiles take turns in the painter: with a tile painting, a thing and another tile waiting,
## the thing goes next, then the tile.
func test_things_and_tiles_take_turns() -> void:
	var maker: SceneMaker = auto_free(SceneMaker.new())
	maker.fake = true
	add_child(maker)
	var done := []
	var tile := func(words: String) -> void:
		await maker.paint_tile(words)
		done.append(words)
	var thing := func(words: String) -> void:
		await maker.paint_and_shape(words, "a prompt")
		done.append(words)
	tile.call("first ground")
	await get_tree().process_frame
	tile.call("second ground")
	thing.call("a thing")
	var until := Time.get_ticks_msec() + 10000  # by the clock, not frames: GitHub's machine is slower
	while done.size() < 3 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_array(done).is_equal(["first ground", "a thing", "second ground"])
