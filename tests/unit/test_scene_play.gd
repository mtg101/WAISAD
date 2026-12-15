extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Playing the new game, on the fake AI: the four suggestions, one picked and said; what's heard
## said unless it's typed over; and the title card while it gets ready.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const FakeSpeech = preload("res://scripts/voice/fake_speech.gd")
const SceneIntro = preload("res://scripts/scene/scene_intro.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")


func before_test() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	SceneMaker.fake_folder = "user://test_scene_play_made"
	SceneMaker.fake_seconds = 0.2
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_play_log")
	RunLog.new_file()


func after_test() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	FakeSpeech.heard = []
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func _game() -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func test_suggestions_come_and_one_picked_is_said() -> void:
	var game := await _game()
	for i in 300:
		if game.suggest_bar.doing == "ready":
			break
		await get_tree().process_frame
	assert_str(game.suggest_bar.doing).is_equal("ready")
	var first: String = game.suggest_bar.option(0)["text"]
	assert_bool(game.suggest_bar.pick(0)).is_true()
	assert_str(game._entry.text).is_equal(first)  # in the box a moment, to change first
	game._send_at = 0.0
	for i in 200:
		if game._story.size() > 1 and not game.reading:
			break
		await get_tree().process_frame
	assert_str(str(game._story[-1])).is_equal(first)
	assert_int(game.ride.scenes.filter(func(s): return not s["filler"]).size()).is_equal(2)


func test_what_is_heard_is_said_unless_it_is_changed() -> void:
	var game := await _game()
	await game.voice.turn(true)
	assert_str(game.voice.state).is_equal("ready")
	FakeSpeech.heard = ["We stop by the well"]
	await game.voice.hear(PackedByteArray())
	assert_str(game._entry.text).is_equal("We stop by the well")
	game._entry.text = "We stop by the old well"  # typed over: it waits for Enter
	game._entry.text_changed.emit(game._entry.text)
	game._send_at = minf(game._send_at, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(game._story.size()).is_equal(1)  # only the opening


func test_the_title_card_writes_the_opening_then_dissolves() -> void:
	var intro := SceneIntro.new()
	intro.opening = "We set off along the road"
	add_child(intro)
	intro._process(1.0)
	assert_str(intro._words.text).is_equal("\"We\"")  # a word at a time
	intro.doing("Getting the storyteller ready...")
	assert_str(intro._doing.text).is_equal("Getting the storyteller ready...")
	intro.done()
	assert_str(intro._words.text).is_equal("\"We set off along the road\"")  # whole, as the world comes
	await get_tree().create_timer(SceneIntro.DISSOLVE_SECONDS + 1.0).timeout
	assert_bool(is_instance_valid(intro)).is_false()  # dissolved and gone
