extends GdUnitTestSuite
# gdlint: disable=max-line-length
## What the new game's doing, what's next and when (scene_progress.gd), on screen and as the
## dashboard's first view; and what's said lasting down the road (SceneRide.lasting).

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneProgress = preload("res://scripts/scene/scene_progress.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")
const Dashboard = preload("res://scripts/dash/dashboard.gd")

## Forty pines in a cluster on the left, a waterfall, and a deer walking: only the pines go on.
const THINGS := [
	{"id": "pines", "what": "tall pines", "count": 40, "arrangement": "cluster", "extent_m": 20, "at": {"stretch": 2, "along_m": 5, "bearing_deg": -45, "distance_m": 12, "height_m": 0}, "path": {"kind": "still"}},
	{"id": "cones", "what": "pine cones", "count": 1, "arrangement": "just one", "hangs_on": "pines", "at": {"stretch": 2, "along_m": 5, "bearing_deg": -45, "distance_m": 12, "height_m": 8}, "path": {"kind": "still"}},
	{"id": "falls", "what": "a waterfall", "count": 1, "arrangement": "just one", "at": {"stretch": 2, "along_m": 40, "bearing_deg": 90, "distance_m": 20, "height_m": 0}, "path": {"kind": "still"}},
	{"id": "deer", "what": "deer", "count": 3, "arrangement": "scattered", "at": {"stretch": 2, "along_m": 10, "bearing_deg": 60, "distance_m": 15, "height_m": 0}, "path": {"kind": "passing across and away"}},
]


func before_test() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	SceneMaker.fake_folder = "user://test_scene_progress_made"
	SceneMaker.fake_seconds = 0.2
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_progress_log")
	RunLog.new_file()


func after_test() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	FakeBackend.think_seconds = 0.0
	if FileAccess.file_exists(RunLog.path()):
		DirAccess.remove_absolute(RunLog.path())
	RunLog.folder = ""
	RunLog.new_file()


func _game() -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 10000:  # by time, not frames: a fast machine's frames are short
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func test_a_steps_time_is_guessed_then_measured() -> void:
	var progress := SceneProgress.new()
	assert_float(progress.usual("design")).is_equal(SceneProgress.GUESS["design"])
	progress.took("design", 4.0)
	progress.took("design", 8.0)
	assert_float(progress.usual("design")).is_equal(6.0)
	assert_str(SceneProgress._countdown(2.0, 6.0)).is_equal("2 s, about 4 s left")
	assert_str(SceneProgress._countdown(9.0, 6.0)).is_equal("9 s (longer than the usual 6 s)")
	assert_str(SceneProgress._countdown(0.004, 0.003)).is_equal("0 s, about 0 s left")  # as shown, not "longer than the usual 0 s"


func test_each_thing_said_shows_where_its_got_to() -> void:
	FakeBackend.think_seconds = 0.5
	var game := await _game()
	assert_array(game.wanted_order).contains(["a post by the lane"])
	var seen := {}
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000:
		var rows: Array = game.progress.rows(game).filter(func(row: Dictionary) -> bool: return row.get("what", "") == "a post by the lane")
		if not rows.is_empty():
			seen[rows[0]["stage"]] = true
		if rows.size() > 0 and rows[0]["stage"] == "made whole":
			break
		await get_tree().process_frame
	assert_bool(seen.has("being shaped")).override_failure_message("stages seen: %s" % seen.keys()).is_true()
	assert_bool(seen.has("made whole")).override_failure_message("stages seen: %s" % seen.keys()).is_true()  # made, then whole from every side
	assert_str(game.progress_text()).contains("a post by the lane: made whole")
	assert_str(game.progress_text()).contains("Read as: ")  # the storyteller's reading: what it made of it
	assert_str(game.progress_text()).contains("Riding on")
	assert_float(game.progress.usual("read")).is_not_equal(SceneProgress.GUESS["read"])  # measured


