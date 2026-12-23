extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The new game's world kept and gone back to (scene_world.gd), the story list above the box, places
## with their four more suggestions, and the game playing itself (scene_autoplay.gd), on the fake AI.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const SceneWorld = preload("res://scripts/scene/scene_world.gd")
const SceneStory = preload("res://scripts/scene/scene_story.gd")
const SceneAutoplay = preload("res://scripts/scene/scene_autoplay.gd")
const Language = preload("res://scripts/narration/language.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")
const SceneRide = preload("res://scripts/scene/scene_ride.gd")

const FILE := "user://test_scene_world.json"
## Stopping at a mill: a mill and a millpond round the traveller, a post on the way there.
const MILL := {
	"ends": "stopped or staying", "somewhere_new": true, "place": "the mill", "riding": "in a cart",
	"stretches": [{"length_m": 40, "turn_deg": 0, "climb_m": 0, "way": {"what": "a lane", "colour": "#806040", "water": false}, "way_width_m": 3, "hides_what_follows": false}],
	"ground": [{"where": "around the place", "stretch": -1, "surface": {"what": "a yard", "colour": "#907050", "water": false}, "scatter": []}],
	"things": [
		{"id": "mill", "what": "a stone watermill", "count": 1, "size_m": [8, 8, 9], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "hangs_on": "",
			"at": {"stretch": -1, "along_m": 0, "bearing_deg": 40, "distance_m": 12, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#a0a0a0"},
		{"id": "pond", "what": "a millpond", "count": 1, "size_m": [20, 15, 0.1], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "hangs_on": "",
			"at": {"stretch": -1, "along_m": 0, "bearing_deg": -60, "distance_m": 15, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#305070"},
		{"id": "post", "what": "a post by the lane", "count": 1, "size_m": [0.5, 0.5, 2], "arrangement": "just one", "extent_m": 0, "facing_deg": 0, "hangs_on": "",
			"at": {"stretch": 0, "along_m": 10, "bearing_deg": 90, "distance_m": 3, "height_m": 0}, "path": {"kind": "still", "speed_m_s": 0}, "colour": "#806040"}],
	"particles": [], "light": {"sun_height_deg": 30, "sky_colour": "#a0b0d0", "cloud": 0.2, "haze": 0.1}, "only_mentioned": [],
}


func before_test() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	SceneMaker.fake_folder = "user://test_scene_world_made"
	SceneMaker.fake_seconds = 0.2
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_world_log")
	RunLog.new_file()


func after_test() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	FakeBackend.language_answer = {}
	Engine.time_scale = 1.0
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


## A place kept between plays, gone back to with what's said now, and stopped at when carrying on.
func test_a_place_is_kept_between_plays_and_gone_back_to() -> void:
	var world: RefCounted = SceneWorld.open(FILE)
	assert_bool(world.is_new()).is_true()
	world.after("We came to the mill.", MILL, {"where": "the mill"})
	var again: RefCounted = SceneWorld.open(FILE)  # the next play
	assert_bool(again.is_new()).is_false()
	assert_array(again.been()).contains_exactly(["the mill"])
	assert_str(str(again.data["last"])).is_equal("the mill")
	assert_int(again.place("The mill")["things"].size()).is_equal(2)  # what's round it, not the post on the way
	# Back from somewhere else: what's said this time stays (a burnt mill, a crowd), the kept pond added beside it.
	var back := MILL.duplicate(true)
	back["somewhere_new"] = false
	back["things"] = [MILL["things"][2], {"id": "mill", "what": "a burnt-out watermill", "at": {"stretch": -1}}, {"id": "crowd", "what": "a crowd", "at": {"stretch": -1}}]
	var drawn: Dictionary = again.back_to(back, "on the way")
	assert_str(str(drawn["back_to"])).is_equal("the mill")
	assert_array(drawn["things"].map(func(t): return t["id"])).contains_exactly(["post", "mill", "crowd", "pond"])
	assert_str(str(drawn["things"][1]["what"])).is_equal("a burnt-out watermill")  # drawn again: as it's said now
	# Carrying on: the first scene is the place stopped at, stopped there, on a short stretch of the way in.
	var at: Dictionary = again.stay_at(TestSceneGame.ANSWER)
	assert_array(at["things"].map(func(t): return t["id"])).contains_exactly(["mill", "pond"])
	assert_str(str(at["stretches"][0]["way"]["what"])).is_equal("a lane")  # the opening's own way
	assert_float(float(at["stretches"][0]["length_m"])).is_equal(SceneWorld.SET_OFF_M)
	assert_bool(Language.stops(at)).is_true()  # stopped there, not leaving
	assert_str(str(at["place"])).is_equal("the mill")
	assert_dict(SceneWorld.open("").stay_at(TestSceneGame.ANSWER)).is_equal(TestSceneGame.ANSWER)  # nowhere kept: the answer as it was


## What the expected question added at a place is kept with it: a reopen draws it with the rest and
## doesn't ask again (Russell, 22 Dec: the horses and cats came 10 s after the church and stalls).
func test_whats_expected_is_kept_with_the_place() -> void:
	var world: RefCounted = SceneWorld.open(FILE)
	world.after("We came to the mill.", MILL, {"where": "the mill"})
	var with_expected := MILL.duplicate(true)
	var still := {"kind": "still", "speed_m_s": 0}
	with_expected["things"] += [
		{"id": "cat", "what": "a cat on the wall", "count": 1, "at": {"stretch": -1, "along_m": 0, "bearing_deg": 20, "distance_m": 6, "height_m": 0}, "path": still},
		{"id": "sacks", "what": "flour sacks", "count": 3, "at": {"stretch": 0, "along_m": 35, "bearing_deg": 50, "distance_m": 8, "height_m": 0}, "path": still},
		{"id": "stile", "what": "a stile", "count": 1, "at": {"stretch": 0, "along_m": 35, "bearing_deg": -90, "distance_m": 4, "height_m": 0}, "path": still}]
	with_expected["expected"] = {"things": ["a cat on the wall", "flour sacks"], "scatter": [], "side_ways": []}
	world.keep_expected(with_expected)
	var at: Dictionary = SceneWorld.open(FILE).stay_at(TestSceneGame.ANSWER)  # the next play
	assert_array(at["things"].map(func(t): return t["id"])).contains_exactly(["mill", "pond", "cat", "sacks"])  # not the stile: never added by the question
	assert_int(int(at["things"][3]["at"]["stretch"])).is_equal(-1)  # near the end of the way in: round the place
	assert_array(at["expected"]["things"]).contains_exactly(["a cat on the wall", "flour sacks"])  # asked before: not again
	var named: RefCounted = SceneWorld.open("")
	named.after("We came to the mill.", MILL, {"where": "the mill"})
	named.rename("mill", "Millbury")  # named after the answer was read, before the question came back
	named.keep_expected(with_expected)
	assert_array(named.place("Millbury")["things"].map(func(t): return t["id"])).contains(["cat", "sacks"])  # kept with it all the same


## A journey carried on opens at the place it stopped at, already there and still: not riding in, not leaving.
func test_carried_on_the_traveller_is_already_there() -> void:
	var ride: SceneRide = auto_free(SceneRide.new())
	add_child(ride)
	var at := TestSceneGame.ANSWER.duplicate(true)
	at["ends"] = "stopped or staying"
	ride.add(at)
	ride.be_there()
	assert_bool(ride.stopped()).is_true()
	var where := ride.along
	ride.step(1.0)
	assert_float(ride.along).is_equal(where)
	var going: SceneRide = auto_free(SceneRide.new())
	add_child(going)
	going.add(TestSceneGame.ANSWER)
	going.be_there()  # one that doesn't stop: ridden as ever, from its start
	assert_float(going.along).is_equal(0.0)


func test_staying_isnt_going_back_but_the_name_is() -> void:
	var world: RefCounted = SceneWorld.open("")
	world.after("We came to the mill.", MILL, {"where": "the mill"})
	var stay := MILL.duplicate(true)
	stay["somewhere_new"] = false
	assert_bool(world.back_to(stay, "the mill").has("back_to")).is_false()  # already there
	assert_bool(world.back_to(MILL, "on the way").has("back_to")).is_true()  # named as one been to: that one, though it says new
	var going := TestSceneGame.ANSWER.duplicate(true)
	assert_bool(world.back_to(going, "the mill").has("back_to")).is_false()  # still travelling
	assert_bool(FileAccess.file_exists(FILE)).is_false()  # "": nothing written


func test_the_storyteller_hears_the_places_been_to() -> void:
	var without := Language.prompt("We go on.", {"time_of_day": "dusk", "weather": "rain"})
	assert_str(without).not_contains("Places they've been")
	var been := [{"called": "the mill", "back": ["a river towpath", "a lane"]}, {"called": "a ford", "back": []}]
	var with_them := Language.prompt("We arrive back at the mill.", {"time_of_day": "dusk", "weather": "rain", "been": been})
	var said := " Places they've been before (if they go back to one, call it the same, and go back the way they came unless the narration says another way): the mill (the way back to it: a river towpath, then a lane); a ford."
	assert_str(with_them).contains(said)
	assert_str(with_them.replace(said, "")).is_equal(Language.prompt("We arrive back at the mill.", {"time_of_day": "dusk", "weather": "rain"}))
	var pointing := Language.prompt("A church like the mill's.", {"been": been, "pointed": [{"called": "the mill", "things": ["a stone watermill", "a millpond"]}]})
	assert_str(pointing).contains(said + " The player points at places they've been, and what was there: the mill: a stone watermill, a millpond.")


func test_the_ways_between_places_are_kept_for_the_way_back() -> void:
	var world: RefCounted = SceneWorld.open("")
	world.after("We came to the mill.", MILL, {})
	assert_array(world.ways_back("mill")).is_empty()  # there now
	var towpath := TestSceneGame.ANSWER.duplicate(true)
	towpath["stretches"][0]["way"]["what"] = "a river towpath"
	world.after("On along the lane.", TestSceneGame.ANSWER, {})
	world.after("Down to the river.", towpath, {})
	world.after("Along the river.", towpath, {})
	assert_array(world.ways_back("mill")).is_equal(["a river towpath", "a lane"])  # the other way round, each once in a row
	assert_array(world.been_told()).is_equal([{"called": "the mill", "back": ["a river towpath", "a lane"]}])
	world.mark(Vector2(5, 5), false)
	world.mark(Vector2(7, 5), false)  # under TRAIL_EVERY: not kept
	world.mark(Vector2(5, 30), true)
	assert_int(world.data["trail"].size()).is_equal(2)
	assert_array(world.place("the mill")["at"]).is_equal([5.0, 30.0])  # stopped there: its spot on the map
	assert_str(world.rename("mill", "Millbury")).is_equal("the mill")
	assert_bool(world.place("Millbury")["named"]).is_true()
	assert_array(world.ways_back("millbury")).is_equal(["a river towpath", "a lane"])  # its ways go with it
	assert_str(world.rename("millbury", "Millbury")).is_equal("")  # the same: named, nothing changed


func test_the_story_list_says_what_came_of_each() -> void:
	var game := await _game()
	assert_str(str(game.story.entries[0]["made"])).is_equal("still travelling: 60 m, 1 thing")
	assert_str(str(game.story.entries[0]["kind"])).is_equal("journey")
	FakeBackend.language_answer = MILL
	await game.narrate("We came to the mill.")
	assert_str(str(game.story.entries[-1]["made"])).is_equal("stopped at the mill: 40 m, 3 things")
	assert_str(str(game.story.entries[-1]["kind"])).is_equal("arrive")
	await get_tree().process_frame  # the old lines gone
	assert_int(game.story.column.get_child_count()).is_equal(2)
	assert_str(SceneStory.made_of({})).contains("not caught")



func test_the_storyteller_is_told_whats_round_them() -> void:
	var game := await _game()
	await game.narrate("We ride on along the lane.")
	assert_str(FakeBackend.asked_language).contains(" Already round them, and already drawn: the way, a lane; a field on both sides; a post by the lane on the right. ")
	assert_bool(game.state.has("around")).is_false()  # only for that reading, not kept

func test_at_a_place_its_things_are_suggested() -> void:
	var game := await _game()
	assert_bool(game.at_place()).is_false()
	FakeBackend.language_answer = MILL
	await game.narrate("We came to the mill.")
	assert_bool(game.at_place()).is_true()
	var context := game.suggest_context()
	assert_array(context["things"]).contains_exactly(["a stone watermill", "a millpond"])
	assert_str(str(context["place"])).is_equal("at the mill, looking round")
	for i in 300:
		if game.suggest_bar.doing == "ready" and not game.suggest_bar.option(0).is_empty():
			break
		await get_tree().process_frame
	var kinds := range(4).map(func(i): return str(game.suggest_bar.option(i).get("kind", "")))
	assert_array(kinds).is_equal(["visit_1", "visit_2", "visit_3", "leave"])  # the place's own, nothing passed on a way
	assert_dict(game.suggest_bar.option(4)).is_empty()  # just four: one for each way of the d-pad
	assert_str(str(game.suggest_bar.option(0)["text"])).contains("stone watermill")


func test_the_game_plays_itself() -> void:
	var game := await _game()
	Engine.time_scale = 8.0
	var auto: Node = SceneAutoplay.new()
	auto.turns = 2
	auto.quit_when_done = false
	game.add_child(auto)
	var started := Time.get_ticks_msec()
	while not auto.finished and Time.get_ticks_msec() - started < 60000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	assert_bool(auto.finished).override_failure_message("not done in a minute: turn %d, story %s" % [auto.turn, game.story.entries]).is_true()
	assert_int(game.story.entries.size()).is_equal(3)  # the opening and its two turns
	var events := Array(FileAccess.get_file_as_string(RunLog.path()).split("\n", false)).map(func(l): return str(JSON.parse_string(l).get("event", "")))
	assert_int(events.count("autoplay_said")).is_equal(2)
	assert_int(events.count("autoplay_stuck")).is_equal(0)


## A scripted play (tools/play_checks.py): the player's lines said in turn, each once the last has
## played out and settled, no traveller asked; the lines read from a list or {"lines": [...]}.
func test_a_scripted_play_says_its_lines_in_turn() -> void:
	assert_array(SceneAutoplay.lines_from("[\"We ride on.\", \" \", \"We stop.\"]")).is_equal(["We ride on.", "We stop."])
	assert_array(SceneAutoplay.lines_from("{\"lines\": [\"We ride on.\"]}")).is_equal(["We ride on."])
	assert_array(SceneAutoplay.lines_from("not json")).is_empty()
	var game := await _game()
	Engine.time_scale = 8.0
	var auto: Node = SceneAutoplay.new()
	auto.lines = ["We ride on past the hedges.", "We came to the mill."]
	auto.turns = 2
	auto.settle = 1.0
	auto.quit_when_done = false
	game.add_child(auto)
	var started := Time.get_ticks_msec()
	while not auto.finished and Time.get_ticks_msec() - started < 60000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	assert_bool(auto.finished).override_failure_message("not done in a minute: turn %d" % auto.turn).is_true()
	var said := Array(FileAccess.get_file_as_string(RunLog.path()).split("\n", false)).map(func(l): return JSON.parse_string(l)).filter(
		func(e): return e is Dictionary and str(e.get("event", "")) == "autoplay_said")
	assert_array(said.map(func(e): return str(e["said"]))).is_equal(["We ride on past the hedges.", "We came to the mill."])
	assert_bool(said.all(func(e): return e.get("scripted", false))).is_true()


## Riding feels like riding (22 Dec): the view rises and falls and rolls a little at speed, less as it
## slows, and not at all stopped.
func test_the_view_rocks_as_it_rides_and_is_still_stopped() -> void:
	assert_object(SceneRide._jolt(12.3, 0.0)).is_equal(Vector2.ZERO)
	assert_float(SceneRide._jolt(SceneRide.STRIDE_M * 0.25, 1.0).x).is_equal_approx(SceneRide.BOB_M, 0.0001)  # a quarter stride on: at the top
	assert_float(SceneRide._jolt(SceneRide.STRIDE_M * 0.25, 0.5).x).is_equal_approx(SceneRide.BOB_M * 0.5, 0.0001)  # half speed, half as much
	for k in 40:
		assert_float(absf(SceneRide._jolt(k * 0.37, 1.0).y)).is_less_equal(SceneRide.SWAY_DEG)


func test_cloud_shadows_follow_the_newest_light() -> void:
	assert_object(SceneRide._cloud_shade({})).is_equal(Vector2(0.0, sin(deg_to_rad(40.0))))  # unsaid: clear, the sun 40 degrees up
	assert_object(SceneRide._cloud_shade({"cloud": 0.5, "sun_height_deg": 90})).is_equal(Vector2(0.5, 1.0))
	assert_float(SceneRide._cloud_shade({"cloud": "0.7", "sun_height_deg": -10}).y).is_equal(0.0)  # night: no shadows
	assert_float(SceneRide._cloud_shade({"cloud": 3}).x).is_equal(1.0)
	var ride: SceneRide = auto_free(SceneRide.new())
	ride._shade_clouds({"cloud": 0.4, "sun_height_deg": 30})
	assert_object(ride._shade).is_equal(SceneRide._cloud_shade({"cloud": 0.4, "sun_height_deg": 30}))
