extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Playing the new game, on the fake AI: the four suggestions, one picked and said; what's heard
## said unless it's typed over; and the title card while it gets ready.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const FakeSpeech = preload("res://scripts/voice/fake_speech.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const SceneIntro = preload("res://scripts/scene/scene_intro.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")
const Session = preload("res://scripts/dash/session.gd")
const Now = preload("res://scripts/dash/now.gd")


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
	FakeBackend.think_seconds = 0.0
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


func test_the_stick_and_mouse_look_round_and_a_click_looks_ahead() -> void:
	var game := await _game()
	var ride: Node = game.ride
	ride.look_input = Vector2(1, 0)
	ride.step(0.5)
	assert_float(ride.head.x).is_less(-0.5)  # turned right a good way
	ride.look_input = Vector2.ZERO
	var turned: float = ride.head.x
	ride.step(0.5)
	assert_float(ride.head.x).is_equal(turned)  # and stays there
	ride.look_by(Vector2(0, 100))
	assert_float(ride.head.y).is_less(0.0)  # the mouse looks down
	ride.recentre()
	for i in 60:
		ride.step(0.1)
	assert_vector(ride.head).is_equal(Vector2.ZERO)  # back to the way ahead



func test_the_left_stick_moves_the_view_out_and_a_click_puts_it_back() -> void:
	var game := await _game()
	var ride: Node = game.ride
	ride.view_input = Vector2(0, 1)  # pulled back: out
	ride.step(1.0)
	ride.view_input = Vector2.ZERO
	assert_float(ride.view_back).is_equal(SceneRide.VIEW_RATE)
	ride.move_view(1000.0)
	assert_float(ride.view_back).is_equal(SceneRide.VIEW_MOST_OUT)  # no further than that
	var click := InputEventJoypadButton.new()
	click.button_index = JOY_BUTTON_LEFT_STICK
	click.pressed = true
	game._input(click)
	assert_float(ride.view_back).is_equal(0.0)
	ride.move_view(10.0)
	ride.step(0.0)
	var back: Vector3 = ride.camera.global_position
	ride.move_view(-10.0)
	ride.step(0.0)
	assert_float(back.distance_to(ride.camera.global_position)).is_equal_approx(10.0, 0.5)  # moved back along the look


func test_the_left_stick_across_goes_round_whats_ridden_travelling_and_a_click_puts_it_back() -> void:
	var game := await _game()
	var ride: Node = game.ride
	ride.step(0.1)
	var behind: Vector3 = ride.camera.global_position
	ride.view_input = Vector2(1, 0)
	for i in 30:
		ride.step(0.1)  # 3 s at full tilt: 210 degrees round, still moving
	ride.view_input = Vector2.ZERO
	assert_float(absf(ride.round_angle)).is_greater(2.0)
	var middle: Vector3 = ride.vehicle.global_position
	var to_view: Vector3 = ride.camera.global_position - middle
	var was: Vector3 = behind - middle
	assert_float(Vector2(to_view.x, to_view.z).normalized().dot(Vector2(was.x, was.z).normalized())).is_less(0.0)  # round to its other side
	var looking: Vector3 = -ride.camera.global_basis.z
	assert_float(looking.dot((middle - ride.camera.global_position).normalized())).is_greater(0.9)  # looking at it
	var click := InputEventJoypadButton.new()
	click.button_index = JOY_BUTTON_LEFT_STICK
	click.pressed = true
	game._input(click)
	assert_float(ride.round_angle).is_equal(0.0)


func test_round_ridden_turns_the_view_round_the_middle_and_looks_at_it() -> void:
	var middle := Vector3(0, 1, 0)
	var same := SceneRide._round_ridden(middle, Vector3(-10, 3, 0), Vector3(20, 1, 0), 0.0)
	assert_vector(same[0]).is_equal(Vector3(-10, 3, 0))
	assert_vector(same[1]).is_equal(Vector3(20, 1, 0))
	var half := SceneRide._round_ridden(middle, Vector3(-10, 3, 0), Vector3(20, 1, 0), PI)
	assert_vector(half[0]).is_equal_approx(Vector3(10, 3, 0), Vector3.ONE * 0.001)
	assert_vector(half[1]).is_equal(middle)


func test_x_shows_each_things_name_above_it() -> void:
	var game := await _game()
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	game._input(x)
	assert_bool(game.thing_names.shown).is_true()
	game.thing_names._process(1.0)
	var labels: Array = game.thing_names.labels()
	assert_int(labels.size()).is_greater(0)
	var words: Array = labels.map(func(l): return str(l.text))
	assert_bool(words.has(str(labels[0].get_parent().get_meta("what")))).is_true()
	for label in labels:  # each over its own piece, not where the thing's node stands (its scene's start)
		var at: Vector3 = label.global_position
		var near := (label.get_parent() as Node3D).get_children().filter(func(n): return n is MeshInstance3D or (n is Node3D and not n is Label3D)).any(
			func(piece): return Vector2(piece.global_position.x, piece.global_position.z).distance_to(Vector2(at.x, at.z)) < 3.0)
		assert_bool(near).is_true()
		assert_float(label.position.y).is_greater(0.5)  # and above the ground (in the thing's own space: it may still be growing in)
	game._input(x)
	assert_bool(game.thing_names.shown).is_false()
	assert_bool(labels.any(func(l): return l.visible)).is_false()

func test_what_is_sent_shows_at_once_and_counts_while_it_is_read() -> void:
	var game := await _game()
	FakeBackend.think_seconds = 2.0
	game.narrate("We pass a mill")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_str(game._heard.text).contains("We pass a mill")
	assert_str(game._status.text).starts_with("Heard. The storyteller is reading it...")
	FakeBackend.think_seconds = 0.0


func test_the_dashboard_follows_what_is_said_and_what_everything_is_doing() -> void:
	var game := await _game()
	var session: RefCounted = game.dash.dashboard.session
	assert_int(session.narrations.size()).is_equal(1)  # the opening
	var opening: Dictionary = session.narrations[0]
	assert_str(opening["said"]).is_equal(SceneGame.OPENING)
	assert_int(opening["attempts"].size()).is_equal(1)
	assert_str(opening["made"]).starts_with("drawn")
	assert_int(Session.thinking_ms(opening)).is_greater_equal(0)
	for i in 300:
		if not session.shapes.is_empty():
			break
		await get_tree().process_frame
	assert_bool(session.shapes.is_empty()).is_false()  # the post designed, on the dashboard
	var rows: Array = Now.rows(game, session)
	var what := rows.map(func(r): return r["what"])
	assert_array(what).contains(["Voice (whisper)", "Storyteller", "Our reader", "Suggestions", "Designs", "Made from pictures", "Journey"])
	game.dash.toggle()
	assert_bool(game.dash.dashboard.visible).is_true()  # F1
	game.dash.toggle()
