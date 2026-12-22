extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The map of where you've been (scene_map.gd), in the new game on the fake AI: the mini-map always
## there and the trail kept as you ride; the full map opened with Tab; a place on it a way to say
## something, never to move: a click says "We arrive back at …" at once, a right click puts its words
## in what's typed and tells the next reading what was there, then forgets it.

const SceneGame = preload("res://scripts/scene/scene_game.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const RunLog = preload("res://scripts/util/run_log.gd")
const SceneMaker = preload("res://scripts/scene/scene_maker.gd")
const TestSceneGame = preload("res://tests/unit/test_scene_game.gd")
const TestSceneWorld = preload("res://tests/unit/test_scene_world.gd")
const SceneMap = preload("res://scripts/scene/scene_map.gd")


func before_test() -> void:
	FakeBackend.language_answer = TestSceneGame.ANSWER
	SceneMaker.fake_folder = "user://test_scene_map_made"
	SceneMaker.fake_seconds = 30.0
	DirAccess.make_dir_recursive_absolute(SceneMaker.fake_folder)
	RunLog.folder = ProjectSettings.globalize_path("user://test_scene_map_log")
	RunLog.new_file()


func after_test() -> void:
	for f in DirAccess.get_files_at(SceneMaker.fake_folder):
		DirAccess.remove_absolute(SceneMaker.fake_folder.path_join(f))
	SceneMaker.fake_folder = "user://made_fake"
	SceneMaker.fake_seconds = 0.2
	FakeBackend.language_answer = {}
	FakeBackend.place_name = ""


func _game() -> SceneGame:
	var game: SceneGame = auto_free(SceneGame.new())
	game.start_fake = true
	add_child(game)
	for i in 200:
		if game.service != null and not game.reading and game.ride.scenes.size() > 0:
			break
		await get_tree().process_frame
	return game


func _at_the_mill(game: SceneGame) -> void:
	FakeBackend.language_answer = TestSceneWorld.MILL
	await game.narrate("We came to the mill.")
	var until := Time.get_ticks_msec() + 15000
	game.ride.step(0.0)
	while not game.world.place("the mill").has("at") and Time.get_ticks_msec() < until:
		game.ride.step(0.5)  # ridden on quickly to the stop
		await get_tree().process_frame


func test_the_way_ridden_is_kept_and_the_place_marked() -> void:
	var game := await _game()
	assert_bool(game.map._mini.visible).is_true()
	await _at_the_mill(game)
	assert_bool(game.world.place("the mill").has("at")).is_true()
	assert_int(game.world.data["trail"].size()).is_greater(2)
	assert_array(game.map.places().map(func(p): return p["called"])).is_equal(["the mill"])


func test_the_map_is_places_joined_by_links_of_one_length() -> void:
	var game := await _game()
	var world: RefCounted = game.world
	world.data["places"] = {"mill": {"called": "the mill", "things": [], "ground": [], "at": [0.0, 0.0]},
		"ford": {"called": "a ford", "things": [], "ground": [], "at": [2000.0, 0.0]},
		"inn": {"called": "the inn", "things": [], "ground": [], "at": [2000.0, -30.0]}}
	world.data["legs"] = [{"from": "", "ways": []}, {"from": "mill", "ways": []}, {"from": "ford", "ways": []}, {"from": "inn", "ways": []}, {"from": "mill", "ways": []}]
	var drawn: Dictionary = game.map.layout()
	var at := {}
	for spot in drawn["spots"]:
		at[spot["called"]] = spot["at"]
	assert_float((at["a ford"] - at["the mill"]).length()).is_equal_approx(1.0, 0.001)  # 2 km and 30 m alike: one link each
	assert_float((at["the inn"] - at["a ford"]).length()).is_equal_approx(1.0, 0.001)
	assert_float((at["a ford"] - at["the mill"]).x).is_greater(0.9)  # the way it really lay: east
	assert_int(drawn["links"].size()).is_equal(3)  # back to the mill: a link, not another mill
	# Arriving back at the mill (drawn again at the end of a new way, far from where it first stood): on its dot.
	world.data["last"] = "the mill"
	var newest: Dictionary = game.ride.scenes[game.ride.newest_said()]["answer"]
	newest["ends"] = "stopped"
	newest["place"] = "The Mill"
	assert_vector(game.map.layout()["you"]).is_equal_approx(at["the mill"], Vector2(0.001, 0.001))
	newest["place"] = ""  # a stop on the way, no place named: not put on the mill
	assert_str(game.map._arriving_at()).is_equal("")


func test_a_new_place_after_going_back_joins_the_place_gone_back_to() -> void:
	var game := await _game()
	var world: RefCounted = game.world
	world.data["places"] = {}
	var legs := [{"from": "", "ways": []}]
	for key in ["a", "b", "c", "d", "c", "e"]:  # a to b to c to d, back to c, then somewhere new
		if not world.data["places"].has(key):
			world.data["places"][key] = {"called": key, "things": [], "ground": [], "at": [100.0 * legs.size(), 0.0]}
		legs.append({"from": key, "ways": []})
	world.data["places"]["old"] = {"called": "old", "things": [], "ground": []}  # kept before legs were: no way to it known
	world.data["legs"] = legs
	var drawn: Dictionary = game.map.layout()
	var at := {}
	for spot in drawn["spots"]:
		at[spot["called"]] = spot["at"]
	var joined := func(x: String, y: String) -> bool: return drawn["links"].any(func(l): return (l[0] == at[x] and l[1] == at[y]) or (l[0] == at[y] and l[1] == at[x]))
	assert_bool(joined.call("c", "e")).is_true()  # e joins c, gone back to
	assert_bool(joined.call("d", "e")).is_false()
	assert_bool(at.has("old")).is_true()  # still shown,
	assert_bool(drawn["links"].any(func(l): return l[0] == at["old"] or l[1] == at["old"])).is_false()  # but joined to nothing: no way to it is known


func test_tab_opens_the_full_map_and_a_click_says_go_back_at_once() -> void:
	var game := await _game()
	await _at_the_mill(game)
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	await get_tree().process_frame
	assert_bool(game.map.full).is_true()
	FakeBackend.language_answer = TestSceneGame.ANSWER
	await game.map.go_back("the mill")
	assert_bool(game.map.full).is_false()
	assert_str(str(game._story[-1])).is_equal("We arrive back at the mill.")  # said at once, as if typed and sent


func test_a_click_on_the_mini_map_opens_the_map() -> void:
	var game := await _game()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game.map._mini.gui_input.emit(click)
	assert_bool(game.map.full).is_true()


func test_pointing_at_a_place_tells_the_next_reading_what_was_there() -> void:
	var game := await _game()
	await _at_the_mill(game)
	game._entry.text = "We pass a church like the one at"
	game._entry.caret_column = game._entry.text.length()
	game.map.point_at("the mill")
	assert_str(game._entry.text).is_equal("We pass a church like the one at the mill")
	FakeBackend.language_answer = TestSceneGame.ANSWER
	await game.narrate(game._entry.text)
	assert_str(FakeBackend.asked_language).contains("The player points at places they've been, and what was there: the mill: a stone watermill, a millpond.")
	await get_tree().process_frame
	assert_bool(game.state.has("pointed")).is_false()  # only for that narration
	assert_array(game.map.pointed).is_empty()


func test_a_place_reached_is_asked_its_own_name() -> void:
	FakeBackend.place_name = "Millbury"
	var game := await _game()
	await _at_the_mill(game)
	var until := Time.get_ticks_msec() + 5000
	while not game.world.data["places"].has("millbury") and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_bool(game.world.data["places"].has("millbury")).is_true()
	assert_str(str(game.world.place("Millbury")["was"])).is_equal("the mill")
	assert_str(str(game.state["where"])).is_equal("Millbury")  # what the storyteller's told next
	assert_array(game.map.places().map(func(p): return p["called"])).is_equal(["Millbury"])
	assert_str(FileAccess.get_file_as_string(RunLog.path())).contains("\"event\":\"place_named\"")


## A name another place has is asked once more (22 Dec: made-up names repeat, and places are kept by name).
func test_a_name_another_place_has_is_asked_again() -> void:
	FakeBackend.place_name = "Millbury"
	var game := await _game()
	game.world.data["places"]["millbury"] = {"called": "Millbury", "things": [], "ground": [], "said": "", "named": true}
	await _at_the_mill(game)
	var until := Time.get_ticks_msec() + 5000
	while not FileAccess.get_file_as_string(RunLog.path()).contains("\"event\":\"place_name\"") and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	var log_text := FileAccess.get_file_as_string(RunLog.path())
	assert_str(log_text).contains("\"asked_again\":true")
	assert_str(log_text).contains("\"still_used\":true")  # the fake gives the same name again: kept, and said so


## A place's name by the map's right edge goes left of its dot, not off the map (22 Dec: "A village by the r").
func test_a_name_by_the_edge_stays_on_the_map() -> void:
	assert_object(SceneMap.label_at(Vector2(50, 40), 80, 260)).is_equal(Vector2(60, 45))  # room: to the right
	assert_object(SceneMap.label_at(Vector2(230, 40), 80, 260)).is_equal(Vector2(140, 45))  # by the edge: to the left
	assert_float(SceneMap.label_at(Vector2(60, 40), 300, 260).x).is_equal(4.0)  # wider than the map: from its left edge


func test_north_is_where_the_storyteller_says_the_traveller_faces() -> void:
	var SceneCompass: GDScript = load("res://scripts/scene/scene_compass.gd")
	assert_float(SceneCompass.north_from(0.0, 90.0)).is_equal_approx(-PI / 2.0, 0.0001)  # facing +x, said east: north a quarter turn left
	assert_float(SceneCompass.bearing(PI / 2.0, 0.0)).is_equal_approx(90.0, 0.0001)  # a quarter turn right of north: east
	assert_str(SceneCompass.words(0.0)).is_equal("north")
	assert_str(SceneCompass.words(44.0)).is_equal("north-east")
	assert_str(SceneCompass.words(181.0)).is_equal("south")
	assert_str(SceneCompass.words(350.0)).is_equal("north")
	var answer := TestSceneGame.ANSWER.duplicate(true)
	answer["heading_deg"] = 90
	FakeBackend.language_answer = answer
	var game := await _game()
	var compass: Node = game.map.get_children().filter(func(c: Node) -> bool: return c.has_method("north_from"))[0]
	compass.step()
	var said: Dictionary = game.ride.scenes[game.ride.newest_said()]
	var at_end: float = SceneCompass.end_angle(said["node"])
	assert_float(SceneCompass.bearing(at_end, float(game.world.data["north"]))).is_equal_approx(90.0, 0.01)  # the way's end faces east, as said
	assert_str(game.state["heading"]).is_equal(SceneCompass.words(SceneCompass.bearing(SceneCompass.facing_angle(game.ride), float(game.world.data["north"]))))  # told where they face now
	var north := float(game.world.data["north"])
	var fit := {"screen": Vector2.ZERO, "middle": Vector2.ZERO, "scale": 1.0, "turn": game.map._turn()}
	var up := SceneMap._on(fit, Vector2(cos(north), sin(north)))
	assert_float(up.x).is_equal_approx(0.0, 0.0001)  # the map turned so north is at its top
	assert_float(up.y).is_equal_approx(-1.0, 0.0001)