## Made things never hide what's waiting (Russell, 21 Dec): being made first, then waiting soonest
## first, then finished for a minute, then gone.
func test_the_list_shows_the_whole_queue_and_lets_finished_go() -> void:
	var progress := SceneProgress.new()
	var rows := [
		{"what": "a well", "stage": "made whole", "when": ""},
		{"what": "a barn", "stage": "a block: 2nd to be shaped", "when": "in about 30 s", "in_s": 18.0},
		{"what": "an oak", "stage": "being made whole", "when": "about 20 s"},
		{"what": "a cart", "stage": "made; waiting to be made whole", "when": "", "in_s": 45.0},
		{"what": "a gate", "stage": "a block: 1st to be shaped", "when": "in about 12 s", "in_s": 0.0},
	]
	var listed := progress._in_order(rows, 100.0).map(func(row: Dictionary) -> String: return row["what"])
	assert_array(listed).is_equal(["an oak", "a gate", "a barn", "a cart", "a well"])
	listed = progress._in_order(rows, 100.0 + SceneProgress.DONE_SHOWN + 1.0).map(func(row: Dictionary) -> String: return row["what"])
	assert_array(listed).is_equal(["an oak", "a gate", "a barn", "a cart"])  # the well, made a minute ago, gone


func test_reading_and_what_waits_show_with_a_countdown() -> void:
	var game := await _game()
	FakeBackend.think_seconds = 1.0
	game.narrate("We ride on past a mill.")
	game.narrate("Then a bridge.")
	await get_tree().process_frame
	var text := game.progress_text()
	assert_str(text).contains("Reading what you said: 0 s, about")
	assert_str(text).contains("1 more said, waiting to be read")


func test_a_group_goes_on_down_the_road() -> void:
	var lasting := SceneRide.lasting(THINGS)
	assert_array(lasting.map(func(t): return t["id"])).contains_exactly(["pines", "cones"])  # the pines and their part, not the falls or the deer passing
	assert_int(int(lasting[0]["at"]["stretch"])).is_equal(0)
	assert_float(float(lasting[0]["at"]["along_m"])).is_equal(SceneRide.GOES_ON * 0.5)
	assert_float(float(lasting[0]["at"]["bearing_deg"])).is_equal(-45.0)  # the side it was on
	assert_int(int(THINGS[0]["at"]["stretch"])).is_equal(2)  # the scene's own left as it was


func test_the_dashboard_opens_on_the_basics() -> void:
	var game := await _game()
	var dash: Dashboard = auto_free(Dashboard.new())
	dash.game = game
	add_child(dash)
	dash._show_now()
	assert_bool(dash._basics.visible).is_true()
	assert_bool(dash._all.visible).is_false()
	assert_str(dash._basics.text).contains("a post by the lane")
	dash._all_button.button_pressed = true
	assert_bool(dash._all.visible).is_true()
	var bare: Dashboard = auto_free(Dashboard.new())
	add_child(bare)
	bare._show_now()  # no game with basics: everything, at once
	assert_bool(bare._all.visible).is_true()


func test_the_way_goes_on_as_its_last_stretch() -> void:
	var grounds := [  # a forest giving way to meadows (seen in play, 20 Dec: the forest went on)
		{"where": "left", "stretch": 0, "surface": {"what": "forest floor"}}, {"where": "right", "stretch": 0, "surface": {"what": "forest floor"}},
		{"where": "left", "stretch": 1, "surface": {"what": "meadow"}}, {"where": "right", "stretch": 1, "surface": {"what": "meadow"}},
		{"where": "around the place", "stretch": -1, "surface": {"what": "dew"}}]
	var going := SceneRide.going_on_ground(grounds, 1)
	assert_array(going.map(func(g: Dictionary) -> String: return g["surface"]["what"])).is_equal(["meadow", "meadow", "dew"])
	assert_array(SceneRide.going_on_ground(grounds.slice(0, 2), 1).map(func(g: Dictionary) -> int: return g["stretch"])).is_equal([-1, -1])  # said only of the first: that goes on


func test_closing_the_window_keeps_the_journey() -> void:
	var game := await _game()
	var kept := "user://test_closed_journey.json"
	game.world.file = kept
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # closed with X (Save and quit does the same, then quits)
	assert_bool(FileAccess.file_exists(kept)).is_true()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(kept))
