extends GdUnitTestSuite
## Two readers checking each other in the game, on the fake AI with a meaning reader made by hand:
## where they agree the scene's left be; where they don't, the traveller eases off and the scene's
## read again and put right in view.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneGameTests = preload("res://tests/unit/test_scene_game.gd")
const TestMeaningReader = preload("res://tests/unit/test_meaning_reader.gd")
const TestTrainedReader = preload("res://tests/unit/test_trained_reader.gd")
const Language = preload("res://scripts/narration/language.gd")


func before_test() -> void:
	FakeBackend.language_answer = SceneGameTests.ANSWER
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_pair_log")
	RunLog.new_file()


func after_test() -> void:
	FakeBackend.language_answer = {}
	FakeBackend.movement = "travelling_on"
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


## A game with two readers checking each other, its meaning reader leaning to `lean` (0: stopped).
func _paired(lean: int) -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	game.start_pair = true
	game.trained_path = "user://no_trained_reader.json"  # the thinking second look, whatever's saved
	add_child(game)
	for i in 300:
		if game.right_service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	game.meaning = TestMeaningReader.made(FakeBackend.EMBED_SIZE, lean)
	return game


func test_two_readers_that_agree_leave_the_scene_be() -> void:
	var game := await _paired(1)  # it reads the traveller still on the way, as the storyteller does
	await game.narrate("The lane runs on between the fields.")
	for i in 5:
		await get_tree().process_frame
	assert_bool(game._unsure()).is_false()
	assert_bool(game._to_right.is_empty() and not game.righting).is_true()


func test_two_readers_that_disagree_take_a_second_look() -> void:
	var game := await _paired(0)  # it reads the traveller stopped: the storyteller didn't
	await game.narrate("The lane runs down to the water.")
	var node: Node3D = game.ride.scenes[-1]["node"]
	FakeBackend.language_answer = SceneGameTests._river()  # the second look reads it otherwise
	for i in 30:
		if game._unsure():
			break
		await get_tree().process_frame
	assert_bool(game._unsure()).is_true()  # the traveller eases off while it's looked at again
	for i in 300:
		if not game.righting and game._to_right.is_empty() and game.ride.scenes[-1]["node"] != node:
			break
		await get_tree().process_frame
	assert_bool(game.ride.scenes[-1]["answer"]["stretches"][0]["way"]["water"]).is_true()
	assert_bool(game._unsure()).is_false()


## The same, with our own reader taking the second look.
func _with_our_reader(lean: int) -> SceneGame:
	var game := await _paired(lean)
	game.trained = TestTrainedReader.made()
	game.trained_backend = FakeBackend.new()
	game.add_child(game.trained_backend)
	return game


func test_our_reader_disagreeing_puts_the_end_right() -> void:
	var game := await _with_our_reader(1)  # the meaning reader agrees with the storyteller: our reader's asked all the same
	FakeBackend.movement = "arriving"  # it reads the traveller stopped: the storyteller didn't
	await game.narrate("The lane runs down to the mill.")
	for i in 60:
		if Language.stops(game.ride.scenes[-1]["answer"]):
			break
		await get_tree().process_frame
	assert_bool(Language.stops(game.ride.scenes[-1]["answer"])).is_true()
	assert_bool(game._unsure()).is_false()
	assert_bool(game._to_right.is_empty()).is_true()  # the thinking look isn't asked as well


func test_our_reader_agreeing_leaves_the_scene_be() -> void:
	var game := await _with_our_reader(0)
	FakeBackend.movement = "travelling_on"
	await game.narrate("The lane runs down past the mill.")
	var node: Node3D = game.ride.scenes[game.ride.newest_said()]["node"]
	for i in 10:
		await get_tree().process_frame
	assert_object(game.ride.scenes[game.ride.newest_said()]["node"]).is_same(node)  # more of the same follows it
	assert_bool(Language.stops(game.ride.scenes[-1]["answer"])).is_false()
	assert_bool(game._unsure()).is_false()


func test_a_stop_our_reader_adds_keeps_the_traveller_where_they_were() -> void:
	var game := await _with_our_reader(0)
	game.state["where"] = "the mill"
	FakeBackend.movement = "staying"  # the storyteller has them going on; our reader, still at the mill
	await game.narrate("We wait a while by the mill wheel.")
	for i in 60:
		if Language.stops(game.ride.scenes[-1]["answer"]):
			break
		await get_tree().process_frame
	assert_bool(Language.stops(game.ride.scenes[-1]["answer"])).is_true()
	assert_str(str(game.state["where"])).is_equal("the mill")
