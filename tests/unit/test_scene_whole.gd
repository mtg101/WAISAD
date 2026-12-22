extends GdUnitTestSuite
# gdlint: disable=max-line-length
## Things made whole from every side (scene_whole.gd), with the fake AI: a made thing is wanted, made
## whole when the game's quiet, kept (so it comes whole next play), drawn in place of TripoSR's shape,
## and listed on the dashboard.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const SceneWhole = preload("res://scripts/scene/scene_whole.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const Now = preload("res://scripts/dash/now.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")


func before_test() -> void:
	SceneMaker.fake_folder = "user://test_scene_whole_made"
	SceneMaker.fake_seconds = 0.1
	_clear_made()
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_whole_log")
	RunLog.new_file()


func after_test() -> void:
	_clear_made()
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}


func _clear_made() -> void:
	DirAccess.make_dir_recursive_absolute(SceneMaker.fake_folder)
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))


func _maker() -> SceneMaker:
	var maker: SceneMaker = auto_free(SceneMaker.new())
	maker.fake = true
	add_child(maker)
	return maker


func _until(done: Callable) -> void:
	var until := Time.get_ticks_msec() + 10000  # by the clock, not frames: GitHub's machine is slower
	while not done.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame


## A wanted thing waits while the game's busy, is made whole once it's quiet, and is kept: in
## whole.json, and as the maker's shape for it, so the next play draws it whole at once.
func test_made_whole_when_quiet_and_kept() -> void:
	var maker := _maker()
	var whole: SceneWhole = auto_free(SceneWhole.made_for(maker, null, ""))
	add_child(whole)
	var got := []
	whole.made.connect(func(words: String, glb: String) -> void: got.append([words, glb]))
	whole.want("a cart with a broken wheel")
	whole.next(false)
	assert_str(whole.making).is_equal("")
	whole.next(true)
	assert_str(whole.making).is_equal("a cart with a broken wheel")
	assert_bool(maker.busy).is_true()
	await _until(func() -> bool: return not got.is_empty())
	assert_array(got).has_size(1)
	assert_bool(FileAccess.file_exists(got[0][1])).is_true()
	assert_bool(maker.busy).is_false()
	assert_str(str(maker.kept.get("a cart with a broken wheel", ""))).is_equal(got[0][1])
	var again: SceneWhole = auto_free(SceneWhole.made_for(maker, null, ""))
	add_child(again)
	assert_str(str(again.whole.get("a cart with a broken wheel", ""))).is_equal(got[0][1])
	again.want("a cart with a broken wheel")
	assert_array(again.wanted).is_empty()


## It waits its turn: nothing starts while the maker's painting or shaping.
func test_waits_while_the_maker_is_busy() -> void:
	var maker := _maker()
	var whole: SceneWhole = auto_free(SceneWhole.made_for(maker, null, ""))
	add_child(whole)
	whole.want("a stone well")
	maker.busy = true
	whole.next(true)
	assert_str(whole.making).is_equal("")
	maker.busy = false
	whole.next(true)
	assert_str(whole.making).is_equal("a stone well")


## The dashboard lists it: what's being made whole, and how many are whole and waiting.
func test_dashboard_lists_it() -> void:
	var maker := _maker()
	var whole: SceneWhole = auto_free(SceneWhole.made_for(maker, null, ""))
	add_child(whole)
	whole.want("an oak")
	var rows := Now._made(maker, whole, 0)
	assert_str(rows[1]["state"]).is_equal("0 made whole, 1 waiting")
	whole.next(true)
	rows = Now._made(maker, whole, 0)
	assert_str(rows[0]["state"]).is_equal("0 to make")
	assert_str(rows[1]["state"]).contains("making an oak whole")


## In the game: a thing made from a picture is made whole afterwards and drawn whole in its scene.
func test_the_game_draws_it_whole() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	await _until(func() -> bool: return game.whole != null and not game.whole.whole.is_empty())
	assert_dict(game.whole.whole).is_not_empty()
	var words: String = game.whole.whole.keys()[0]
	assert_str(str(game.designs[words].get("made", ""))).is_equal(game.whole.whole[words])
	assert_int(FileAccess.get_file_as_string(RunLog.path()).count('"event":"made_whole"')).is_greater_equal(1)


class FakeVehicle extends RefCounted:
	var words := "in a cart"


class FakeRide extends Node:
	var vehicle := FakeVehicle.new()

	func ahead_all() -> Dictionary:
		return {vehicle.words: 0.0, "a well": 0.0}  # the well's in the scene being ridden through; the rest further


## The ride goes first: it's urgent while it isn't whole (ahead of things still to be made), and
## started before other wanted things, even one in the same scene (0 m ahead too); nothing else is.
func test_the_ride_is_made_whole_first() -> void:
	var maker := _maker()
	var ride: FakeRide = auto_free(FakeRide.new())
	var whole: SceneWhole = auto_free(SceneWhole.made_for(maker, ride, ""))
	add_child(whole)
	whole.want("a barn")
	assert_bool(whole.urgent()).is_false()
	whole.want("in a cart")
	whole.want("a well")
	assert_bool(whole.urgent()).is_true()
	whole.next(true)
	assert_str(whole.making).is_equal("in a cart")
	assert_bool(whole.urgent()).is_false()


## A thing that fills the card goes after the rest, and after MOST_FULL times it's left as made from its
## picture this play (22 Dec: hedgerow bushes filled it 13 times running, always next as the nearest).
func test_one_that_fills_the_card_isnt_tried_forever() -> void:
	var maker := _maker()
	var ride: FakeRide = auto_free(FakeRide.new())
	var whole: SceneWhole = auto_free(SceneWhole.made_for(maker, ride, ""))
	add_child(whole)
	whole.want("a barn")
	whole._again = true
	whole._failed("a well", "the card was nearly full")
	assert_array(whole.wanted).contains(["a well"])
	assert_array(whole.in_order()).is_equal(["a barn", "a well"])  # the well, nearer, after the barn now
	whole.wanted.erase("a well")  # taken to be tried (next)
	whole._failed("a well", "the card was nearly full")
	assert_array(whole.wanted).not_contains(["a well"])  # twice: left as it is
	var next_play: SceneWhole = auto_free(SceneWhole.made_for(maker, ride, ""))
	add_child(next_play)
	next_play.want("a well")
	assert_array(next_play.wanted).not_contains(["a well"])  # and in the next play
	whole._failed("a barn", "no room")
	assert_array(whole.wanted).contains(["a barn"])  # no room yet isn't its own fault: tried again
	assert_float(whole._not_before - Time.get_ticks_msec() / 1000.0).is_greater(SceneWhole.WAIT_SECONDS)  # no room even with ComfyUI's let go: a minute, not 10 s
