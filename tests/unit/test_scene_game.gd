extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The game drawn from the language, with the fake AI: what's said is drawn on the end of the way
## and ridden into; things come as blocks and take their designed shape as each design comes; the
## way goes on when nothing more is said, and a stop is a stop; then each thing is made from a
## picture (the fake: the test post), and kept.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const SceneSpeaker = preload("res://scripts/scene/scene_speaker.gd")
const TestMeaningReader = preload("res://tests/unit/test_meaning_reader.gd")

const ANSWER := {
	"ends": "still travelling", "somewhere_new": false, "place": "", "riding": "in a cart",
	"stretches": [{"length_m": 60, "turn_deg": 30, "climb_m": 2, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 3, "hides_what_follows": false}],
	"ground": [{"where": "everywhere", "stretch": -1, "surface": {"what": "a field", "colour": "#50a040", "water": false}, "scatter": []}],
	"things": [{"id": "post", "what": "a post by the lane", "count": 2, "size_m": [0.5, 0.5, 2], "arrangement": "in a line", "extent_m": 10, "facing_deg": 0, "hangs_on": "",
		"at": {"stretch": 0, "along_m": 30, "bearing_deg": 90, "distance_m": 4, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#806040"}],
	"particles": [], "light": {"sun_height_deg": 20, "sky_colour": "#a0b0d0", "cloud": 0.2, "haze": 0.1}, "only_mentioned": [],
}


func before_test() -> void:
	FakeBackend.language_answer = ANSWER
	SceneMaker.fake_folder = "user://test_scene_game_made"
	SceneMaker.fake_seconds = 0.2
	_clear_made()
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_game_log")
	RunLog.new_file()


func after_test() -> void:
	_clear_made()
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	FakeBackend.language_ends = ""
	FakeBackend.think_seconds = 0.0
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


func test_the_opening_is_drawn_and_ridden() -> void:
	var game := await _game()
	assert_int(game.ride.scenes.size()).is_greater_equal(1)
	assert_float(game.ride.way_left()).is_greater(30.0)
	game.ride.step(1.0)
	assert_float(game.ride.along).is_greater(0.0)


func test_things_come_as_blocks_then_take_their_shape() -> void:
	SceneMaker.fake_seconds = 60.0  # not made from a picture yet: its design shows
	var game := await _game()
	var node: Node3D = game.ride.scenes[-1]["node"]
	var post: Node3D = node.find_child("post", true, false)
	assert_int(post.get_child(0).get_child_count()).is_equal(1)  # a block, at once
	for i in 200:
		if game.designs.has("a post by the lane") and not game.designing:
			break
		await get_tree().process_frame
	await get_tree().process_frame
	post = node.find_child("post", true, false)
	assert_int(post.get_child(0).get_child_count()).is_equal(2)  # the fake design's post and ball


func test_the_way_goes_on_when_nothing_more_is_said() -> void:
	var game := await _game()
	var scenes_before: int = game.ride.scenes.size()
	for i in 20:
		game.ride.step(1.0)
	assert_int(game.ride.scenes.size()).is_greater(scenes_before)
	assert_bool(game.ride.scenes[-1]["filler"]).is_true()


func test_a_stop_is_a_stop() -> void:
	var game := await _game()
	FakeBackend.language_ends = "stopped or staying"
	await game.narrate("We pull up by the gate.")
	for i in 60:
		game.ride.step(0.5)
	assert_bool(game.ride.stopped()).is_true()
	var where := game.ride.along
	game.ride.step(1.0)
	assert_float(game.ride.along).is_equal(where)
	# Stopped, the traveller looks down at what's round them, not off at the horizon.
	var looking: Vector3 = -game.ride.camera.global_transform.basis.z
	assert_float(looking.y).is_less(-0.2)


func _ride() -> SceneRide:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	return ride


func _river() -> Dictionary:
	var better := ANSWER.duplicate(true)
	better["stretches"][0]["length_m"] = 90  # a different shape: kept only where it's not yet reached
	better["stretches"][0]["way"] = {"what": "a river", "colour": "#3060a0", "water": true}
	better["things"] = []
	return better


func test_a_scene_not_yet_reached_is_drawn_again_whole() -> void:
	var ride := _ride()
	ride.add(ANSWER)
	ride.add(ANSWER)
	var ahead: Node3D = ride.scenes[1]["node"]
	var said_seed: int = ride.scenes[1]["seed"]
	var said := ride.correct(ahead, _river())
	assert_str(said["how"]).is_equal("whole")
	assert_int(ride.scenes.size()).is_equal(2)
	assert_bool(ride.scenes[1]["answer"]["stretches"][0]["way"]["water"]).is_true()
	assert_float(SceneRide.way_length(ride.scenes[1]["node"])).is_greater(SceneRide.way_length(ride.scenes[0]["node"]))
	assert_int(ride.scenes[1]["seed"]).is_equal(said_seed)  # what's unchanged stays put


func test_a_scene_being_ridden_keeps_its_way_and_takes_the_rest() -> void:
	var ride := _ride()
	ride.add(ANSWER)
	ride.step(1.0)
	var node: Node3D = ride.scenes[0]["node"]
	var length := SceneRide.way_length(node)
	var said := ride.correct(node, _river())
	assert_str(said["how"]).is_equal("in place")
	var now: Dictionary = ride.scenes[0]
	assert_float(SceneRide.way_length(now["node"])).is_equal(length)
	assert_int(now["answer"]["stretches"][0]["length_m"]).is_equal(60)
	assert_bool(now["answer"]["stretches"][0]["way"]["water"]).is_true()
	assert_int(now["answer"]["things"].size()).is_equal(0)


func test_unsure_the_traveller_eases_off_gently() -> void:
	var ride := _ride()
	ride.add(ANSWER)
	ride.unsure = true
	ride.step(0.1)
	assert_float(ride._speed).is_greater(SceneRide.SPEED * SceneRide.CAUTION)  # no jolt
	for i in 30:
		ride.step(0.1)
	assert_float(ride._speed).is_equal_approx(SceneRide.SPEED * SceneRide.CAUTION, 0.01)
	ride.unsure = false
	for i in 30:
		ride.step(0.1)
	assert_float(ride._speed).is_equal_approx(SceneRide.SPEED, 0.01)


func test_a_stretch_keeps_the_shape_it_was_drawn_with() -> void:
	var kept := SceneRide.kept_shape([{"length_m": 40}], [{"length_m": 90, "turn_deg": 45, "way": {"what": "a river"}}])
	assert_dict(kept[0]).is_equal({"length_m": 40, "way": {"what": "a river"}})


func test_a_correction_can_stop_the_journey_where_it_has_not_passed() -> void:
	var ride := _ride()
	ride.add(ANSWER)
	ride.step(1.0)
	var stopping := ANSWER.duplicate(true)
	stopping["ends"] = "stopped or staying"
	ride.correct(ride.scenes[0]["node"], stopping)
	assert_float(ride.stop_at).is_equal(SceneRide.way_length(ride.scenes[0]["node"]))
	for i in 60:
		ride.step(0.5)
	assert_bool(ride.stopped()).is_true()


func test_a_quick_reading_is_put_right_in_view() -> void:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	game.start_right = true
	add_child(game)
	for i in 300:
		if game.right_service != null and not game.reading and not game.righting and game._to_right.is_empty() and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	await game.narrate("The lane runs down to the water.")
	var node: Node3D = game.ride.scenes[-1]["node"]
	assert_bool(game.ride.scenes[-1]["answer"]["stretches"][0]["way"]["water"]).is_false()  # the quick reading, drawn at once
	assert_bool(game._unsure()).is_true()  # still to be checked: the traveller eases off
	FakeBackend.language_answer = _river()  # the bigger storyteller reads it otherwise
	for i in 300:
		if not game.righting and game._to_right.is_empty() and game.ride.scenes[-1]["node"] != node:
			break
		await get_tree().process_frame
	assert_bool(game.ride.scenes[-1]["answer"]["stretches"][0]["way"]["water"]).is_true()
	assert_bool(game._unsure()).is_false()


## A game with two readers checking each other, its meaning reader leaning to `lean` (0: stopped).
func _paired(lean: int) -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	game.start_pair = true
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
	FakeBackend.language_answer = _river()  # the second look reads it otherwise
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


func test_a_reading_is_said_a_sentence_at_a_time() -> void:
	assert_array(SceneSpeaker.sentences("We ride on. A mill turns! Is that smoke?  and then")).is_equal(["We ride on.", "A mill turns!", "Is that smoke?", "and then"])
	var game := await _game()
	assert_str(game.speaker.state).is_equal("off")  # the canned AI says nothing aloud
	game.speaker.say("Not said.")
	assert_array(game.speaker.waiting).is_empty()


func test_the_same_scene_in_other_words_is_left_alone() -> void:
	var other := ANSWER.duplicate(true)
	other["reading"] = "In other words."
	var same := ANSWER.duplicate(true)
	same["reading"] = "The cart goes down the lane."
	assert_dict(SceneGame._without_reading(other)).is_equal(SceneGame._without_reading(same))


func test_a_side_nothing_is_said_of_keeps_its_ground() -> void:
	var last := {"ground": [{"where": "left", "stretch": 0, "surface": {"colour": "#50a040"}}, {"where": "right", "stretch": 0, "surface": {"colour": "#a0a040"}}]}
	var now := {"ground": [{"where": "left", "stretch": 0, "surface": {"colour": "#205020"}}]}
	var ground: Array = SceneRide.carried(last, now)["ground"]
	assert_int(ground.size()).is_equal(2)
	assert_str(ground[0]["where"]).is_equal("right")
	assert_str(ground[0]["surface"]["colour"]).is_equal("#a0a040")
	assert_str(ground[-1]["surface"]["colour"]).is_equal("#205020")  # what's said wins where it's said
	# Ground everywhere said: nothing carried.
	var everywhere := {"ground": [{"where": "everywhere", "stretch": -1, "surface": {"colour": "#808080"}}]}
	assert_int(SceneRide.carried(last, everywhere)["ground"].size()).is_equal(1)
	# Ground only ahead or round the place leaves the sides to carry on.
	var ahead := {"ground": [{"where": "ahead", "stretch": -1, "surface": {"colour": "#303030"}}, {"where": "around the place", "stretch": -1, "surface": {"colour": "#404040"}}]}
	var kept: Array = SceneRide.carried(last, ahead)["ground"]
	assert_int(kept.size()).is_equal(4)
	assert_str(kept[-2]["where"]).is_equal("ahead")
	assert_str(kept[-1]["where"]).is_equal("around the place")


func test_what_is_said_does_not_wait_for_a_design() -> void:
	var game := await _game()
	for i in 100:
		if not game.designing and game._to_design.is_empty():
			break
		await get_tree().process_frame
	FakeBackend.think_seconds = 3.0
	game._to_design.append("a barrel")
	for i in 30:
		if game.designing:
			break
		await get_tree().process_frame
	assert_bool(game.designing).is_true()
	FakeBackend.think_seconds = 0.0  # the design in flight keeps its 3 s; the narration's read is quick
	var started := Time.get_ticks_msec()
	game.narrate("We pass a barrel by the lane.")
	for i in 400:
		if not game.reading:
			break
		await get_tree().process_frame
	assert_bool(game.reading).is_false()
	assert_int(Time.get_ticks_msec() - started).is_less(1500)  # read without waiting out the design's 3 s
	assert_int(game.designer._stops).is_equal(1)  # the design in flight was stopped
	for i in 400:
		if game.designs.has("a barrel"):
			break
		await get_tree().process_frame
	assert_bool(game.designs.has("a barrel")).is_true()  # stopped, then asked again


func test_things_are_made_from_pictures_and_kept() -> void:
	var game := await _game()
	for i in 400:
		if game.designs.get("a post by the lane", {}).has("made"):
			break
		await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(game.designs.get("a post by the lane", {}).has("made")).is_true()
	var post: Node3D = game.ride.scenes[-1]["node"].find_child("post", true, false)
	var shape := post.get_child(0).get_child(0) as MeshInstance3D
	assert_bool((shape.material_override as StandardMaterial3D).vertex_color_use_as_albedo).is_true()  # the made shape, in its own colours
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains('"event":"made"')
	# Said again in another game: drawn made at once, not made again.
	var again := await _game()
	assert_bool(again.designs.get("a post by the lane", {}).has("made")).is_true()
	assert_bool(again._to_make.has("a post by the lane")).is_false()


func test_the_painting_workflow_goes_out_with_whole_numbers() -> void:
	# Godot reads JSON numbers as floats; ComfyUI refuses a link written ["77:86", 0.0].
	var flow = JSON.parse_string(FileAccess.get_file_as_string(SceneMaker.WORKFLOW))
	var sent := JSON.stringify(SceneMaker.whole_numbers(flow))
	assert_bool(sent.contains(".0,") or sent.contains(".0]") or sent.contains(".0}")).is_false()
	assert_str(sent).contains("\"77:86\",0]")


func test_the_picture_asking_is_the_try_outs_word_for_word() -> void:
	assert_str(FileAccess.get_file_as_string("res://tools/made_try.py")).contains(SceneMaker.PROMPT_ASK)
